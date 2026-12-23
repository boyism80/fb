namespace ClientArt
{
    public static class MobArt
    {
        private const int FirstStanding = 1;
        private const int LastWalking = 8;

        public static void Export(ClientFolder client, string version, string output)
        {
            var archive = client["mon.dat"];
            var palettes = Palettes.Read(archive.Get("monster.pal"));
            var epf = archive.Contains("monster.epf") ? client.ReadChunks("mon.dat", "monster") : client.ReadChunks("mon.dat", "mon");
            var bytes = archive.Get("monster.dna");
            var pack = new ArtPack();
            var looks = new List<object>();
            var count = BitConverter.ToInt32(bytes, 0);
            var position = 4;
            for (int i = 0; i < count; i++)
            {
                var first = BitConverter.ToInt32(bytes, position);
                var animations = bytes[position + 4];
                var palette = BitConverter.ToUInt16(bytes, position + 6) % palettes.Count;
                position += 8;

                var kept = Enumerable.Range(FirstStanding, LastWalking).Select(_ => Array.Empty<int[]>()).ToArray();
                for (int a = 0; a < animations; a++)
                {
                    var frames = BitConverter.ToUInt16(bytes, position);
                    position += 2;
                    if (a >= FirstStanding && a <= LastWalking)
                    {
                        var start = position;
                        kept[a - FirstStanding] = Enumerable.Range(0, frames)
                            .Select(f => pack.Add(epf, first + BitConverter.ToUInt16(bytes, start + f * 9)))
                            .ToArray();
                    }

                    position += frames * 9;
                }

                looks.Add(new { palette, animations = kept });
            }

            pack.Save(output, $"mob-{version}", new { palettes, looks });
        }
    }
}
