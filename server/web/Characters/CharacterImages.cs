using Http.Model;
using Microsoft.Extensions.Caching.Memory;

namespace Web.Characters
{
    public class CharacterImages
    {
        private const long CacheBytes = 16 * 1024 * 1024;

        private readonly Dictionary<ClientUiMode, CharacterArt> _arts;
        private readonly MemoryCache _cache = new(new MemoryCacheOptions { SizeLimit = CacheBytes });

        public CharacterImages(IConfiguration configuration, IHostEnvironment environment, ILogger<CharacterImages> logger)
        {
            var directory = Path.Combine(environment.ContentRootPath, configuration["Characters:Art"] ?? "client-art");
            try
            {
                _arts = Enum.GetValues<ClientUiMode>().ToDictionary(uiMode => uiMode, uiMode => new CharacterArt(directory, uiMode));
            }
            catch (Exception ex)
            {
                logger.LogWarning(ex, "Character art is off: cannot read {Directory}", directory);
            }
        }

        public bool IsAvailable => _arts != null;

        public byte[] Draw(CharacterLook look, ClientUiMode uiMode)
        {
            if (IsAvailable == false)
            {
                return null;
            }

            var key = (look, uiMode);
            if (_cache.TryGetValue(key, out byte[] image))
            {
                return image;
            }

            image = _arts[uiMode].Draw(look);
            return image == null ? null : _cache.Set(key, image, new MemoryCacheEntryOptions { Size = image.Length });
        }
    }
}
