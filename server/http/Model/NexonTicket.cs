namespace Http.Model
{
    public class NexonTicket
    {
        public static readonly TimeSpan Ttl = TimeSpan.FromMinutes(30);

        public uint World { get; set; }
        public uint User { get; set; }

        public static string RedisKey(string ticket)
        {
            return $"fb:nexon:ticket:{ticket}";
        }
    }
}
