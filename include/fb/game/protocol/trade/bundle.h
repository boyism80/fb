#ifndef __PROTOCOL_GAME_BUNDLE_H__
#define __PROTOCOL_GAME_BUNDLE_H__

#include <fb/model/model.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

class trade_bundle : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x42;

#ifndef BOT
    const uint8_t index;
#else
    uint8_t index = 0;
#endif

#ifndef BOT
    explicit trade_bundle(uint8_t index);
#else
    trade_bundle() = default;
#endif

#ifndef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::response

#endif
