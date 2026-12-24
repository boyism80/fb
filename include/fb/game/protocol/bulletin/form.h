#ifndef __PROTOCOL_GAME_BULLETIN_FORM_H__
#define __PROTOCOL_GAME_BULLETIN_FORM_H__

#include <fb/game/bulletin.h>
#include <fb/protocol/header.h>

#include <cstdint>
#include <vector>

namespace fb::protocol::game::response {

class bulletin_form : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode       = 0x31;
    static constexpr uint8_t SUBTYPE_FORM = 0x09;

#ifndef BOT
    const std::vector<fb::game::bulletin::field> fields;
#else
    std::vector<fb::game::bulletin::field> fields;
#endif

#ifndef BOT
    bulletin_form(const std::vector<fb::game::bulletin::field>& fields);
#else
    bulletin_form() = default;
#endif

#ifndef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::response

#endif
