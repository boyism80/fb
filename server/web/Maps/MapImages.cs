using Microsoft.Extensions.Caching.Memory;

namespace Web.Maps
{
    public class MapImages
    {
        private const long CacheBytes = 64 * 1024 * 1024;

        private readonly string _directory;
        private readonly MapPlan _plan;
        private readonly MapArt _art;
        private readonly MemoryCache _cache = new(new MemoryCacheOptions { SizeLimit = CacheBytes });
        private readonly SemaphoreSlim _slots = new(Math.Max(1, Environment.ProcessorCount / 2));

        public MapImages(IConfiguration configuration, IHostEnvironment environment, ILogger<MapImages> logger)
        {
            var section = configuration.GetSection("Maps");
            _directory = Locate("Directory", "maps");
            _plan = new MapPlan(Locate("Objects", "SObj.tbl"));

            var pack = Locate("Art", "map-art/map-651.pack");
            if (File.Exists(pack))
            {
                _art = new MapArt(pack);
            }
            else
            {
                logger.LogWarning("Map art is off: there is no {Pack}", pack);
            }

            string Locate(string key, string fallback) => Path.Combine(environment.ContentRootPath, section[key] ?? fallback);
        }

        public async Task<byte[]> DrawPlanAsync(uint id, CancellationToken cancellationToken)
        {
            var map = await MapFile.ReadAsync(_directory, id, cancellationToken);
            return map == null ? null : _plan.Draw(map);
        }

        public async Task<byte[]> DrawArtAsync(uint id, CancellationToken cancellationToken)
        {
            if (_art == null)
            {
                return null;
            }

            if (_cache.TryGetValue(id, out byte[] image))
            {
                return image;
            }

            await _slots.WaitAsync(cancellationToken);
            try
            {
                if (_cache.TryGetValue(id, out image))
                {
                    return image;
                }

                var map = await MapFile.ReadAsync(_directory, id, cancellationToken);
                if (map == null)
                {
                    return null;
                }

                image = _art.Draw(map);
                return _cache.Set(id, image, new MemoryCacheEntryOptions { Size = image.Length });
            }
            finally
            {
                _slots.Release();
            }
        }
    }
}
