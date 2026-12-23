using Fb.Model;
using Fb.Model.EnumValue;
using Http.Extension;

namespace AdminTool.Services
{
    public sealed record ItemLook(uint Id, string Name, ItemSlot? Slot, ushort Look, byte Color, ushort? Dress, byte? Gender);

    public sealed record MobLook(uint Id, string Name, bool Npc, ushort Look, byte Color, CharacterLook Character);

    public sealed record EffectLook(int Id, string[] Spells);

    public enum ItemSlot
    {
        Armor,
        Weapon,
        Shield,
        Helmet
    }

    public sealed class LookCatalog
    {
        public List<ItemLook> Items { get; init; }
        public List<MobLook> Mobs { get; init; }
        public List<EffectLook> Effects { get; init; }

        public static LookCatalog Create(Dictionary<int, uint[]> effectUsage)
        {
            var mobs = Table.Mob.Values.Select(mob => Create(mob, mob.Appearance, npc: false));
            var npcs = Table.Npc.Values.Select(npc => Create(npc, npc.Appearance, npc: true));
            return new LookCatalog
            {
                Items = Table.Item.Values.Select(Create).ToList(),
                Mobs = mobs.Concat(npcs).ToList(),
                Effects = effectUsage.Select(pair => new EffectLook(pair.Key, SpellNames(pair.Value))).ToList()
            };
        }

        private static ItemLook Create(Fb.Model.Item item)
        {
            var slot = item.Type switch
            {
                ItemType.Armor => ItemSlot.Armor,
                ItemType.Weapon => ItemSlot.Weapon,
                ItemType.Shield => ItemSlot.Shield,
                ItemType.Helmet => ItemSlot.Helmet,
                _ => (ItemSlot?)null
            };
            var dress = slot.HasValue && item is Fb.Model.Equipment equipment ? equipment.Dress : (ushort?)null;
            var gender = item.Condition?.FirstOrDefault(condition => condition.Header == Fb.Model.EnumValue.Dsl.Gender);
            return new ItemLook(
                item.Id,
                item.Name.ToText("ko"),
                slot,
                item.Look,
                item.Color,
                dress,
                gender == null ? null : (byte)Enum.Parse<Gender>(gender.Params[0].ToString(), ignoreCase: true));
        }

        private static MobLook Create(Fb.Model.Object model, uint? appearance, bool npc)
        {
            var character = appearance is { } id && Table.Appearance.TryGetValue(id, out var found)
                ? CharacterLook.From(found)
                : null;
            return new MobLook(model.Id, model.Name.ToText("ko"), npc, model.Look, model.Color, character);
        }

        private static string[] SpellNames(uint[] spells)
        {
            return spells
                .Where(Table.Spell.ContainsKey)
                .Select(id => Table.Spell[id].Name.ToText("ko"))
                .Distinct()
                .ToArray();
        }
    }
}
