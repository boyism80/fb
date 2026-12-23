namespace ClientArt
{
    public static class Palettes
    {
        public static List<byte[]> Read(byte[] bytes)
        {
            var palettes = new List<byte[]>();
            var count = BitConverter.ToInt32(bytes, 0);
            var position = 4;
            for (int i = 0; i < count; i++)
            {
                position += 32 + BitConverter.ToInt32(bytes, position + 24) * 2;
                var colors = new byte[256 * 3];
                for (int c = 0; c < 256; c++)
                {
                    bytes.AsSpan(position + c * 4, 3).CopyTo(colors.AsSpan(c * 3));
                }

                position += 1024;
                palettes.Add(colors);
            }

            return palettes;
        }
    }
}
