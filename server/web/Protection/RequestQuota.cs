using Http.Service;
using StackExchange.Redis;

namespace Web.Protection
{
    public class RequestQuota
    {
        private const string TakeScript = """
            local count = redis.call('INCR', KEYS[1])
            if count == 1 then
                redis.call('PEXPIRE', KEYS[1], ARGV[1])
            end
            return count
            """;

        private readonly RedisService _redisService;

        public RequestQuota(RedisService redisService)
        {
            _redisService = redisService;
        }

        public async Task<bool> TakeAsync(string key, int limit, TimeSpan window)
        {
            var count = await _redisService.GetUnifiedConnection().EvalAsync(TakeScript, [Key(key)], [(long)window.TotalMilliseconds]);
            return (long)count <= limit;
        }

        public Task ResetAsync(string key)
        {
            return _redisService.GetUnifiedConnection().Connection.KeyDeleteAsync(Key(key));
        }

        private static RedisKey Key(string key)
        {
            return $"fb:web:quota:{key}";
        }
    }
}
