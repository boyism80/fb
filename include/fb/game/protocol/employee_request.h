#ifndef __PROTOCOL_GAME_EMPLOYEE_REQUEST_H__
#define __PROTOCOL_GAME_EMPLOYEE_REQUEST_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

enum class EMPLOYEE_ACTION : uint8_t
{
    ADD      = 0,
    WITHDRAW = 1,
    PRICE    = 2,
    TAKE     = 3,
    DISMISS  = 4,
    TITLE    = 5,
    CLOSE    = 8
};

template <CLIENT_VERSION V>
class employee_request : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x54;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v565);

#ifdef BOT
    const uint32_t id;
    const uint8_t  action;
    const uint32_t target;
    const uint32_t amount;
#else
    uint32_t id     = 0;
    uint8_t  action = 0;
    uint32_t target = 0;
    uint32_t amount = 0;
#endif

#ifdef BOT
    employee_request(uint32_t id, uint8_t action, uint32_t target, uint32_t amount);
#else
    employee_request() = default;
#endif

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

#endif
