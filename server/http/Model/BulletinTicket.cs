using Fb.Model.EnumValue;

namespace Http.Model
{
    public enum ClientUiMode : byte
    {
        Old = 0,
        New = 1
    }

    public class BulletinTicket
    {
        public static readonly TimeSpan Ttl = TimeSpan.FromMinutes(30);

        public uint World { get; set; }
        public uint User { get; set; }
        public string Name { get; set; }
        public Role Role { get; set; }
        public List<uint> Sections { get; set; } = new();
        public ClientUiMode UiMode { get; set; }

        public static string RedisKey(string ticket)
        {
            return $"fb:bulletin:ticket:{ticket}";
        }
    }
}
