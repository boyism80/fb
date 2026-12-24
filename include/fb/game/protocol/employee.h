#ifndef __PROTOCOL_GAME_EMPLOYEE_H__
#define __PROTOCOL_GAME_EMPLOYEE_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

enum class EMPLOYEE_UPDATE : uint8_t
{
    LIST  = 0,
    TITLE = 4
};

struct employee_item
{
    uint32_t    number = 0;
    uint16_t    look   = 0;
    uint8_t     color  = 0;
    std::string name;
    uint8_t     percent = 0xFF;
    uint32_t    count   = 0;
    uint32_t    price   = 0;
};

template <CLIENT_VERSION V>
class employee : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x4F;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v565);

    employee() = default;

#ifdef BOT
    void deserialize(fb::stream_reader<big_endian>& reader);
#else
    void serialize(fb::stream_writer<big_endian>& writer) const;
#endif
};

template <>
class employee<CLIENT_VERSION::v651> : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x4F;
    FB_PROTOCOL_VERSION_TAGS(CLIENT_VERSION::v651);

    uint32_t                   id     = 0;
    EMPLOYEE_UPDATE            update = EMPLOYEE_UPDATE::LIST;
    uint32_t                   money  = 0;
    uint8_t                    slots  = 0;
    uint32_t                   remain = 0;
    std::vector<employee_item> items;
    std::string                title;

    employee() = default;
#ifndef BOT
    employee(uint32_t id, uint32_t money, uint8_t slots, uint32_t remain, std::vector<employee_item> items);
    employee(uint32_t id, std::string_view title);
#endif

#ifdef BOT
    void deserialize(fb::stream_reader<big_endian>& reader);
#else
    void serialize(fb::stream_writer<big_endian>& writer) const;
#endif
};

} // namespace fb::protocol::game::response

#endif
