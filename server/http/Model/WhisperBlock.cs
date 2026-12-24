using StackExchange.Redis;

namespace Http.Model
{
    public class WhisperBlockKey : BaseModel, IRedisValueKey
    {
        public required uint User { get; set; }
        public uint? GetHash() => User;

        public RedisKey GetRedisKey() => $"fb:cache:whisper_block:{User}";
    }

    public class WhisperBlock : WhisperBlockKey, IModel
    {
        public HashSet<string> Names { get; set; } = new HashSet<string>();
        public ulong Revision { get; set; }

        public static string DistributedLockKey(uint user)
        {
            return $"fb:lock:whisper_block:{user}";
        }
    }
}
