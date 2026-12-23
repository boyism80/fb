using System.Buffers.Binary;
using System.IO.Compression;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using AdminTool.Options;
using Microsoft.Extensions.Options;

namespace AdminTool.Services
{
    public sealed class ClientArtService : BackgroundService
    {
        private const string EffectUsageFile = "effect-usage.json.gz";

        private static readonly TimeSpan RetryInterval = TimeSpan.FromMinutes(5);

        private static readonly Regex GitHubFolder = new(
            "^https://github\\.com/(?<repository>[^/]+/[^/]+)/tree/(?<ref>[^/]+)/(?<folder>.+?)/?$",
            RegexOptions.Compiled | RegexOptions.CultureInvariant);

        private static readonly HashSet<string> PackNames = (
            from kind in new[] { "character", "item", "mob", "effect" }
            from version in new[] { "550", "565", "651" }
            select $"{kind}-{version}").ToHashSet();

        private readonly string _source;
        private readonly string _token;
        private readonly IHttpClientFactory _httpClientFactory;
        private readonly ILogger<ClientArtService> _logger;
        private volatile string _folder;

        public ClientArtService(
            IOptions<ClientArtOptions> options,
            IHttpClientFactory httpClientFactory,
            ILogger<ClientArtService> logger)
        {
            _source = options.Value.Source.Trim();
            _token = options.Value.Token.Trim();
            _httpClientFactory = httpClientFactory;
            _logger = logger;
        }

        public bool IsAvailable => _folder != null;

        public Stream OpenPack(string name)
        {
            return PackNames.Contains(name) ? File.OpenRead(Path.Combine(_folder, PackFile(name))) : null;
        }

        public Dictionary<int, uint[]> ReadEffectUsage()
        {
            using var file = File.OpenRead(Path.Combine(_folder, EffectUsageFile));
            using var gzip = new GZipStream(file, CompressionMode.Decompress);
            return JsonSerializer.Deserialize<Dictionary<int, uint[]>>(gzip);
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            if (_source.Length == 0)
            {
                return;
            }

            while (IsAvailable == false)
            {
                try
                {
                    _folder = await PrepareAsync(stoppingToken);
                    _logger.LogInformation("Client art is ready from {Source}", _source);
                }
                catch (Exception ex) when (stoppingToken.IsCancellationRequested == false)
                {
                    _logger.LogWarning(ex, "Client art is off: {Source} is not usable", _source);
                    await Task.Delay(RetryInterval, stoppingToken);
                }
            }
        }

        private static string PackFile(string name) => $"{name}.pack.gz";

        private async Task<string> PrepareAsync(CancellationToken cancellationToken)
        {
            var files = PackNames.Select(PackFile).Append(EffectUsageFile);
            var isUrl = Uri.TryCreate(_source, UriKind.Absolute, out var url)
                && (url.Scheme == Uri.UriSchemeHttp || url.Scheme == Uri.UriSchemeHttps);
            var folder = isUrl ? DownloadFolder() : Path.GetFullPath(_source, AppContext.BaseDirectory);
            foreach (var file in files)
            {
                var path = Path.Combine(folder, file);
                if (isUrl && File.Exists(path) == false)
                {
                    await DownloadAsync(file, path, cancellationToken);
                }

                await VerifyAsync(path, cancellationToken);
            }

            return folder;
        }

        private string DownloadFolder()
        {
            var key = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(_source)));
            return Directory.CreateDirectory(Path.Combine(AppContext.BaseDirectory, "client-art", key)).FullName;
        }

        private HttpRequestMessage CreateRequest(string file)
        {
            var folder = GitHubFolder.Match(_source);
            if (folder.Success == false)
            {
                return new HttpRequestMessage(HttpMethod.Get, $"{_source.TrimEnd('/')}/{file}");
            }

            var request = new HttpRequestMessage(
                HttpMethod.Get,
                $"https://api.github.com/repos/{folder.Groups["repository"]}/contents/{folder.Groups["folder"]}/{file}?ref={folder.Groups["ref"]}");
            request.Headers.Accept.ParseAdd("application/vnd.github.raw+json");
            request.Headers.UserAgent.ParseAdd("admin-tool");
            if (_token.Length > 0)
            {
                request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _token);
            }

            return request;
        }

        private async Task DownloadAsync(string file, string path, CancellationToken cancellationToken)
        {
            var partial = $"{path}.partial";
            using var client = _httpClientFactory.CreateClient(nameof(ClientArtService));
            using (var request = CreateRequest(file))
            using (var response = await client.SendAsync(request, cancellationToken))
            {
                response.EnsureSuccessStatusCode();
                await using var target = File.Create(partial);
                await response.Content.CopyToAsync(target, cancellationToken);
            }

            await VerifyAsync(partial, cancellationToken);
            File.Move(partial, path, overwrite: true);
        }

        private static uint ReadGzipLength(FileStream file)
        {
            Span<byte> length = stackalloc byte[sizeof(uint)];
            file.Seek(-length.Length, SeekOrigin.End);
            file.ReadExactly(length);
            return BinaryPrimitives.ReadUInt32LittleEndian(length);
        }

        private static async Task VerifyAsync(string path, CancellationToken cancellationToken)
        {
            await using var file = File.OpenRead(path);
            await using var gzip = new GZipStream(file, CompressionMode.Decompress);
            var buffer = new byte[81920];
            uint length = 0;
            int read;
            while ((read = await gzip.ReadAsync(buffer, cancellationToken)) > 0)
            {
                length += (uint)read;
            }

            if (length == 0 || length != ReadGzipLength(file))
            {
                throw new InvalidDataException($"{path} is incomplete");
            }
        }
    }
}
