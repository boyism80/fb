#include <fb/game/protocol/object/sound.h>

#include <cstdint>

namespace fb::protocol::game::response {

#ifndef BOT
sound::sound(const fb::game::object& me, SOUND value, const fb::game::sound_options& options) :
    me(me),
    value(value),
    options(options)
{ }
#endif

#ifndef BOT
void sound::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(static_cast<uint8_t>(AUDIO::SOUND));
    writer.write<uint8_t>(TLV_SIZE_SOUND);
    writer.write<uint16_t>(static_cast<uint16_t>(this->value));
    writer.write<uint8_t>(this->options.volume);

    if (this->options.position.has_value())
    {
        writer.write<uint8_t>(static_cast<uint8_t>(SOURCE::TILE));
        writer.write<uint8_t>(0x04);
        writer.write<uint16_t>(this->options.position->x);
        writer.write<uint16_t>(this->options.position->y);
    }
    else
    {
        writer.write<uint8_t>(static_cast<uint8_t>(SOURCE::OBJECT));
        writer.write<uint8_t>(0x04);
        writer.write<uint32_t>(this->me.oid());
    }

    if (this->options.interval == 0)
    {
        writer.write<uint8_t>(static_cast<uint8_t>(PLAY::ONCE));
        writer.write<uint8_t>(0x00);
    }
    else if (this->options.percent.has_value())
    {
        writer.write<uint8_t>(static_cast<uint8_t>(PLAY::CHANCE));
        writer.write<uint8_t>(0x04);
        writer.write<uint16_t>(this->options.interval);
        writer.write<uint16_t>(*this->options.percent);
    }
    else
    {
        writer.write<uint8_t>(static_cast<uint8_t>(PLAY::REPEAT));
        writer.write<uint8_t>(0x02);
        writer.write<uint16_t>(this->options.interval);
    }

    if (this->options.count.has_value())
        writer.write<uint8_t>(static_cast<uint8_t>(END::COUNT));
    else if (this->options.duration.has_value())
        writer.write<uint8_t>(static_cast<uint8_t>(END::DURATION));
    else
        writer.write<uint8_t>(static_cast<uint8_t>(END::NONE));

    writer.write<uint8_t>(0x02);
    writer.write<uint16_t>(this->options.count.value_or(this->options.duration.value_or(0)));
    writer.write<uint16_t>(0xCCCC);
}
#else
void sound::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>(); // AUDIO::SOUND
    reader.read<uint8_t>(); // TLV_SIZE_SOUND
    this->value  = static_cast<SOUND>(reader.read<uint16_t>());
    this->volume = reader.read<uint8_t>();

    auto source = static_cast<SOURCE>(reader.read<uint8_t>());
    reader.read<uint8_t>();
    if (source == SOURCE::TILE)
    {
        this->position.x = reader.read<uint16_t>();
        this->position.y = reader.read<uint16_t>();
    }
    else
    {
        this->oid = reader.read<uint32_t>();
    }

    for (auto i = 0; i < 2; i++)
    {
        reader.read<uint8_t>();
        for (auto size = reader.read<uint8_t>(); size > 0; size--)
        {
            reader.read<uint8_t>();
        }
    }

    reader.read<uint16_t>();
}
#endif

} // namespace fb::protocol::game::response
