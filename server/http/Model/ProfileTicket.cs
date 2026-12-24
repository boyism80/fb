namespace Http.Model
{
    public class ProfileTicket : CharacterTicket
    {
        public static string RedisKey(string ticket)
        {
            return $"fb:profile:ticket:{ticket}";
        }
    }
}
