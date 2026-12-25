namespace Http.Model
{
    public class ProfileTicket : CharacterTicket
    {
        public const string Cookie = "profile";

        public static string RedisKey(string ticket)
        {
            return $"fb:profile:ticket:{ticket}";
        }
    }
}
