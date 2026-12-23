using System.Text;
using MapEditor.Format;

namespace ClientArt
{
    public static class CharacterArt
    {
        private static readonly string[] OldParts = { "head", "headsp", "body", "sword", "spear", "fan", "shield" };
        private static readonly string[] NewParts = { "face", "ace1", "hair", "ace2", "helmet", "body", "sword", "spear", "bow", "fan", "shield", "arrow" };

        private const int OldBodyFrames = 76;
        private const int OldGearFrames = 20;
        private const int NewFrames = 48;

        private const int HairShade = 0x83;
        private const byte HairShadeLevel = 23;

        public static void Export(ClientFolder client, string version, string output)
        {
            var archive = client["char.dat"];
            var layered = archive.Contains("xdrword.tbl");
            var pack = new ArtPack();
            var parts = new Dictionary<string, object>();
            foreach (var name in layered ? NewParts : OldParts)
            {
                var head = name is "head" or "headsp";
                var frames = layered ? NewFrames : head || name == "body" ? OldBodyFrames : OldGearFrames;
                var palettes = Palettes.Read(archive.Get($"{name}.pal"));
                if (head)
                {
                    palettes[0].AsSpan(HairShade * 3, 3).Fill(HairShadeLevel);
                }

                var epf = client.ReadChunks("char.dat", name);
                var table = SealedTable.Read(archive.Get($"{name}.tbl"));
                var looks = new List<object>();
                for (int i = 0; i < table[0]; i++)
                {
                    var palette = table[1 + i * 3 + 1] % palettes.Count;
                    var first = table[1 + i * 3 + 2];
                    looks.Add(new { palette, frames = Enumerable.Range(first, frames).Select(index => pack.Add(epf, index)).ToArray() });
                }

                parts.Add(name, new { palettes, looks });
            }

            pack.Save(output, $"character-{version}", new
            {
                parts,
                order = layered ? ReadOrder(archive.Get("xdrword.tbl"), 8) : ReadOrder(archive.Get("drworder.tbl"), 4),
                arrowOrder = layered ? ReadOrder(archive.Get("xdrword2.tbl"), 8) : null
            });
        }

        private static string[] ReadOrder(byte[] bytes, int layers)
        {
            return Enumerable.Range(0, bytes.Length / (layers + 1))
                .Select(i => Encoding.Latin1.GetString(bytes, i * (layers + 1), layers))
                .ToArray();
        }
    }
}
