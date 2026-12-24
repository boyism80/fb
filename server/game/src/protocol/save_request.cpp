#include <fb/game/protocol/save_request.h>

#include <cstdint>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
void save_request<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
}
#else
template <CLIENT_VERSION V>
void save_request<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
}
#endif

template class save_request<CLIENT_VERSION::v550>;
template class save_request<CLIENT_VERSION::v565>;
template class save_request<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
