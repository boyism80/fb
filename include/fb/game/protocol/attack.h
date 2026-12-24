#ifndef __PROTOCOL_GAME_ATTACK_H__
#define __PROTOCOL_GAME_ATTACK_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>
#include <vector>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class attack : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x13;
    FB_PROTOCOL_VERSION_TAGS(V);

    attack() = default;

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

template <>
class attack<CLIENT_VERSION::v651> : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x13;
    FB_PROTOCOL_VERSION_TAGS(CLIENT_VERSION::v651);

    enum class KIND : uint8_t
    {
        STRIKE     = 0,
        DRAW       = 1,
        SHOOT      = 2,
        SHOOT_LINE = 3,
        CANCEL     = 4
    };

#ifndef BOT
    KIND                  kind  = KIND::STRIKE;
    uint8_t               power = 0;
    std::vector<uint32_t> oids;
#endif

    attack() = default;

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
