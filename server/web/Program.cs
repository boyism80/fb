using Dapper;
using Http.Extension;
using Http.Model;
using Http.Service;
using Http.Service.Amqp;
using Http.Worker;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using System.Net;
using System.Threading.RateLimiting;
using Web.Characters;
using Web.Maps;
using Web.Protection;
using Web.Services;
using Const = Fb.Model.ConstValue;

namespace Web;

public class Program
{
    private const int EncodedBytesPerCharacter = 9;
    private const int FormOverhead = 4096;

    public static async Task Main(string[] args)
    {
        ProcessExitLog.Install("web");
        JsonTypeHandler.Register();

        var builder = WebApplication.CreateBuilder(args);
        builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true);
        builder.Logging.ClearProviders();
        builder.Logging.AddConsole();
        builder.Logging.AddFilter("Microsoft.AspNetCore.Hosting", LogLevel.Warning);

        var protection = builder.Configuration.GetSection(ProtectionOptions.Section).Get<ProtectionOptions>() ?? new ProtectionOptions();
        builder.Services.Configure<ProtectionOptions>(builder.Configuration.GetSection(ProtectionOptions.Section));
        builder.Services.AddSingleton<RejectionLog>();
        builder.Services.AddHostedService(sp => sp.GetRequiredService<RejectionLog>());
        builder.Services.AddSingleton<ConnectionGate>();
        builder.Services.AddSingleton<RequestQuota>();
        builder.Services.AddSingleton<TicketStore>();
        builder.Services.AddSingleton<PasswordWorker>();
        builder.Services.AddSingleton<MapImages>();
        builder.Services.AddSingleton<CharacterImages>();
        builder.WebHost.ConfigureKestrel(options => ConfigureKestrel(options, protection));

        builder.Services.AddControllers();
        builder.Services.AddRazorPages();
        builder.Services.AddRequestTimeouts(options => options.DefaultPolicy = new() { Timeout = TimeSpan.FromSeconds(10) });
        builder.Services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            options.GlobalLimiter = CreateLimiter(protection);
            options.OnRejected = (context, _) =>
            {
                context.HttpContext.Response.Headers.Connection = "close";
                context.HttpContext.RequestServices.GetRequiredService<RejectionLog>().Add("requests", ClientAddress.Of(context.HttpContext));
                return ValueTask.CompletedTask;
            };
        });
        builder.Services.Configure<ForwardedHeadersOptions>(options =>
        {
            options.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
            options.KnownProxies.Clear();
            options.KnownNetworks.Clear();
            foreach (var proxy in protection.TrustedProxies.Select(System.Net.IPNetwork.Parse))
            {
                options.KnownNetworks.Add(new(proxy.BaseAddress, proxy.PrefixLength));
            }
        });

        builder.Services.AddSingleton<RedisService>();
        builder.Services.AddSingleton<RedisDistributedLockService>();
        builder.Services.AddHttpAutoMapper();
        builder.Services.AddSingleton<RabbitMqService>();
        builder.Services.AddHostedService(sp => sp.GetRequiredService<RabbitMqService>());
        builder.Services.AddSingleton<LogService>();
        builder.Services.AddHostedService(sp => sp.GetRequiredService<LogService>());
        builder.Services.AddSingleton<ServerStateService>();
        builder.Services.AddSingleton<SessionService>();
        builder.Services.AddSingleton<WriteBackService>();
        builder.Services.AddScoped<DbContext>();
        builder.Services.AddScoped<ProfileFinder>();
        builder.Services.AddSingleton<BulletinService>();
        builder.Services.AddHostedService<BulletinBackgroundService>();
        builder.Services.AddAmqpListener<ReloadTablesHandler>();
        builder.Services.AddFbHealthChecks();

        var app = builder.Build();
        app.UseExceptionHandler(handler => handler.Run(_ => Task.CompletedTask));
        if (protection.TrustedProxies.Length > 0)
        {
            app.UseForwardedHeaders();
        }

        app.UseWhen(context => context.Connection.LocalPort != protection.HealthPort, visitor =>
        {
            visitor.Use(ServeVisitorAsync);
            visitor.UseRateLimiter();
            visitor.UseRequestTimeouts();
        });
        app.UseStaticFiles();
        app.UseRouting();
        app.MapFbHealthChecks();
        app.MapControllers();
        app.MapRazorPages();

        var logger = app.Services.GetRequiredService<ILogger<DataTableLoader>>();
        var dataTableLoader = new DataTableLoader(logger);
        dataTableLoader.Run();
        app.Services.GetRequiredService<HealthCheckService>().MarkReady();
        await app.RunAsync();
    }

    private static void ConfigureKestrel(KestrelServerOptions options, ProtectionOptions protection)
    {
        var gate = options.ApplicationServices.GetRequiredService<ConnectionGate>();
        options.AddServerHeader = false;
        options.ConfigureEndpointDefaults(endpoint =>
        {
            endpoint.Protocols = HttpProtocols.Http1;
            endpoint.Use(next => connection => gate.RunAsync(connection, next));
        });

        var limits = options.Limits;
        limits.MaxConcurrentConnections = protection.MaxConnections;
        limits.MaxConcurrentUpgradedConnections = 0;
        limits.MaxRequestBodySize = (Const.Bulletin.TitleLength + Const.Bulletin.ContentsLength) * EncodedBytesPerCharacter + FormOverhead;
        limits.MaxRequestLineSize = 2048;
        limits.MaxRequestHeadersTotalSize = 16 * 1024;
        limits.MaxRequestHeaderCount = 50;
        limits.RequestHeadersTimeout = TimeSpan.FromSeconds(5);
        limits.KeepAliveTimeout = TimeSpan.FromSeconds(30);
        limits.MinRequestBodyDataRate = new MinDataRate(bytesPerSecond: 1024, gracePeriod: TimeSpan.FromSeconds(5));
        limits.MinResponseDataRate = new MinDataRate(bytesPerSecond: 1024, gracePeriod: TimeSpan.FromSeconds(5));
    }

    private static PartitionedRateLimiter<HttpContext> CreateLimiter(ProtectionOptions protection)
    {
        return PartitionedRateLimiter.CreateChained(
            PartitionedRateLimiter.Create<HttpContext, string>(context => RateLimitPartition.GetTokenBucketLimiter(
                ClientAddress.Of(context),
                _ => new TokenBucketRateLimiterOptions
                {
                    TokenLimit = protection.RequestBurstPerClient,
                    TokensPerPeriod = protection.RequestsPerSecondPerClient,
                    ReplenishmentPeriod = TimeSpan.FromSeconds(1)
                })),
            PartitionedRateLimiter.Create<HttpContext, string>(context => RateLimitPartition.GetConcurrencyLimiter(
                ClientAddress.Of(context),
                _ => new ConcurrencyLimiterOptions { PermitLimit = protection.MaxRequestsPerClient })),
            PartitionedRateLimiter.Create<HttpContext, string>(_ => RateLimitPartition.GetConcurrencyLimiter(
                string.Empty,
                _ => new ConcurrencyLimiterOptions { PermitLimit = protection.MaxRequests })));
    }

    private static Task ServeVisitorAsync(HttpContext context, RequestDelegate next)
    {
        var headers = context.Response.Headers;
        headers.XContentTypeOptions = "nosniff";
        headers.XFrameOptions = "DENY";
        headers["Referrer-Policy"] = "no-referrer";
        headers.ContentSecurityPolicy = "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'";
        if (context.Request.Path.StartsWithSegments("/health"))
        {
            context.Response.StatusCode = StatusCodes.Status404NotFound;
            return Task.CompletedTask;
        }

        return next(context);
    }
}
