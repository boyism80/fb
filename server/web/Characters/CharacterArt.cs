using Http.Model;

namespace Web.Characters
{
    public class CharacterArt
    {
        private record Piece(string Part, int Dress, int Frame, byte Color);

        private const int Front = 2;
        private const int Stand = 3 * Front;
        private const int ArmedStand = Stand + 12;
        private const int WeaponRange = 10000;
        private const int SpecialHair = 900;
        private static readonly string[] WeaponParts = ["sword", "spear", "bow", "fan"];
        private static readonly int[] WeaponOrders = [12, 32, 52, 12];

        private readonly bool _layered;
        private readonly int _zoom;
        private readonly ArtPack<CharacterLooks> _characters;
        private readonly ArtPack<MobLooks> _mobs;

        public CharacterArt(string directory, ClientUiMode uiMode)
        {
            _layered = uiMode == ClientUiMode.New;
            _zoom = _layered ? 1 : 2;
            var version = _layered ? "651" : "550";
            _characters = new ArtPack<CharacterLooks>(Path.Combine(directory, $"character-{version}.pack.gz"));
            _mobs = new ArtPack<MobLooks>(Path.Combine(directory, $"mob-{version}.pack.gz"));
        }

        public byte[] Draw(CharacterLook look)
        {
            var layers = look.Disguise is { } disguise ? CutMob(disguise, look.ArmorDye ?? 0) : CutCharacter(look);
            return layers.Count == 0 ? null : Layer.Compose(layers, _zoom);
        }

        private List<Layer> CutMob(ushort number, byte color)
        {
            var mob = _mobs.Looks.Looks.ElementAtOrDefault(number - 1);
            var frame = mob?.Animations[Front].FirstOrDefault() ?? mob?.Animations.SelectMany(frames => frames).FirstOrDefault(found => found != null);
            return frame == null ? [] : [_mobs.Cut(frame, _mobs.Looks.Palettes[mob.Palette], color)];
        }

        private List<Layer> CutCharacter(CharacterLook look)
        {
            var weapon = look.Weapon is { } worn && worn.Dress / WeaponRange < WeaponParts.Length
                ? Wear(WeaponParts[worn.Dress / WeaponRange], worn, look.WeaponDye, worn.Dress % WeaponRange)
                : null;
            var bodyFrame = weapon == null ? Stand : ArmedStand;
            var order = Stand + (weapon == null ? 0 : WeaponOrders[look.Weapon.Dress / WeaponRange]);
            var armor = Wear("body", look.Armor, null, look.Armor?.Dress ?? 0);
            var body = armor is { Dress: > 0 } ? armor.Dress : look.Gender;
            var pieces = new Dictionary<char, Piece>
            {
                ['b'] = new Piece("body", body, _layered ? bodyFrame : order, look.ArmorDye ?? armor?.Color ?? 0),
                ['s'] = Wear("shield", look.Shield, look.ShieldDye, look.Shield?.Dress ?? 0),
                ['w'] = weapon
            };
            if (_layered)
            {
                var helmet = Wear("helmet", look.Helmet, null, look.Helmet?.Dress ?? 0);
                pieces['f'] = new Piece("face", look.Face, Stand, look.HairColor);
                pieces['c'] = helmet;
                pieces['h'] = helmet == null ? new Piece("hair", (byte)look.Hair, Stand, look.HairColor) : null;
            }
            else
            {
                pieces['h'] = Has("head", look.Hair)
                    ? new Piece("head", look.Hair, order, look.HairColor)
                    : new Piece("headsp", look.Hair - SpecialHair, order, look.HairColor);
            }

            return _characters.Looks.Order[order]
                .Select(key => Cut(pieces.GetValueOrDefault(key)))
                .Where(layer => layer != null)
                .ToList();
        }

        private Piece Wear(string part, WornLook worn, byte? dye, int dress)
        {
            return worn != null && Has(part, dress) ? new Piece(part, dress, Stand, dye ?? worn.Color) : null;
        }

        private bool Has(string part, int dress)
        {
            return _characters.Looks.Parts.TryGetValue(part, out var found) && dress < found.Looks.Length;
        }

        private Layer Cut(Piece piece)
        {
            var part = piece == null ? null : _characters.Looks.Parts.GetValueOrDefault(piece.Part);
            var dress = part?.Looks.ElementAtOrDefault(piece.Dress);
            var frame = dress?.Frames.ElementAtOrDefault(piece.Frame);
            return frame == null ? null : _characters.Cut(frame, part.Palettes[dress.Palette], piece.Color);
        }
    }
}
