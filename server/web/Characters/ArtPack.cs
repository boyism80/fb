using System.IO.Compression;
using System.Text.Json;

namespace Web.Characters
{
    public class ArtPack<TLooks>
    {
        private record Header(int[] Sizes, TLooks Looks);
        private record struct Frame(int Offset, int Width, int Height);

        private static readonly JsonSerializerOptions Format = new(JsonSerializerDefaults.Web);

        private readonly byte[] _pixels;
        private readonly Frame[] _frames;

        public ArtPack(string path)
        {
            using var gzip = new GZipStream(File.OpenRead(path), CompressionMode.Decompress);
            using var reader = new BinaryReader(gzip);
            var text = new byte[reader.ReadInt32()];
            reader.BaseStream.ReadExactly(text);
            var header = JsonSerializer.Deserialize<Header>(text, Format);
            Looks = header.Looks;

            var size = 0;
            _frames = new Frame[header.Sizes.Length / 2];
            for (var i = 0; i < _frames.Length; i++)
            {
                _frames[i] = new Frame(size, header.Sizes[i * 2], header.Sizes[i * 2 + 1]);
                size += _frames[i].Width * _frames[i].Height;
            }

            _pixels = new byte[size];
            reader.BaseStream.ReadExactly(_pixels);
        }

        public TLooks Looks { get; }

        public Layer Cut(int[] frame, byte[] palette, byte color)
        {
            var (offset, width, height) = _frames[frame[0]];
            return new Layer(_pixels.AsMemory(offset, width * height), width, height, frame[1], frame[2], palette, color);
        }
    }
}
