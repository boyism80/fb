using StackExchange.Redis;
using System.Text.RegularExpressions;

namespace Http.Model
{
    public partial class NexonAccount
    {
        public const int MinPasswordLength = 4;
        public const int MaxPasswordLength = 12;
        public static readonly TimeSpan ConfirmationTtl = TimeSpan.FromMinutes(10);

        public uint Id { get; set; }
        public string Name { get; set; }
        public string Pw { get; set; }

        public static string Normalize(string name)
        {
            return name?.Trim().ToLowerInvariant() ?? string.Empty;
        }

        public static bool ValidPassword(string password)
        {
            return password?.Length is >= MinPasswordLength and <= MaxPasswordLength && password.All(char.IsAsciiLetterOrDigit);
        }

        public static bool ValidName(string name)
        {
            return NamePattern().IsMatch(name);
        }

        public static RedisKey ConfirmationKey(string name, uint user)
        {
            return $"fb:nexon:confirmation:{name}:{user}";
        }

        [GeneratedRegex(@"\A[a-z0-9]{4,12}\z")]
        private static partial Regex NamePattern();
    }
}
