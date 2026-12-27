#ifndef __PROTOCOL_GAME_HIRED_MERCHANT_ACTION_H__
#define __PROTOCOL_GAME_HIRED_MERCHANT_ACTION_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

/**
 * What the owner does in the hired merchant window (0x4F).
 * ADD: target is the bag slot from 1, value the count. WITHDRAW: value is the money.
 * PRICE: target is the row id, value the price. TAKE: target is the row id.
 */
template <CLIENT_VERSION V>
class hired_merchant_action : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode   = 0x54;
    static constexpr uint8_t ADD      = 0;
    static constexpr uint8_t WITHDRAW = 1;
    static constexpr uint8_t PRICE    = 2;
    static constexpr uint8_t TAKE     = 3;
    static constexpr uint8_t DISMISS  = 4;
    static constexpr uint8_t OPENED   = 5;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v565);

#ifdef BOT
    const uint32_t token;
    const uint8_t  action;
    const uint32_t target;
    const uint32_t value;
#else
    uint32_t token  = 0;
    uint8_t  action = 0;
    uint32_t target = 0;
    uint32_t value  = 0;
#endif

#ifdef BOT
    hired_merchant_action(uint32_t token, uint8_t action, uint32_t target, uint32_t value);
#else
    hired_merchant_action() = default;
#endif

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
