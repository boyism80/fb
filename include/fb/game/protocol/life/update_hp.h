#ifndef __PROTOCOL_GAME_SHOW_HP_H__
#define __PROTOCOL_GAME_SHOW_HP_H__

#include <fb/model/model.h>
#include <fb/protocol/header.h>

#include <cstdint>

#ifndef BOT
#include <fb/game/life.h>
#endif

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

class update_hp : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x13;

    enum class HIT : uint8_t
    {
        NORMAL          = 0x00,
        CRITICAL        = 0x01,
        CRITICAL_EFFECT = 0x21,
    };

#ifndef BOT
    const fb::game::life& me;
    const uint32_t        damage;
    const HIT             hit;
#else
    uint32_t oid;
    uint32_t damage;
    uint8_t  critical;
    uint8_t  percent;
#endif

#ifndef BOT
    update_hp(const fb::game::life& me, uint64_t damage, HIT hit);
#else
    update_hp() = default;
#endif

#ifndef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::response

#endif
