#ifndef __PROTOCOL_GAME_HIRED_MERCHANT_H__
#define __PROTOCOL_GAME_HIRED_MERCHANT_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>
#include <string>
#include <vector>

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

struct hired_merchant_entry
{
    uint32_t    id    = 0; // row number that 0x54 sends back; 0 carries only money
    uint32_t    money = 0;
    uint16_t    look  = 0;
    uint8_t     color = 0;
    std::string name;
    uint8_t     percent = 255; // 255 shows none
    uint32_t    count   = 0;
    uint32_t    price   = 0;
};

template <CLIENT_VERSION V>
class hired_merchant : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x4F;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v565);

    hired_merchant() = default;

#ifdef BOT
    void deserialize(fb::stream_reader<big_endian>& reader);
#else
    void serialize(fb::stream_writer<big_endian>& writer) const;
#endif
};

/**
 * Hired merchant window. FILL opens the window or fills an open one again, NAME sets the owner shown on it.
 * The client writes entries past `cells` over other memory, so there must never be more entries than cells.
 */
template <>
class hired_merchant<CLIENT_VERSION::v651> : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x4F;
    static constexpr uint8_t FILL   = 0;
    static constexpr uint8_t NAME   = 4;
    FB_PROTOCOL_VERSION_TAGS(CLIENT_VERSION::v651);

#ifndef BOT
    const uint32_t                          token;
    const uint8_t                           kind;
    const std::string                       name;
    const uint32_t                          money   = 0;
    const uint8_t                           cells   = 0;
    const bool                              expires = false;
    const uint32_t                          seconds = 0;
    const std::vector<hired_merchant_entry> entries;
#else
    uint32_t                          token = 0;
    uint8_t                           kind  = 0;
    std::string                       name;
    uint32_t                          money   = 0;
    uint8_t                           cells   = 0;
    bool                              expires = false;
    uint32_t                          seconds = 0;
    std::vector<hired_merchant_entry> entries;
#endif

#ifdef BOT
    hired_merchant() = default;
#else
    hired_merchant(uint32_t token = 0, uint32_t money = 0, uint8_t cells = 0, bool expires = false, uint32_t seconds = 0, std::vector<hired_merchant_entry> entries = {});
    hired_merchant(uint32_t token, std::string name);
#endif

#ifdef BOT
    void deserialize(fb::stream_reader<big_endian>& reader);
#else
    void serialize(fb::stream_writer<big_endian>& writer) const;
#endif
};

} // namespace fb::protocol::game::response

#endif
