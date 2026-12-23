using System.IO.Compression;
using System.Text.Json;

namespace AdminTool.Services
{
    public sealed class ClientArtService
    {
        private const string EffectUsageFile = "effect-usage.json.gz";

        private static readonly string Folder = Path.Combine(AppContext.BaseDirectory, "client-art");

        private static readonly HashSet<string> PackNames = (
            from kind in new[] { "character", "item", "mob", "effect" }
            from version in new[] { "550", "565", "651" }
            select $"{kind}-{version}").ToHashSet();

        public ClientArtService(ILogger<ClientArtService> logger)
        {
            var missing = PackNames
                .Select(PackFile)
                .Append(EffectUsageFile)
                .Where(file => File.Exists(Path.Combine(Folder, file)) == false)
                .ToList();
            IsAvailable = missing.Count == 0;
            if (IsAvailable == false)
            {
                logger.LogWarning("Client art is off: {Folder} has no {Missing}", Folder, string.Join(", ", missing));
            }
        }

        public bool IsAvailable { get; }

        public Stream OpenPack(string name)
        {
            return PackNames.Contains(name) ? File.OpenRead(Path.Combine(Folder, PackFile(name))) : null;
        }

        public Dictionary<int, uint[]> ReadEffectUsage()
        {
            using var file = File.OpenRead(Path.Combine(Folder, EffectUsageFile));
            using var gzip = new GZipStream(file, CompressionMode.Decompress);
            return JsonSerializer.Deserialize<Dictionary<int, uint[]>>(gzip);
        }

        private static string PackFile(string name) => $"{name}.pack.gz";
    }
}
