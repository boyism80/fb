#include <fb/game/protocol/item/combine.h>

#include <cstdint>
#include <vector>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
item_combine<V>::item_combine(const std::vector<uint8_t>& indices) :
    indices(indices)
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void item_combine<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(static_cast<uint8_t>(this->indices.size()));
    for (const auto& index : this->indices)
    {
        writer.write<uint8_t>(index + 1);
    }

    writer.write<uint8_t>(0x00);
}
#else
template <CLIENT_VERSION V>
void item_combine<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    auto count = reader.read<uint8_t>();
    for (int i = 0; i < count; i++)
    {
        this->indices.push_back(reader.read<uint8_t>() - 1);
    }
}

template <>
void item_combine<CLIENT_VERSION::v651>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    auto count  = reader.read<uint8_t>();
    auto extras = static_cast<int>(reader.readable_size()) - count - 1;
    if (extras != 0 && extras != count)
        return;

    for (int i = 0; i < count; i++)
    {
        this->indices.push_back(reader.read<uint8_t>() - 1);
        if (extras == count)
            reader.read<uint8_t>();
    }
}
#endif

template class item_combine<CLIENT_VERSION::v550>;
template class item_combine<CLIENT_VERSION::v565>;
template class item_combine<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
