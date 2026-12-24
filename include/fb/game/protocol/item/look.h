#ifndef __PROTOCOL_GAME_ITEM_LOOK_H__
#define __PROTOCOL_GAME_ITEM_LOOK_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class item_look : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x0A;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v651);

    uint16_t x;
    uint16_t y;

#ifndef BOT
    item_look() = default;
#else
    item_look(uint16_t x, uint16_t y);
#endif

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
