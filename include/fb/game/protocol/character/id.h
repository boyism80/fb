#ifndef __PROTOCOL_GAME_ID_H__
#define __PROTOCOL_GAME_ID_H__

#include <fb/model/model.h>
#include <fb/protocol/header.h>

#include <cstdint>

#ifndef BOT
#include <fb/game/character.h>
#endif

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

class id : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode     = 0x05;
    static constexpr uint8_t KEEP_CLASS = 0xFF;

#ifndef BOT
    const fb::game::character& ch;
    const uint8_t              cls;
#else
    uint32_t oid       = 0;
    uint32_t direction = 0;
    uint8_t  cls       = 0;
#endif

#ifndef BOT
    id(const fb::game::character& ch, uint8_t cls);
#else
    id() = default;
#endif

#ifndef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::response

#endif
