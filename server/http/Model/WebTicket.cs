using System.Security.Cryptography;

namespace Http.Model
{
    public static class WebTicket
    {
        private const int KeySize = 32;

        public static string Create()
        {
            return Convert.ToHexString(RandomNumberGenerator.GetBytes(KeySize));
        }

        public static bool Valid(string ticket)
        {
            return ticket?.Length == KeySize * 2 && ticket.All(char.IsAsciiHexDigitUpper);
        }
    }
}
