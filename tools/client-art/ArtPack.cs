using System.Buffers.Binary;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text.Json;
using MapEditor.Format;

namespace ClientArt
{
    public class ArtPack
    {
        private const byte FirstVisible = 2;

        private readonly Dictionary<string, int> _ids = new Dictionary<string, int>();
        private readonly List<int> _sizes = new List<int>();
        private readonly MemoryStream _pixels = new MemoryStream();

        public int[] Add(Epf epf, int index)
        {
            if (index < 0 || index >= epf.Count)
            {
                return null;
            }

            var frame = epf[index];
            if (frame.Width <= 0 || frame.Height <= 0)
            {
                return null;
            }

            var source = epf.Blob(frame.Blob).AsSpan(frame.PixelOffset, frame.Width * frame.Height);
            var left = frame.Width;
            var top = frame.Height;
            var right = 0;
            var bottom = 0;
            for (int i = 0; i < source.Length; i++)
            {
                if (source[i] >= FirstVisible)
                {
                    left = Math.Min(left, i % frame.Width);
                    right = Math.Max(right, i % frame.Width + 1);
                    top = Math.Min(top, i / frame.Width);
                    bottom = i / frame.Width + 1;
                }
            }

            if (right == 0)
            {
                return null;
            }

            var width = right - left;
            var height = bottom - top;
            var pixels = new byte[width * height];
            for (int y = 0; y < height; y++)
            {
                for (int x = 0; x < width; x++)
                {
                    var pixel = source[(top + y) * frame.Width + left + x];
                    pixels[y * width + x] = pixel < FirstVisible ? (byte)0 : pixel;
                }
            }

            var key = $"{width}:{Convert.ToHexString(SHA256.HashData(pixels))}";
            if (_ids.TryGetValue(key, out var id) == false)
            {
                id = _ids.Count;
                _ids.Add(key, id);
                _sizes.Add(width);
                _sizes.Add(height);
                _pixels.Write(pixels);
            }

            return new[] { id, frame.Left + left, frame.Top + top };
        }

        public void Save(string folder, string name, object looks)
        {
            var header = JsonSerializer.SerializeToUtf8Bytes(new { sizes = _sizes, looks });
            Span<byte> length = stackalloc byte[4];
            BinaryPrimitives.WriteInt32LittleEndian(length, header.Length);
            using (var file = File.Create(Path.Combine(folder, $"{name}.pack.gz")))
            using (var gzip = new GZipStream(file, CompressionLevel.Optimal))
            {
                gzip.Write(length);
                gzip.Write(header);
                _pixels.WriteTo(gzip);
            }

            Console.WriteLine($"{name}: {_ids.Count} frames, {_pixels.Length} pixels");
        }
    }
}
