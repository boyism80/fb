#ifndef __PROTOCOL_GAME_BROWSER_H__
#define __PROTOCOL_GAME_BROWSER_H__

#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/header.h>

#include <cstdint>
#include <string>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

enum class BROWSER_TYPE : uint8_t
{
    BULLETIN = 0,
    PROFILE  = 4
};

template <CLIENT_VERSION V>
class browser : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x73;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v651);

#ifdef BOT
    const uint8_t type;
#else
    uint8_t type = 0;
#endif

#ifdef BOT
    explicit browser(uint8_t type = 0);
#else
    browser() = default;
#endif

#ifdef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::request

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

template <CLIENT_VERSION V>
class browser : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x62;
    FB_PROTOCOL_VERSION_TAGS_SINCE(V, CLIENT_VERSION::v651);

    browser() = default;

#ifdef BOT
    void deserialize(fb::stream_reader<big_endian>& reader);
#else
    void serialize(fb::stream_writer<big_endian>& writer) const;
#endif
};

template <>
class browser<CLIENT_VERSION::v651> : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode = 0x62;
    FB_PROTOCOL_VERSION_TAGS(CLIENT_VERSION::v651);

#ifndef BOT
    const uint8_t     type;
    const std::string url;
    const std::string key;
    const std::string cookie;
#else
    uint8_t     type = 0;
    std::string url;
    std::string key;
    std::string cookie;
#endif

#ifdef BOT
    browser() = default;
#else
    browser(uint8_t type = 0, std::string url = {}, std::string key = {}, std::string cookie = {});
#endif

#ifdef BOT
    void deserialize(fb::stream_reader<big_endian>& reader);
#else
    void serialize(fb::stream_writer<big_endian>& writer) const;
#endif
};

} // namespace fb::protocol::game::response

#endif
