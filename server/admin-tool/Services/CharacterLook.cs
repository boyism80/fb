using Fb.Model.EnumValue;
using Http.Model;

namespace AdminTool.Services
{
    public sealed record WornLook(uint? Item, ushort Dress, byte Color);

    public sealed class CharacterLook
    {
        public byte Gender { get; init; }
        public ushort Hair { get; init; }
        public byte HairColor { get; init; }
        public byte Face { get; init; }
        public WornLook Armor { get; init; }
        public byte? ArmorDye { get; init; }
        public WornLook Weapon { get; init; }
        public byte? WeaponDye { get; init; }
        public WornLook Shield { get; init; }
        public byte? ShieldDye { get; init; }
        public WornLook Helmet { get; init; }
        public ushort? Disguise { get; init; }

        public static CharacterLook From(Character character, IReadOnlyCollection<Item> equipped, bool showHelmet)
        {
            if (character.Mimicry is { } mimicry)
            {
                return new CharacterLook
                {
                    Gender = mimicry.Gender,
                    Hair = mimicry.Hair,
                    HairColor = mimicry.HairColor,
                    Armor = Copied(mimicry.Armor),
                    ArmorDye = mimicry.ArmorColor,
                    Weapon = Copied(mimicry.Weapon),
                    WeaponDye = mimicry.WeaponColor,
                    Shield = Copied(mimicry.Shield),
                    ShieldDye = mimicry.ShieldColor,
                    Disguise = mimicry.Disguise
                };
            }

            return new CharacterLook
            {
                Gender = character.Gender,
                Hair = character.Hair,
                HairColor = character.Color,
                Face = character.Face,
                Armor = Worn(equipped, ItemType.Armor),
                ArmorDye = character.ArmorColor,
                Weapon = Worn(equipped, ItemType.Weapon),
                WeaponDye = character.WeaponColor,
                Shield = Worn(equipped, ItemType.Shield),
                ShieldDye = character.ShieldColor,
                Helmet = showHelmet ? Worn(equipped, ItemType.Helmet) : null
            };
        }

        public static CharacterLook From(Fb.Model.Appearance appearance)
        {
            return new CharacterLook
            {
                Gender = (byte)appearance.Gender,
                Hair = appearance.Hair,
                HairColor = appearance.HairColor,
                Armor = Copied(appearance.Armor),
                ArmorDye = appearance.ArmorColor,
                Weapon = Copied(appearance.Weapon),
                WeaponDye = appearance.WeaponColor,
                Shield = Copied(appearance.Shield),
                ShieldDye = appearance.ShieldColor,
                Disguise = appearance.Disguise
            };
        }

        private static WornLook Copied(ushort? dress) => dress is { } value ? new WornLook(null, value, 0) : null;

        private static WornLook Worn(IEnumerable<Item> equipped, ItemType type)
        {
            var equipment = equipped
                .Select(item => Fb.Model.Table.Item.GetValueOrDefault(item.Model))
                .OfType<Fb.Model.Equipment>()
                .FirstOrDefault(model => model.Type == type);
            if (equipment == null)
            {
                return null;
            }

            var dress = type == ItemType.Weapon ? equipment.Dress : (byte)equipment.Dress;
            return new WornLook(equipment.Id, dress, equipment.Color);
        }
    }
}
