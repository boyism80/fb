using Fb.Model;
using System.Buffers.Binary;
using Web.Images;

namespace Web.Maps
{
    public class MapPlan
    {
        private enum Cell : byte { Void, Wall, Floor, Exit }

        private const byte Blocked = 0x0F;
        private static readonly byte[] Palette =
        [
            0x2B, 0x1A, 0x0A,
            0x7A, 0x4E, 0x1E,
            0xF0, 0xD9, 0xA0,
            0x3F, 0x8F, 0xD0
        ];

        private readonly HashSet<ushort> _solids;

        public MapPlan(string objectTable)
        {
            _solids = ReadSolids(File.ReadAllBytes(objectTable));
        }

        public byte[] Draw(MapFile map)
        {
            var doors = Table.DoorPair.Values.SelectMany(x => new[] { x.Open, x.Close }).ToHashSet();
            var cells = new byte[map.Tiles.Length];
            for (var i = 0; i < cells.Length; i++)
            {
                var wall = _solids.Contains(map.Objects[i]) && doors.Contains(map.Objects[i]) == false;
                cells[i] = (byte)(map.Tiles[i] == 0 ? Cell.Void : wall ? Cell.Wall : Cell.Floor);
            }

            Mark(map.Blocks, Cell.Wall);
            Mark(map.Exits, Cell.Exit);
            return PngImage.EncodeIndexed(cells, map.Width, map.Height, Palette);

            void Mark(int[] targets, Cell cell)
            {
                foreach (var target in targets.Where(x => cells[x] != (byte)Cell.Void))
                {
                    cells[target] = (byte)cell;
                }
            }
        }

        private static HashSet<ushort> ReadSolids(ReadOnlySpan<byte> table)
        {
            var solids = new HashSet<ushort>();
            var count = BinaryPrimitives.ReadUInt32LittleEndian(table);
            var record = table[6..];
            for (uint id = 1; id < count; id++)
            {
                if ((record[5] & Blocked) == Blocked)
                {
                    solids.Add((ushort)id);
                }

                record = record[(7 + record[6] * sizeof(ushort))..];
            }

            return solids;
        }
    }
}
