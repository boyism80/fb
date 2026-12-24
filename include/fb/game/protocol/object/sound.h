#ifndef __PROTOCOL_GAME_SOUND_H__
#define __PROTOCOL_GAME_SOUND_H__

#include <fb/game/protocol/audio.h>
#include <fb/model/model.h>
#include <fb/protocol/header.h>

#include <cstdint>

#ifndef BOT
#include <fb/game/object.h>
#endif

namespace fb::protocol::game::response {

using namespace fb::model::enum_value;

class sound : public fb::protocol::header
{
public:
    static constexpr uint8_t opcode         = 0x19;
    static constexpr uint8_t DEFAULT_VOLUME = 100;
    // Bytes after subtype for sound_u16 + volume_u8 (client size field).
    static constexpr uint8_t TLV_SIZE_SOUND = 0x03;

    enum class SOURCE : uint8_t
    {
        OBJECT = 0x00,
        TILE   = 0x01,
    };

    enum class PLAY : uint8_t
    {
        ONCE   = 0x01,
        REPEAT = 0x03,
        CHANCE = 0x04,
    };

    enum class END : uint8_t
    {
        NONE     = 0x00,
        COUNT    = 0x01,
        DURATION = 0x02,
    };

#ifndef BOT
    const fb::game::object&       me;
    const SOUND                   value;
    const fb::game::sound_options options;
#else
    uint32_t                   oid = 0;
    SOUND                      value;
    uint8_t                    volume = DEFAULT_VOLUME;
    fb::model::point<uint16_t> position;
#endif

#ifndef BOT
    sound(const fb::game::object& me, SOUND value, const fb::game::sound_options& options);
#else
    sound() = default;
#endif

#ifndef BOT
    void serialize(fb::stream_writer<big_endian>& writer) const;
#else
    void deserialize(fb::stream_reader<big_endian>& reader);
#endif
};

} // namespace fb::protocol::game::response

#endif
