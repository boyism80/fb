using System.Globalization;
using System.IO.Compression;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace ClientArt
{
    public static class EffectUsage
    {
        private static readonly Regex Comment = new Regex("--.*", RegexOptions.Compiled);
        private static readonly Regex Use = new Regex(@":effect\((?<value>[^()]*)\)|\b\w*effect\w*\s*=\s*(?<value>\{[^}]*\}|[^,})]+)", RegexOptions.Compiled | RegexOptions.IgnoreCase);
        private static readonly Regex Number = new Regex(@"(?<![\w.])(?:0x(?<hex>[0-9A-Fa-f]+)|(?<dec>\d+))(?![\w.])", RegexOptions.Compiled);

        public static void Export(string scripts, string output)
        {
            var effects = new SortedDictionary<int, SortedSet<uint>>();
            foreach (var file in Directory.EnumerateFiles(scripts, "*.lua", SearchOption.AllDirectories))
            {
                var isSpell = Path.GetFileName(Path.GetDirectoryName(file)) == "spell";
                foreach (var line in File.ReadLines(file))
                {
                    foreach (Match use in Use.Matches(Comment.Replace(line, string.Empty)))
                    {
                        foreach (Match number in Number.Matches(use.Groups["value"].Value))
                        {
                            var effect = number.Groups["hex"].Success
                                ? int.Parse(number.Groups["hex"].Value, NumberStyles.HexNumber, CultureInfo.InvariantCulture)
                                : int.Parse(number.Groups["dec"].Value, CultureInfo.InvariantCulture);
                            if (effects.TryGetValue(effect, out var spells) == false)
                            {
                                spells = new SortedSet<uint>();
                                effects.Add(effect, spells);
                            }

                            if (isSpell && uint.TryParse(Path.GetFileNameWithoutExtension(file), out var spell))
                            {
                                spells.Add(spell);
                            }
                        }
                    }
                }
            }

            using (var file = File.Create(Path.Combine(output, "effect-usage.json.gz")))
            using (var gzip = new GZipStream(file, CompressionLevel.Optimal))
            {
                JsonSerializer.Serialize(gzip, effects);
            }

            Console.WriteLine($"effect-usage: {effects.Count} effects");
        }
    }
}
