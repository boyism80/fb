#include <fb/game/protocol/parcel.h>

#include <cstdint>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
void parcel<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
}
#else
template <CLIENT_VERSION V>
void parcel<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
}
#endif

template class parcel<CLIENT_VERSION::v550>;
template class parcel<CLIENT_VERSION::v565>;
template class parcel<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
