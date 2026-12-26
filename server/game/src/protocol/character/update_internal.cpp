#include <fb/game/protocol/character/update_internal.h>

#include <fb/game/client_amount.h>

#include <algorithm>
#include <cstdint>

namespace fb::protocol::game::response {

#ifndef BOT
template <CLIENT_VERSION V>
update_internal<V>::update_internal(const fb::game::character& ch, UPDATE_STATE_LEVEL level) :
    update_internal(ch, fb::game::character_status::from(ch), level)
{ }

template <CLIENT_VERSION V>
update_internal<V>::update_internal(const fb::game::character& ch, const fb::game::character_status& status, UPDATE_STATE_LEVEL level) :
    ch(ch),
    status(status),
    level(level)
{ }

template <CLIENT_VERSION V>
void update_internal<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);

    auto flags = this->level;
    if (this->ch.options.enabled(OPTION::FIXED_MOVE) == false)
        flags |= UPDATE_STATE_LEVEL::FOLLOW_CAMERA;

    writer.write<uint8_t>(static_cast<uint8_t>(flags));

    auto [encoded_hp, encoded_maxhp] = fb::game::encode_client_pool(this->status.hp, this->status.maxhp);
    auto [encoded_mp, encoded_maxmp] = fb::game::encode_client_pool(this->status.mp, this->status.maxmp);

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::BASED))
    {
        writer.write<uint8_t>(static_cast<uint8_t>(this->status.nation));
        writer.write<uint8_t>(static_cast<uint8_t>(this->status.divine_beast));
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(this->status.level);
        writer.write<uint32_t>(encoded_maxhp);
        writer.write<uint32_t>(encoded_maxmp);
        writer.write<uint8_t>(this->status.str);
        writer.write<uint8_t>(this->status.intelligence);
        writer.write<uint8_t>(0x03);
        writer.write<uint8_t>(0x03);
        writer.write<uint8_t>(this->status.dex);
        writer.write<uint8_t>(0x03);
        writer.write<uint32_t>(0x00);
        writer.write<uint8_t>(0x00);
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::HP_MP))
    {
        writer.write<uint32_t>(encoded_hp);
        writer.write<uint32_t>(encoded_mp);
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::EXP_MONEY))
    {
        writer.write<uint32_t>(fb::game::encode_client_amount(this->status.exp));
        writer.write<uint32_t>(fb::game::encode_client_amount(this->status.money));
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::CROWD_CONTROL))
    {
        writer.write<uint8_t>(this->ch.cc.contains(CROWD_CONTROL::DIRECTION_RANDOM) ? 2 : this->ch.cc.contains(CROWD_CONTROL::DIRECTION) ? 1
                                                                                                                                         : 0);
        writer.write<bool>(this->ch.cc.contains(CROWD_CONTROL::SIGHT));
        writer.write<uint8_t>(this->ch.cc.contains(CROWD_CONTROL::HEAR_SHOUT) ? 2 : this->ch.cc.contains(CROWD_CONTROL::HEAR) ? 1
                                                                                                                              : 0);
        writer.write<uint8_t>(this->ch.cc.contains(CROWD_CONTROL::CHAT_SHOUT) ? 2 : this->ch.cc.contains(CROWD_CONTROL::CHAT) ? 1
                                                                                                                              : 0);
        writer.write<bool>(this->ch.cc.contains(CROWD_CONTROL::MAP));
    }

    auto parcels = std::min<size_t>(this->ch.storage_box.unreceived_count(), 0x0F);
    auto letters = std::min<size_t>(this->ch.mail_box.unread_count(), 0x0F);
    writer.write<uint8_t>(static_cast<uint8_t>(letters << 4 | parcels));
    writer.write<bool>(this->ch.options.enabled(OPTION::FAST_MOVE));
    auto speed = this->ch.stat.speed();
    if (speed > 5)
        speed = 5;

    writer.write<uint8_t>(speed);
}

template <>
void update_internal<CLIENT_VERSION::v651>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);

    auto flags = this->level;
    if (this->ch.options.enabled(OPTION::FIXED_MOVE) == false)
        flags |= UPDATE_STATE_LEVEL::FOLLOW_CAMERA;

    writer.write<uint8_t>(static_cast<uint8_t>(flags));

    auto [encoded_hp, encoded_maxhp] = fb::game::encode_client_pool(this->status.hp, this->status.maxhp);
    auto [encoded_mp, encoded_maxmp] = fb::game::encode_client_pool(this->status.mp, this->status.maxmp);

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::BASED))
    {
        writer.write<uint16_t>(static_cast<uint16_t>(this->status.nation));
        writer.write<uint8_t>(static_cast<uint8_t>(this->status.divine_beast));
        writer.write<uint8_t>(this->unknown_based_5);
        writer.write<uint8_t>(this->status.level);
        writer.write<uint32_t>(encoded_maxhp);
        writer.write<uint32_t>(encoded_maxmp);
        writer.write<uint8_t>(this->status.str);
        writer.write<uint8_t>(this->status.intelligence);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(this->status.dex);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(0x00);
        writer.write<int16_t>(this->status.reputation);
        writer.write<uint16_t>(this->status.evaluation);
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::HP_MP))
    {
        writer.write<uint32_t>(encoded_hp);
        writer.write<uint32_t>(encoded_mp);
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::EXP_MONEY))
    {
        writer.write<uint32_t>(fb::game::encode_client_amount(this->status.exp));
        writer.write<uint32_t>(fb::game::encode_client_amount(this->status.money));
        writer.write<uint8_t>(this->unknown_exp_pad);
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::CROWD_CONTROL))
    {
        writer.write<uint8_t>(this->ch.cc.contains(CROWD_CONTROL::DIRECTION_RANDOM) ? 2 : this->ch.cc.contains(CROWD_CONTROL::DIRECTION) ? 1
                                                                                                                                         : 0);
        writer.write<bool>(this->ch.cc.contains(CROWD_CONTROL::SIGHT));
        writer.write<uint8_t>(this->ch.cc.contains(CROWD_CONTROL::HEAR_SHOUT) ? 2 : this->ch.cc.contains(CROWD_CONTROL::HEAR) ? 1
                                                                                                                              : 0);
        writer.write<uint8_t>(this->ch.cc.contains(CROWD_CONTROL::CHAT_SHOUT) ? 2 : this->ch.cc.contains(CROWD_CONTROL::CHAT) ? 1
                                                                                                                              : 0);
        writer.write<uint8_t>(0x00);
    }

    auto parcels = std::min<size_t>(this->ch.storage_box.unreceived_count(), 0x0F);
    auto letters = std::min<size_t>(this->ch.mail_box.unread_count(), 0x0F);
    writer.write<uint8_t>(static_cast<uint8_t>(letters << 4 | parcels));
    writer.write<bool>(this->ch.options.enabled(OPTION::FAST_MOVE));

    auto bits = 0u;
    if (this->ch.options.enabled(OPTION::WHISPER))
        bits |= 1u << 0;

    if (this->ch.options.enabled(OPTION::ROAR))
        bits |= 1u << 2;

    if (this->ch.options.enabled(OPTION::NEWS))
        bits |= 1u << 3;

    if (this->ch.options.enabled(OPTION::MAGIC_EFFECT))
        bits |= 1u << 4;

    if (this->ch.options.enabled(OPTION::WEATHER_EFFECT))
        bits |= 1u << 5;

    if (this->ch.options.enabled(OPTION::FIXED_MOVE))
        bits |= 1u << 6;

    if (this->ch.options.enabled(OPTION::FAST_MOVE))
        bits |= 1u << 8;

    if (this->ch.options.enabled(OPTION::EFFECT_SOUND))
        bits |= 1u << 12;

    if (this->ch.options.enabled(OPTION::VISIBLE_HELMET))
        bits |= 1u << 13;

    writer.write<uint32_t>(bits);
}

template void update_internal<CLIENT_VERSION::v550>::serialize(fb::stream_writer<big_endian>&) const;
template void update_internal<CLIENT_VERSION::v565>::serialize(fb::stream_writer<big_endian>&) const;
template update_internal<CLIENT_VERSION::v550>::update_internal(const fb::game::character&, UPDATE_STATE_LEVEL);
template update_internal<CLIENT_VERSION::v550>::update_internal(const fb::game::character&, const fb::game::character_status&, UPDATE_STATE_LEVEL);
template update_internal<CLIENT_VERSION::v565>::update_internal(const fb::game::character&, UPDATE_STATE_LEVEL);
template update_internal<CLIENT_VERSION::v565>::update_internal(const fb::game::character&, const fb::game::character_status&, UPDATE_STATE_LEVEL);
template update_internal<CLIENT_VERSION::v651>::update_internal(const fb::game::character&, UPDATE_STATE_LEVEL);
template update_internal<CLIENT_VERSION::v651>::update_internal(const fb::game::character&, const fb::game::character_status&, UPDATE_STATE_LEVEL);
#else
template <CLIENT_VERSION V>
void update_internal<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->level              = static_cast<fb::model::enum_value::UPDATE_STATE_LEVEL>(reader.read<uint8_t>());
    this->ch_follow_camera   = ENUM_IN(this->level, UPDATE_STATE_LEVEL::FOLLOW_CAMERA);
    this->ch_lock_walk_speed = ENUM_IN(this->level, UPDATE_STATE_LEVEL::LOCK_WALK_SPEED);
    this->ch_gm              = ENUM_IN(this->level, UPDATE_STATE_LEVEL::GM);
    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::BASED))
    {
        this->ch_nation       = reader.read<uint8_t>();
        this->ch_divine_beast = reader.read<uint8_t>();
        reader.read<uint8_t>();
        this->ch_level        = reader.read<uint8_t>();
        this->ch_base_hp      = reader.read<uint32_t>();
        this->ch_base_mp      = reader.read<uint32_t>();
        this->ch_strength     = reader.read<uint8_t>();
        this->ch_intelligence = reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint8_t>();
        this->ch_dexterity = reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint32_t>();
        reader.read<uint8_t>();
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::HP_MP))
    {
        this->ch_hp = reader.read<uint32_t>();
        this->ch_mp = reader.read<uint32_t>();
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::EXP_MONEY))
    {
        this->ch_exp   = reader.read<uint32_t>();
        this->ch_money = reader.read<uint32_t>();
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::CROWD_CONTROL))
    {
        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::DIRECTION;

        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::SIGHT;

        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::HEAR;

        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::CHAT;

        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::MAP;
    }

    auto mail          = reader.read<uint8_t>();
    this->ch_parcel    = mail & 0x0F;
    this->ch_mail      = mail >> 4;
    this->ch_fast_move = reader.read<bool>();
    this->ch_speed     = reader.read<uint8_t>();
}

template <>
void update_internal<CLIENT_VERSION::v651>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->level              = static_cast<fb::model::enum_value::UPDATE_STATE_LEVEL>(reader.read<uint8_t>());
    this->ch_follow_camera   = ENUM_IN(this->level, UPDATE_STATE_LEVEL::FOLLOW_CAMERA);
    this->ch_lock_walk_speed = ENUM_IN(this->level, UPDATE_STATE_LEVEL::LOCK_WALK_SPEED);
    this->ch_gm              = ENUM_IN(this->level, UPDATE_STATE_LEVEL::GM);
    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::BASED))
    {
        this->ch_nation       = reader.read<uint16_t>();
        this->ch_divine_beast = reader.read<uint8_t>();
        this->unknown_based_5 = reader.read<uint8_t>();
        this->ch_level        = reader.read<uint8_t>();
        this->ch_base_hp      = reader.read<uint32_t>();
        this->ch_base_mp      = reader.read<uint32_t>();
        this->ch_strength     = reader.read<uint8_t>();
        this->ch_intelligence = reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint8_t>();
        this->ch_dexterity = reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint8_t>();
        reader.read<uint8_t>();
        this->reputation = reader.read<int16_t>();
        this->evaluation = reader.read<uint16_t>();
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::HP_MP))
    {
        this->ch_hp = reader.read<uint32_t>();
        this->ch_mp = reader.read<uint32_t>();
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::EXP_MONEY))
    {
        this->ch_exp          = reader.read<uint32_t>();
        this->ch_money        = reader.read<uint32_t>();
        this->unknown_exp_pad = reader.read<uint8_t>();
    }

    if (ENUM_IN(this->level, UPDATE_STATE_LEVEL::CROWD_CONTROL))
    {
        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::DIRECTION;

        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::SIGHT;

        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::HEAR;

        if (reader.read<bool>())
            this->ch_crowd_control |= (uint32_t)CROWD_CONTROL::CHAT;

        reader.read<uint8_t>();
    }

    auto mail          = reader.read<uint8_t>();
    this->ch_parcel    = mail & 0x0F;
    this->ch_mail      = mail >> 4;
    this->ch_fast_move = reader.read<bool>();
    this->option_bits  = reader.read<uint32_t>();
}

template void update_internal<CLIENT_VERSION::v550>::deserialize(fb::stream_reader<big_endian>&);
template void update_internal<CLIENT_VERSION::v565>::deserialize(fb::stream_reader<big_endian>&);
#endif

} // namespace fb::protocol::game::response
