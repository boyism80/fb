using System.Buffers.Binary;

namespace ClientArt
{
    public static class SealedTable
    {
        private static readonly byte[] Key =
        {
            75, 82, 77, 80, 74, 67, 79, 67, 16, 89, 74, 91, 70, 81, 87, 74, 67, 69, 77, 86, 74, 75, 85, 72, 75, 78, 71
        };

        private const uint KeyStart = 0xFEDCBA98;
        private const uint OddBits = 0xAAAAAAAA;
        private const uint EvenBits = 0x55555555;

        public static int[] Read(byte[] bytes)
        {
            var values = new int[bytes.Length / 8];
            Span<byte> plain = stackalloc byte[8];
            for (int i = 0; i < values.Length; i++)
            {
                var position = (uint)i * 4;
                var key = (int)((KeyStart - position) % (uint)Key.Length);
                for (int b = 0; b < 8; b++)
                {
                    plain[b] = (byte)(bytes[i * 8 + b] ^ Key[key]);
                    key = (key + Key.Length - 1) % Key.Length;
                }

                var high = BinaryPrimitives.ReadUInt32BigEndian(plain);
                var low = BinaryPrimitives.ReadUInt32BigEndian(plain[4..]);
                if (((high & EvenBits) | (low & OddBits)) != position)
                {
                    throw new InvalidDataException($"Sealed table is broken at value {i}");
                }

                values[i] = (int)((high & OddBits) | (low & EvenBits));
            }

            return values;
        }
    }
}
