using System.IO.Compression;
using MapEditor.Format;

namespace ClientArt
{
    public static class MapArt
    {
        private const int Cell = 48;

        public static void Export(ClientFolder client, string file)
        {
            var archive = client["tile.dat"];
            var tilePalettes = Palettes.Read(archive.Get("tile.pal"));
            var objectPalettes = Palettes.Read(archive.Get("tilec.pal"));
            var stacks = SObjTable.Read(archive.Get("sobj.tbl"));
            var tiles = Pack(client.ReadChunks("tile.dat", "tile"), Tbl.Read(archive.Get("tile.tbl"), shortCount: true), tilePalettes.Count, 0);
            var objects = Pack(client.ReadChunks("tile.dat", "tilec"), Tbl.Read(archive.Get("tilec.tbl"), shortCount: true), objectPalettes.Count, tilePalettes.Count);

            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(file)));
            using var writer = new BinaryWriter(File.Create(file));
            writer.Write(Cell);
            writer.Write(tilePalettes.Count + objectPalettes.Count);
            writer.Write(tiles.Count);
            writer.Write(objects.Count);
            writer.Write(stacks.Count);
            foreach (var palette in tilePalettes.Concat(objectPalettes))
            {
                writer.Write(palette);
            }

            foreach (var (palette, pixels) in tiles.Concat(objects))
            {
                writer.Write((ushort)palette);
                writer.Write(pixels.Length);
            }

            for (int id = 1; id <= stacks.Count; id++)
            {
                var frames = stacks.Find(id).Frames;
                writer.Write((byte)frames.Length);
                foreach (var frame in frames)
                {
                    writer.Write(frame);
                }
            }

            foreach (var (_, pixels) in tiles.Concat(objects))
            {
                writer.Write(pixels);
            }

            Console.WriteLine($"map: {tiles.Count} tiles, {objects.Count} object frames, {writer.BaseStream.Position} bytes");
        }

        private static List<(int Palette, byte[] Pixels)> Pack(Epf epf, ushort[] table, int palettes, int firstPalette)
        {
            return Enumerable.Range(0, epf.Count).AsParallel().AsOrdered().Select(index =>
            {
                var frame = epf[index];
                var palette = index < table.Length ? table[index] : 0;
                if (index == 0 || frame.Width <= 0 || frame.Height <= 0 || palette >= palettes)
                {
                    return (0, Array.Empty<byte>());
                }

                var source = epf.Blob(frame.Blob).AsSpan(frame.PixelOffset, frame.Width * frame.Height);
                var pixels = new byte[Cell * Cell];
                for (int y = 0; y < frame.Height; y++)
                {
                    source.Slice(y * frame.Width, frame.Width).CopyTo(pixels.AsSpan((frame.Top + y) * Cell + frame.Left));
                }

                using var stream = new MemoryStream();
                using (var deflate = new DeflateStream(stream, CompressionLevel.SmallestSize))
                {
                    deflate.Write(pixels);
                }

                return (firstPalette + palette, stream.ToArray());
            }).ToList();
        }
    }
}
