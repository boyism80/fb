using MapEditor.Format;

namespace ClientArt
{
    public static class ItemArt
    {
        public static void Export(ClientFolder client, string version, string output)
        {
            var archive = client["misc.dat"];
            var table = SealedTable.Read(archive.Get("item.tbl"));
            var palettes = Palettes.Read(archive.Get("item.pal"));
            var epf = new Epf();
            epf.Append(archive.Get("item.epf"));

            var pack = new ArtPack();
            var looks = Enumerable.Range(0, Math.Min(table[0], epf.Count))
                .Select(i => new { palette = table[1 + i * 5 + 1] % palettes.Count, frame = pack.Add(epf, i) })
                .ToArray();
            pack.Save(output, $"item-{version}", new { palettes, looks });
        }
    }
}
