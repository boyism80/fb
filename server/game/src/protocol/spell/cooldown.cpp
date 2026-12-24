#include <fb/game/protocol/spell/cooldown.h>

#include <cstdint>

namespace fb::protocol::game::response {

#ifndef BOT
template <CLIENT_VERSION V>
spell_cooldown<V>::spell_cooldown(uint8_t index, uint32_t seconds) :
    index(index),
    seconds(seconds)
{ }

template <CLIENT_VERSION V>
void spell_cooldown<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(0x01);
    writer.write<uint8_t>(this->index + 1);
    writer.write<uint32_t>(this->seconds);
}
#else
template <CLIENT_VERSION V>
void spell_cooldown<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>(); // 0x01
    this->index   = reader.read<uint8_t>() - 1;
    this->seconds = reader.read<uint32_t>();
}
#endif

template class spell_cooldown<CLIENT_VERSION::v550>;
template class spell_cooldown<CLIENT_VERSION::v565>;
template class spell_cooldown<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::response
