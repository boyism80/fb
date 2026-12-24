#include <fb/game/protocol/item/look.h>

#include <cstdint>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
item_look<V>::item_look(uint16_t x, uint16_t y) :
    x(x),
    y(y)
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void item_look<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint16_t>(this->x);
    writer.write<uint16_t>(this->y);
}
#else
template <CLIENT_VERSION V>
void item_look<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->x = reader.read<uint16_t>();
    this->y = reader.read<uint16_t>();
}
#endif

template class item_look<CLIENT_VERSION::v550>;
template class item_look<CLIENT_VERSION::v565>;
template class item_look<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
