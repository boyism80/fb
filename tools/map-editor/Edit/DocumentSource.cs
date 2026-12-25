namespace MapEditor.Edit
{
    [Flags]
    public enum DocumentParts
    {
        None = 0,
        Cells = 1,
        Npcs = 2,
        Mobs = 4,
        Warps = 8,
    }

    public class DocumentSource
    {
        public byte[] Map { get; set; }
        public byte[] Block { get; set; }
        public string Npcs { get; set; }
        public string Mobs { get; set; }
        public string Warps { get; set; }
    }
}
