namespace Http.Model
{
    public class BulletinTicket : CharacterTicket
    {
        public List<uint> Sections { get; set; } = new();

        public static string RedisKey(string ticket)
        {
            return $"fb:bulletin:ticket:{ticket}";
        }
    }
}
