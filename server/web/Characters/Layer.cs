using Web.Images;

namespace Web.Characters
{
    public record Layer(ReadOnlyMemory<byte> Pixels, int Width, int Height, int Left, int Top, byte[] Palette, byte Color)
    {
        private const int Channels = 4;
        private const int FirstDyed = 48;
        private const int DyeStep = 8;

        public static byte[] Compose(IReadOnlyCollection<Layer> layers, int zoom)
        {
            var left = layers.Min(layer => layer.Left);
            var top = layers.Min(layer => layer.Top);
            var width = (layers.Max(layer => layer.Left + layer.Width) - left) * zoom;
            var height = (layers.Max(layer => layer.Top + layer.Height) - top) * zoom;
            var image = new byte[width * height * Channels];
            foreach (var layer in layers)
            {
                layer.Paint(image, width, left, top, zoom);
            }

            return PngImage.EncodeRgba(image, width, height);
        }

        private void Paint(byte[] image, int width, int left, int top, int zoom)
        {
            var pixels = Pixels.Span;
            for (var y = 0; y < Height * zoom; y++)
            {
                for (var x = 0; x < Width * zoom; x++)
                {
                    var index = pixels[y / zoom * Width + x / zoom];
                    if (index == 0)
                    {
                        continue;
                    }

                    if (index >= FirstDyed)
                    {
                        index = (byte)(index + DyeStep * Color);
                    }

                    var target = (((Top - top) * zoom + y) * width + (Left - left) * zoom + x) * Channels;
                    Palette.AsSpan(index * 3, 3).CopyTo(image.AsSpan(target));
                    image[target + 3] = byte.MaxValue;
                }
            }
        }
    }
}
