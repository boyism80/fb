using Fb.Model.EnumValue;

namespace Http.Model
{
    public enum ClientUiMode : byte
    {
        Old = 0,
        New = 1
    }

    public abstract class CharacterTicket
    {
        public static readonly TimeSpan Ttl = TimeSpan.FromMinutes(30);

        public uint World { get; set; }
        public uint User { get; set; }
        public string Name { get; set; }
        public Role Role { get; set; }
        public ClientUiMode UiMode { get; set; }
    }
}
