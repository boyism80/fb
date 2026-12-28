#include <fb/game/protocol/hired_merchant.h>

#include <cstdint>
#include <string>
#include <utility>
#include <vector>

namespace fb::protocol::game::response {

#ifndef BOT
hired_merchant<CLIENT_VERSION::v651>::hired_merchant(uint32_t token, uint32_t money, uint8_t cells, bool expires, uint32_t seconds, std::vector<hired_merchant_entry> entries) :
    token(token),
    kind(FILL),
    money(money),
    cells(cells),
    expires(expires),
    seconds(seconds),
    entries(std::move(entries))
{ }

hired_merchant<CLIENT_VERSION::v651>::hired_merchant(uint32_t token, std::string name) :
    token(token),
    kind(NAME),
    name(std::move(name))
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void hired_merchant<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
}

void hired_merchant<CLIENT_VERSION::v651>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>(); // 1
    this->token = reader.read<uint32_t>();
    this->kind  = reader.read<uint8_t>();
    if (this->kind == NAME)
    {
        this->name = reader.read<std::string, uint8_t>();
        return;
    }

    this->money   = reader.read<uint32_t>();
    this->cells   = reader.read<uint8_t>();
    auto n        = reader.read<uint8_t>();
    this->expires = reader.read<uint8_t>() != 0;
    this->seconds = reader.read<uint32_t>();
    this->entries.clear();
    this->entries.reserve(n);
    for (uint8_t i = 0; i < n; ++i)
    {
        hired_merchant_entry e;
        e.id = reader.read<uint32_t>();
        if (e.id == 0)
        {
            e.money = reader.read<uint32_t>();
        }
        else
        {
            e.look    = reader.read<uint16_t>();
            e.color   = reader.read<uint8_t>();
            e.name    = reader.read<std::string, uint8_t>();
            e.percent = reader.read<uint8_t>();
            e.count   = reader.read<uint32_t>();
            e.price   = reader.read<uint32_t>();
            reader.read<uint32_t>(); // unused by the window
        }

        this->entries.push_back(std::move(e));
    }
}
#else
template <CLIENT_VERSION V>
void hired_merchant<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
}

void hired_merchant<CLIENT_VERSION::v651>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(1);
    writer.write<uint32_t>(this->token);
    writer.write<uint8_t>(this->kind);
    if (this->kind == NAME)
    {
        writer.write<std::string, uint8_t>(this->name);
        return;
    }

    writer.write<uint32_t>(this->money);
    writer.write<uint8_t>(this->cells);
    writer.write<uint8_t>(static_cast<uint8_t>(this->entries.size()));
    writer.write<uint8_t>(this->expires ? 1 : 0);
    writer.write<uint32_t>(this->seconds);
    for (const auto& e : this->entries)
    {
        writer.write<uint32_t>(e.id);
        if (e.id == 0)
        {
            writer.write<uint32_t>(e.money);
        }
        else
        {
            writer.write<uint16_t>(e.look);
            writer.write<uint8_t>(e.color);
            writer.write<std::string, uint8_t>(e.name);
            writer.write<uint8_t>(e.percent);
            writer.write<uint32_t>(e.count);
            writer.write<uint32_t>(e.price);
            writer.write<uint32_t>(0); // unused by the window
        }
    }
}
#endif

template class hired_merchant<CLIENT_VERSION::v550>;
template class hired_merchant<CLIENT_VERSION::v565>;

} // namespace fb::protocol::game::response
