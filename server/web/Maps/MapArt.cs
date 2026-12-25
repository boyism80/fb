using System.IO.Compression;
using Web.Images;

namespace Web.Maps
{
    public class MapArt
    {
        private record struct Frame(int Palette, long Offset, int Length);

        private const int Size = 754;
        private const int Channels = 4;
        private const int PaletteSize = 256 * 3;
        private static readonly byte[] ExitColor = [0x3F, 0x8F, 0xD0];

        private readonly Microsoft.Win32.SafeHandles.SafeFileHandle _file;
        private readonly int _cell;
        private readonly byte[][] _palettes;
        private readonly Frame[] _tiles;
        private readonly Frame[] _objects;
        private readonly ushort[][] _stacks;

        public MapArt(string pack)
        {
            using var reader = new BinaryReader(File.OpenRead(pack));
            _cell = reader.ReadInt32();
            _palettes = new byte[reader.ReadInt32()][];
            _tiles = new Frame[reader.ReadInt32()];
            _objects = new Frame[reader.ReadInt32()];
            _stacks = new ushort[reader.ReadInt32()][];
            for (var i = 0; i < _palettes.Length; i++)
            {
                _palettes[i] = reader.ReadBytes(PaletteSize);
            }

            var end = ReadFrames(reader, _objects, ReadFrames(reader, _tiles, 0));
            for (var i = 0; i < _stacks.Length; i++)
            {
                _stacks[i] = new ushort[reader.ReadByte()];
                for (var piece = 0; piece < _stacks[i].Length; piece++)
                {
                    _stacks[i][piece] = reader.ReadUInt16();
                }
            }

            var start = reader.BaseStream.Position;
            if (start + end != reader.BaseStream.Length)
            {
                throw new InvalidDataException($"{pack} is broken");
            }

            MoveFrames(_tiles, start);
            MoveFrames(_objects, start);
            _file = File.OpenHandle(pack);
        }

        public byte[] Draw(MapFile map)
        {
            var cell = Math.Clamp(Size / Math.Max(map.Width, map.Height), 1, _cell);
            var width = map.Width * cell;
            var height = map.Height * cell;
            var image = new byte[width * height * 3];
            var tiles = new Dictionary<int, byte[]>();
            var pieces = new Dictionary<int, byte[]>();
            for (var i = 0; i < map.Tiles.Length; i++)
            {
                Paint(i % map.Width, i / map.Width, Load(tiles, _tiles, map.Tiles[i]));
            }

            for (var i = 0; i < map.Objects.Length; i++)
            {
                var id = map.Objects[i];
                if (id == 0 || id > _stacks.Length)
                {
                    continue;
                }

                var stack = _stacks[id - 1];
                for (var piece = 0; piece < stack.Length; piece++)
                {
                    Paint(i % map.Width, i / map.Width - piece, Load(pieces, _objects, stack[piece]));
                }
            }

            var exit = Enumerable.Range(0, cell * cell).SelectMany(_ => ExitColor.Select(x => (byte)(x / 2)).Append((byte)127)).ToArray();
            foreach (var i in map.Exits)
            {
                Paint(i % map.Width, i / map.Width, exit);
            }

            return PngImage.EncodeRgb(image, width, height);

            byte[] Load(Dictionary<int, byte[]> loaded, Frame[] frames, int index)
            {
                if (index >= frames.Length || frames[index].Length == 0)
                {
                    return null;
                }

                if (loaded.TryGetValue(index, out var pixels) == false)
                {
                    pixels = Shrink(frames[index], cell);
                    loaded.Add(index, pixels);
                }

                return pixels;
            }

            void Paint(int column, int row, byte[] pixels)
            {
                if (pixels == null || row < 0)
                {
                    return;
                }

                for (var y = 0; y < cell; y++)
                {
                    var target = ((row * cell + y) * width + column * cell) * 3;
                    for (var source = y * cell * Channels; source < (y + 1) * cell * Channels; source += Channels, target += 3)
                    {
                        var hidden = 255 - pixels[source + 3];
                        for (var channel = 0; channel < 3; channel++)
                        {
                            image[target + channel] = (byte)(pixels[source + channel] + image[target + channel] * hidden / 255);
                        }
                    }
                }
            }
        }

        private byte[] Shrink(Frame frame, int cell)
        {
            var compressed = new byte[frame.Length];
            RandomAccess.Read(_file, compressed, frame.Offset);
            var source = new byte[_cell * _cell];
            using (var deflate = new DeflateStream(new MemoryStream(compressed), CompressionMode.Decompress))
            {
                deflate.ReadExactly(source);
            }

            var palette = _palettes[frame.Palette];
            var sums = new int[cell * cell * Channels];
            for (var i = 0; i < source.Length; i++)
            {
                if (source[i] == 0)
                {
                    continue;
                }

                var color = palette.AsSpan(source[i] * 3, 3);
                var (x, y) = (i % _cell, i / _cell);
                for (var row = y * cell / _cell; row * _cell < (y + 1) * cell; row++)
                {
                    var tall = Math.Min((y + 1) * cell, (row + 1) * _cell) - Math.Max(y * cell, row * _cell);
                    for (var column = x * cell / _cell; column * _cell < (x + 1) * cell; column++)
                    {
                        var area = tall * (Math.Min((x + 1) * cell, (column + 1) * _cell) - Math.Max(x * cell, column * _cell));
                        var target = (row * cell + column) * Channels;
                        sums[target] += color[0] * area;
                        sums[target + 1] += color[1] * area;
                        sums[target + 2] += color[2] * area;
                        sums[target + 3] += byte.MaxValue * area;
                    }
                }
            }

            return Array.ConvertAll(sums, x => (byte)(x / (_cell * _cell)));
        }

        private static long ReadFrames(BinaryReader reader, Frame[] frames, long offset)
        {
            for (var i = 0; i < frames.Length; i++)
            {
                frames[i] = new Frame(reader.ReadUInt16(), offset, reader.ReadInt32());
                offset += frames[i].Length;
            }

            return offset;
        }

        private static void MoveFrames(Frame[] frames, long start)
        {
            for (var i = 0; i < frames.Length; i++)
            {
                frames[i].Offset += start;
            }
        }
    }
}
