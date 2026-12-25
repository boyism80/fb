using System.Buffers.Binary;
using System.IO.Compression;
using System.IO.Hashing;

namespace Web.Images
{
    public static class PngImage
    {
        private const byte Rgb = 2;
        private const byte Indexed = 3;
        private const byte Rgba = 6;
        private const byte Up = 2;
        private static readonly byte[] Signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

        public static byte[] EncodeIndexed(byte[] pixels, int width, int height, byte[] palette)
        {
            return Encode(pixels, width, height, width, Indexed, palette);
        }

        public static byte[] EncodeRgb(byte[] pixels, int width, int height)
        {
            return Encode(pixels, width, height, width * 3, Rgb, []);
        }

        public static byte[] EncodeRgba(byte[] pixels, int width, int height)
        {
            return Encode(pixels, width, height, width * 4, Rgba, []);
        }

        private static byte[] Encode(byte[] pixels, int width, int height, int stride, byte colorType, byte[] palette)
        {
            var header = new byte[13];
            BinaryPrimitives.WriteInt32BigEndian(header, width);
            BinaryPrimitives.WriteInt32BigEndian(header.AsSpan(4), height);
            header[8] = 8;
            header[9] = colorType;

            using var compressed = new MemoryStream();
            using (var deflate = new ZLibStream(compressed, CompressionLevel.Optimal, leaveOpen: true))
            {
                var line = new byte[stride + 1];
                line[0] = Up;
                for (var y = 0; y < height; y++)
                {
                    for (var x = 0; x < stride; x++)
                    {
                        var above = y == 0 ? 0 : pixels[(y - 1) * stride + x];
                        line[x + 1] = (byte)(pixels[y * stride + x] - above);
                    }

                    deflate.Write(line);
                }
            }

            using var image = new MemoryStream();
            image.Write(Signature);
            WriteChunk(image, "IHDR"u8, header);
            if (palette.Length > 0)
            {
                WriteChunk(image, "PLTE"u8, palette);
            }

            WriteChunk(image, "IDAT"u8, compressed.ToArray());
            WriteChunk(image, "IEND"u8, []);
            return image.ToArray();
        }

        private static void WriteChunk(Stream image, ReadOnlySpan<byte> type, ReadOnlySpan<byte> data)
        {
            var number = new byte[sizeof(uint)];
            BinaryPrimitives.WriteInt32BigEndian(number, data.Length);
            image.Write(number);
            image.Write(type);
            image.Write(data);

            var crc = new Crc32();
            crc.Append(type);
            crc.Append(data);
            BinaryPrimitives.WriteUInt32BigEndian(number, BitConverter.ToUInt32(crc.GetCurrentHash()));
            image.Write(number);
        }
    }
}
