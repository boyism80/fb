#ifndef __PROTOCOL_GAME_WHISPER_BLOCK_H__
#define __PROTOCOL_GAME_WHISPER_BLOCK_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>
#include <string>
#include <string_view>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class whisper_block : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x0D;
    FB_PROTOCOL_VERSION_TAGS(V);

    enum class ACTION : uint8_t
    {
        LIST   = 0x01,
        ADD    = 0x02,
        REMOVE = 0x03,
    };

    ACTION      action;
    std::string name;

#ifndef BOT
    whisper_block() = default;
#else
    whisper_block(uint8_t action, std::string_view name);
#endif

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
