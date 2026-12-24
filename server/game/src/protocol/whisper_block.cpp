#include <fb/game/protocol/whisper_block.h>

#include <cstdint>
#include <string>
#include <string_view>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
whisper_block<V>::whisper_block(uint8_t action, std::string_view name) :
    action(static_cast<ACTION>(action)),
    name(std::string(name))
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void whisper_block<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(static_cast<uint8_t>(this->action));
    if (this->action != ACTION::LIST)
        writer.write<std::string, uint8_t>(this->name);
}
#else
template <CLIENT_VERSION V>
void whisper_block<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->action = static_cast<ACTION>(reader.read<uint8_t>());
    if (this->action != ACTION::LIST)
        this->name = reader.read<std::string, uint8_t>();
}
#endif

template class whisper_block<CLIENT_VERSION::v550>;
template class whisper_block<CLIENT_VERSION::v565>;
template class whisper_block<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
