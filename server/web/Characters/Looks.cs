namespace Web.Characters
{
    public record Dress(int Palette, int[][] Frames);
    public record Part(Dress[] Looks, byte[][] Palettes);
    public record CharacterLooks(string[] Order, Dictionary<string, Part> Parts);

    public record Mob(int Palette, int[][][] Animations);
    public record MobLooks(Mob[] Looks, byte[][] Palettes);
}
