#ifndef __PROTOCOL_GAME_FREEZE_H__
#define __PROTOCOL_GAME_FREEZE_H__

#include <fb/model/model.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

class freeze : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x51;

#ifndef BOT
    const bool enable;
#else
    bool enable;
#endif

#ifndef BOT
    explicit freeze(bool enable);
#else
    freeze() = default;
#endif

#ifndef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::response

#endif
