#ifndef __PROTOCOL_GAME_PARCEL_H__
#define __PROTOCOL_GAME_PARCEL_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class parcel : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x41;
    FB_PROTOCOL_VERSION_TAGS(V);

    parcel() = default;

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
