#include <fb/game/protocol/character/internal_info.h>
#include <macro.h>

#include <fb/game/client_amount.h>

#include <array>
#include <cstdint>
#include <iostream>
#include <memory>
#include <sstream>
#include <string>
#include <utility>

#ifndef BOT
#include <fb/game/group.h>
#include <fb/game/server.h>
#endif

using table = fb::model::table;

namespace fb::protocol::game::response {

#ifndef BOT
template <CLIENT_VERSION V>
internal_info<V>::internal_info(const fb::game::character& ch) :
    internal_info(fb::game::character_profile::from(ch))
{ }

template <CLIENT_VERSION V>
internal_info<V>::internal_info(fb::game::character_profile profile) :
    profile(std::move(profile))
{ }
#endif

#ifndef BOT
template <CLIENT_VERSION V>
void internal_info<V>::serialize_header(fb::stream_writer<big_endian>& writer) const
{
    auto& shown = this->profile.shown;
    writer.template write<int8_t>(this->profile.defense);
    writer.template write<int8_t>(this->profile.dam);
    writer.template write<int8_t>(this->profile.hit);
    writer.template write<std::string>(shown.clan_name);
    writer.template write<std::string>(shown.clan_title);
    writer.template write<std::string>(this->profile.title);

    if constexpr (V == fb::protocol::CLIENT_VERSION::v651)
        writer.template write<std::string>(shown.spouse);
    else if (shown.spouse.empty())
        writer.template write<std::string>(this->profile.group);
    else
        writer.template write<std::string>(shown.spouse + "\n" + this->profile.group);

    writer.template write<uint8_t>(shown.groupable);
    writer.template write<uint32_t>(fb::game::encode_client_amount(this->profile.remaining_exp));

    auto& name = table::promotion[shown.cls][shown.promotion].name;
    writer.template write<std::string>(name.has_value() ? fb::model::text(*name) : std::string{});
}

template <CLIENT_VERSION V>
void internal_info<V>::serialize_equipment_v651(fb::stream_writer<big_endian>& writer, const worn& eq) const
{
    if (eq.has_value() == false)
    {
        writer.template write<uint16_t>(0); // empty look = 0
        writer.template write<uint8_t>(0);
        writer.template write<std::string>("");
        writer.template write<std::string>(""); // unknown_name_b
        writer.template write<uint32_t>(0);     // unknown_u32
    }
    else
    {
        writer.template write<uint16_t>(eq->look);
        writer.template write<uint8_t>(eq->color);
        writer.template write<std::string>(eq->name);
        writer.template write<std::string>("");
        writer.template write<uint32_t>(0);
    }
}

template <CLIENT_VERSION V>
void internal_info<V>::serialize_marks(fb::stream_writer<big_endian>& writer) const
{
    auto& marks = this->profile.shown.marks;
    writer.template write<uint8_t>(static_cast<uint8_t>(marks.size()));
    for (auto& mark : marks)
    {
        writer.template write<uint8_t>(mark.icon);
        writer.template write<uint8_t>(mark.color);
        writer.template write<std::string>(mark.text);
    }
}

template <CLIENT_VERSION V>
void internal_info<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.template write<uint8_t>(opcode);
    this->serialize_header(writer);

    auto& shown = this->profile.shown;
    for (auto eq : {&shown.helmet, &shown.left_ring, &shown.right_ring, &shown.left_auxiliary, &shown.right_auxiliary})
    {
        if (eq->has_value() == false)
        {
            writer.template write<uint16_t>(0xFFFF);
            writer.template write<uint8_t>(0x00);
        }
        else
        {
            writer.template write<uint16_t>(eq->value().look);
            writer.template write<uint8_t>(eq->value().color);
        }
    }

    writer.template write<uint8_t>(0x00);
    writer.template write<uint8_t>(shown.tradable);
    writer.template write<uint8_t>(shown.pk_protected);
    this->serialize_marks(writer);
    writer.template write<uint8_t>(0x00);
}

template <>
void internal_info<CLIENT_VERSION::v651>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.template write<uint8_t>(opcode);
    this->serialize_header(writer);

    // parts 1,2,3,4,7,8,20,21,22
    auto& shown = this->profile.shown;
    serialize_equipment_v651(writer, shown.weapon);
    serialize_equipment_v651(writer, shown.armor);
    serialize_equipment_v651(writer, shown.shield);
    serialize_equipment_v651(writer, shown.helmet);
    serialize_equipment_v651(writer, shown.left_ring);
    serialize_equipment_v651(writer, shown.right_ring);
    serialize_equipment_v651(writer, shown.left_auxiliary);
    serialize_equipment_v651(writer, shown.right_auxiliary);
    serialize_equipment_v651(writer, std::nullopt); // parts 22 unknown

    // no fixed 0x00
    writer.template write<uint8_t>(shown.tradable);
    writer.template write<uint8_t>(shown.pk_protected);
    this->serialize_marks(writer);
}

template internal_info<CLIENT_VERSION::v550>::internal_info(const fb::game::character&);
template internal_info<CLIENT_VERSION::v550>::internal_info(fb::game::character_profile);
template internal_info<CLIENT_VERSION::v565>::internal_info(const fb::game::character&);
template internal_info<CLIENT_VERSION::v565>::internal_info(fb::game::character_profile);
template internal_info<CLIENT_VERSION::v651>::internal_info(const fb::game::character&);
template internal_info<CLIENT_VERSION::v651>::internal_info(fb::game::character_profile);
template void internal_info<CLIENT_VERSION::v550>::serialize(fb::stream_writer<big_endian>&) const;
template void internal_info<CLIENT_VERSION::v565>::serialize(fb::stream_writer<big_endian>&) const;
#else
template <CLIENT_VERSION V>
void internal_info<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->defense      = reader.read<int8_t>();
    this->dam          = reader.read<int8_t>();
    this->hit          = reader.read<int8_t>();
    this->clan_name    = reader.read<std::string, uint8_t>();
    this->clan_title   = reader.read<std::string, uint8_t>();
    this->title        = reader.read<std::string, uint8_t>();
    this->group_info   = reader.read<std::string, uint8_t>();
    this->group_option = reader.read<uint8_t>();
    this->remained_exp = reader.read<uint32_t>();
    this->class_name   = reader.read<std::string, uint8_t>();

    this->equipments.clear();
    for (int i = 0; i < 5; i++)
    {
        auto equip  = equipment_data{};
        equip.look  = reader.read<uint16_t>();
        equip.color = reader.read<uint8_t>();
        this->equipments.push_back(equip);
    }

    reader.read<uint8_t>();
    this->trade_option      = reader.read<uint8_t>();
    this->pk_protect_option = reader.read<uint8_t>();

    auto achievement_count = reader.read<uint8_t>();
    this->achievements.clear();
    for (int i = 0; i < achievement_count; i++)
    {
        auto achievement  = achievement_data{};
        achievement.look  = reader.read<uint8_t>();
        achievement.color = reader.read<uint8_t>();
        achievement.text  = reader.read<std::string, uint8_t>();
        this->achievements.push_back(achievement);
    }

    reader.read<uint8_t>();
}

template <>
void internal_info<CLIENT_VERSION::v651>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->defense      = reader.read<int8_t>();
    this->dam          = reader.read<int8_t>();
    this->hit          = reader.read<int8_t>();
    this->clan_name    = reader.read<std::string, uint8_t>();
    this->clan_title   = reader.read<std::string, uint8_t>();
    this->title        = reader.read<std::string, uint8_t>();
    this->group_info   = reader.read<std::string, uint8_t>();
    this->group_option = reader.read<uint8_t>();
    this->remained_exp = reader.read<uint32_t>();
    this->class_name   = reader.read<std::string, uint8_t>();

    this->equipments.clear();
    for (int i = 0; i < 9; i++)
    {
        auto equip           = equipment_data{};
        equip.look           = reader.read<uint16_t>();
        equip.color          = reader.read<uint8_t>();
        equip.name_a         = reader.read<std::string, uint8_t>();
        equip.unknown_name_b = reader.read<std::string, uint8_t>();
        equip.unknown_u32    = reader.read<uint32_t>();
        this->equipments.push_back(equip);
    }

    this->trade_option      = reader.read<uint8_t>();
    this->pk_protect_option = reader.read<uint8_t>();

    auto achievement_count = reader.read<uint8_t>();
    this->achievements.clear();
    for (int i = 0; i < achievement_count; i++)
    {
        auto achievement  = achievement_data{};
        achievement.look  = reader.read<uint8_t>();
        achievement.color = reader.read<uint8_t>();
        achievement.text  = reader.read<std::string, uint8_t>();
        this->achievements.push_back(achievement);
    }
}

template void internal_info<CLIENT_VERSION::v550>::deserialize(fb::stream_reader<big_endian>&);
template void internal_info<CLIENT_VERSION::v565>::deserialize(fb::stream_reader<big_endian>&);
#endif

} // namespace fb::protocol::game::response
