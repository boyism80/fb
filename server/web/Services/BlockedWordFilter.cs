using Fb.Model;
using System.Text.RegularExpressions;

namespace Web.Services
{
    public static class BlockedWordFilter
    {
        public static string Filter(string text)
        {
            var words = Table.BlockedWord;
            var sources = words.Values.Select(x => x.Src).Where(x => string.IsNullOrEmpty(x) == false).OrderByDescending(x => x.Length).ToList();
            if (sources.Count == 0 || string.IsNullOrEmpty(text))
            {
                return text;
            }

            var pattern = string.Join("|", sources.Select(Regex.Escape));
            return Regex.Replace(text, pattern, match => words[match.Value]?.Dst ?? match.Value, RegexOptions.CultureInvariant);
        }
    }
}
