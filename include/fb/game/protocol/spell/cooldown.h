#ifndef __PROTOCOL_GAME_SPELL_COOLDOWN_H__
#define __PROTOCOL_GAME_SPELL_COOLDOWN_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class spell_cooldown : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x3F;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v651);

#ifndef BOT
    const uint8_t  index;
    const uint32_t seconds;
#else
    uint8_t  index   = 0;
    uint32_t seconds = 0;
#endif

#ifndef BOT
    spell_cooldown(uint8_t index, uint32_t seconds);
#else
    spell_cooldown() = default;
#endif

#ifndef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::response

#endif
