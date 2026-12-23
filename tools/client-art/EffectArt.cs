namespace ClientArt
{
    public static class EffectArt
    {
        private const int HeaderValues = 7;
        private const int FrameValues = 4;

        public static void Export(ClientFolder client, string version, string output)
        {
            var archive = client["efx.dat"];
            var table = SealedTable.Read(archive.Get("effect.tbl"));
            var palettes = Palettes.Read(archive.Get("effect.pal"));
            var framePalettes = archive.Get("effect.frm");
            var paletteCount = BitConverter.ToInt32(framePalettes, 0);
            var paletteStart = framePalettes.Length - paletteCount * 4;
            var epf = archive.Contains("effect.epf") ? client.ReadChunks("efx.dat", "effect") : ReadSplit(client);
            var pack = new ArtPack();
            var looks = new List<object>();
            var position = 1;
            for (int i = 0; i < table[0]; i++)
            {
                var lengths = new[] { table[position + 1], table[position + 4] };
                position += HeaderValues;
                var layers = new List<object>();
                foreach (var length in lengths)
                {
                    var frames = new List<object>();
                    for (int f = 0; f < length; f++)
                    {
                        var index = table[position];
                        var palette = index >= 0 && index < paletteCount ? Math.Max(0, BitConverter.ToInt32(framePalettes, paletteStart + index * 4)) : 0;
                        frames.Add(new { frame = pack.Add(epf, index), palette = palette % palettes.Count, delay = table[position + 1] });
                        position += FrameValues;
                    }

                    layers.Add(frames);
                }

                looks.Add(layers);
            }

            pack.Save(output, $"effect-{version}", new { palettes, looks });
        }

        private static MapEditor.Format.Epf ReadSplit(ClientFolder client)
        {
            var epf = new MapEditor.Format.Epf();
            for (int i = 0; client.Contains($"efx{i}.dat"); i++)
            {
                epf.Append(client[$"efx{i}.dat"].Get($"effect{i}.epf"));
            }

            return epf;
        }
    }
}
