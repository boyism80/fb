#include <fb/game/protocol/object/effect.h>

#include <cstdint>

namespace fb::protocol::game::response {

#ifndef BOT
template <CLIENT_VERSION V>
effect<V>::effect(const fb::game::object& me, uint16_t value, const fb::game::effect_options& options) :
    me(me),
    value(value),
    options(options)
{ }
#endif

#ifndef BOT
template <CLIENT_VERSION V>
void effect<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint32_t>(this->options.position.has_value() ? 0 : this->me.oid());
    if constexpr (V == CLIENT_VERSION::v651)
        writer.write<uint16_t>(this->value);
    else
        writer.write<uint8_t>(static_cast<uint8_t>(this->value));

    writer.write<uint16_t>(this->options.duration);
    if (this->value != 0x86)
    {
        auto position = this->options.position.value_or(fb::model::point16_t(0, 0));
        writer.write<uint16_t>(position.x);
        writer.write<uint16_t>(position.y);
    }
}
#else
template <CLIENT_VERSION V>
void effect<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->oid = reader.read<uint32_t>();
    if constexpr (V == CLIENT_VERSION::v651)
        this->value = reader.read<uint16_t>();
    else
        this->value = reader.read<uint8_t>();

    this->duration = reader.read<uint16_t>();
    if (this->value != 0x86)
    {
        this->position.x = reader.read<uint16_t>();
        this->position.y = reader.read<uint16_t>();
    }
}
#endif

template class effect<CLIENT_VERSION::v550>;
template class effect<CLIENT_VERSION::v565>;
template class effect<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::response
