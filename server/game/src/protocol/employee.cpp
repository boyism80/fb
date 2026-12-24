#include <fb/game/protocol/employee.h>

#include <cstdint>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace fb::protocol::game::response {

#ifndef BOT
employee<CLIENT_VERSION::v651>::employee(uint32_t id, uint32_t money, uint8_t slots, uint32_t remain, std::vector<employee_item> items) :
    id(id),
    update(EMPLOYEE_UPDATE::LIST),
    money(money),
    slots(slots),
    remain(remain),
    items(std::move(items))
{ }

employee<CLIENT_VERSION::v651>::employee(uint32_t id, std::string_view title) :
    id(id),
    update(EMPLOYEE_UPDATE::TITLE),
    title(title)
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void employee<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
}

void employee<CLIENT_VERSION::v651>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>();
    this->id     = reader.read<uint32_t>();
    this->update = static_cast<EMPLOYEE_UPDATE>(reader.read<uint8_t>());
    if (this->update == EMPLOYEE_UPDATE::TITLE)
    {
        this->title = reader.read<std::string, uint8_t>();
        return;
    }

    if (this->update != EMPLOYEE_UPDATE::LIST)
        return;

    this->money = reader.read<uint32_t>();
    this->slots = reader.read<uint8_t>();
    auto size   = reader.read<uint8_t>();
    reader.read<uint8_t>();
    this->remain = reader.read<uint32_t>();
    this->items.reserve(size);
    for (uint8_t i = 0; i < size; ++i)
    {
        auto item    = employee_item{};
        item.number  = reader.read<uint32_t>();
        item.look    = reader.read<uint16_t>();
        item.color   = reader.read<uint8_t>();
        item.name    = reader.read<std::string, uint8_t>();
        item.percent = reader.read<uint8_t>();
        item.count   = reader.read<uint32_t>();
        item.price   = reader.read<uint32_t>();
        reader.read<uint32_t>();
        this->items.push_back(std::move(item));
    }
}
#else
template <CLIENT_VERSION V>
void employee<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
}

void employee<CLIENT_VERSION::v651>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(1);
    writer.write<uint32_t>(this->id);
    writer.write<uint8_t>(static_cast<uint8_t>(this->update));
    if (this->update == EMPLOYEE_UPDATE::TITLE)
    {
        writer.write<std::string, uint8_t>(this->title);
        return;
    }

    writer.write<uint32_t>(this->money);
    writer.write<uint8_t>(this->slots);
    writer.write<uint8_t>(static_cast<uint8_t>(this->items.size()));
    writer.write<uint8_t>(1);
    writer.write<uint32_t>(this->remain);
    for (const auto& item : this->items)
    {
        writer.write<uint32_t>(item.number);
        writer.write<uint16_t>(item.look);
        writer.write<uint8_t>(item.color);
        writer.write<std::string, uint8_t>(item.name);
        writer.write<uint8_t>(item.percent);
        writer.write<uint32_t>(item.count);
        writer.write<uint32_t>(item.price);
        writer.write<uint32_t>(0);
    }
}
#endif

template class employee<CLIENT_VERSION::v550>;
template class employee<CLIENT_VERSION::v565>;

} // namespace fb::protocol::game::response
