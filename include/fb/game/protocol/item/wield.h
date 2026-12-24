#ifndef __PROTOCOL_GAME_ITEM_WIELD_H__
#define __PROTOCOL_GAME_ITEM_WIELD_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class item_wield : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x12;
    FB_PROTOCOL_VERSION_TAGS(V);

    uint8_t index;

#ifndef BOT
    item_wield() = default;
#else
    item_wield(uint8_t index);
#endif

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
