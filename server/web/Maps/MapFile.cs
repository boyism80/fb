using Fb.Model;
using System.Buffers.Binary;

namespace Web.Maps
{
    public class MapFile
    {
        private const int TileSize = 4;

        public int Width { get; private init; }
        public int Height { get; private init; }
        public ushort[] Tiles { get; private init; }
        public ushort[] Objects { get; private init; }
        public int[] Blocks { get; private init; }
        public int[] Exits { get; private init; }

        public static async Task<MapFile> ReadAsync(string directory, uint id, CancellationToken cancellationToken)
        {
            var file = Path.Combine(directory, $"{id:D6}");
            if (Table.Map.ContainsKey(id) == false || File.Exists($"{file}.map") == false)
            {
                return null;
            }

            var tiles = await File.ReadAllBytesAsync($"{file}.map", cancellationToken);
            var width = BinaryPrimitives.ReadUInt16BigEndian(tiles);
            var height = BinaryPrimitives.ReadUInt16BigEndian(tiles.AsSpan(2));
            if (width == 0 || height == 0)
            {
                return null;
            }

            var blocks = File.Exists($"{file}.block") ? await File.ReadAllBytesAsync($"{file}.block", cancellationToken) : [];
            var cells = Enumerable.Range(1, width * height);
            return new MapFile
            {
                Width = width,
                Height = height,
                Tiles = cells.Select(cell => BinaryPrimitives.ReadUInt16BigEndian(tiles.AsSpan(cell * TileSize))).ToArray(),
                Objects = cells.Select(cell => BinaryPrimitives.ReadUInt16BigEndian(tiles.AsSpan(cell * TileSize + 2))).ToArray(),
                Blocks = Enumerable.Range(1, Math.Max(0, blocks.Length / TileSize - 1))
                    .Select(i => (X: BinaryPrimitives.ReadUInt16LittleEndian(blocks.AsSpan(i * TileSize)), Y: BinaryPrimitives.ReadUInt16LittleEndian(blocks.AsSpan(i * TileSize + 2))))
                    .Where(point => point.X < width && point.Y < height)
                    .Select(point => point.Y * width + point.X)
                    .ToArray(),
                Exits = Table.Warp.TryGetValue(id, out var warps)
                    ? warps.Select(warp => warp.Before).Where(point => point.X < width && point.Y < height).Select(point => point.Y * width + point.X).ToArray()
                    : []
            };
        }
    }
}
