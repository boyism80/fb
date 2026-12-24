#ifndef __PROTOCOL_GAME_SAVE_REQUEST_H__
#define __PROTOCOL_GAME_SAVE_REQUEST_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class save_request : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x25;
    FB_PROTOCOL_VERSION_TAGS(V);

    save_request() = default;

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
