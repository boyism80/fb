using Dapper;
using Http.Extension;
using Http.Model;
using Http.Service;
using Http.Service.Amqp;
using Http.Worker;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.RateLimiting;
using System.Threading.RateLimiting;
using Web.Controllers;

namespace Web;

public class Program
{
    public static async Task Main(string[] args)
    {
        ProcessExitLog.Install("web");
        JsonTypeHandler.Register();

        var builder = WebApplication.CreateBuilder(args);
        builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true);
        builder.Logging.ClearProviders();
        builder.Logging.AddConsole();
        builder.Logging.AddFilter("Microsoft.AspNetCore.Hosting", LogLevel.Warning);

        builder.Services.AddControllers();
        builder.Services.AddRazorPages();
        builder.Services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            options.AddPolicy(NexonController.RateLimit, context => RateLimitPartition.GetFixedWindowLimiter(
                NexonController.ClientIp(context),
                _ => new FixedWindowRateLimiterOptions { PermitLimit = 20, Window = TimeSpan.FromMinutes(1) }));
        });

        builder.Services.AddSingleton<RedisService>();
        builder.Services.AddSingleton<RedisDistributedLockService>();
        builder.Services.AddSingleton<PasswordHasher<NexonAccount>>();
        builder.Services.AddHttpAutoMapper();
        builder.Services.AddSingleton<RabbitMqService>();
        builder.Services.AddHostedService(sp => sp.GetRequiredService<RabbitMqService>());
        builder.Services.AddSingleton<LogService>();
        builder.Services.AddHostedService(sp => sp.GetRequiredService<LogService>());
        builder.Services.AddSingleton<WriteBackService>();
        builder.Services.AddScoped<DbContext>();
        builder.Services.AddSingleton<BulletinService>();
        builder.Services.AddHostedService<BulletinBackgroundService>();
        builder.Services.AddAmqpListener<ReloadTablesHandler>();
        builder.Services.AddFbHealthChecks();

        var app = builder.Build();
        app.UseStaticFiles();
        app.UseRouting();
        app.UseRateLimiter();
        app.MapFbHealthChecks();
        app.MapControllers();
        app.MapRazorPages();

        var logger = app.Services.GetRequiredService<ILogger<DataTableLoader>>();
        var dataTableLoader = new DataTableLoader(logger);
        dataTableLoader.Run();
        app.Services.GetRequiredService<HealthCheckService>().MarkReady();
        await app.RunAsync();
    }
}
