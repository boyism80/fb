#include <fb/game/protocol/bulletin/sections.h>

#include <algorithm>
#include <cstdint>
#include <string>
#include <utility>
#include <vector>

using table = fb::model::table;

namespace fb::protocol::game::response {

#ifndef BOT
bulletin_sections::bulletin_sections()
{ }
#endif

#ifndef BOT
void bulletin_sections::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    auto size = table::bulletin.size();

    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(0x01);
    writer.write<uint16_t>(size);

    auto sorted_items   = std::vector<std::pair<uint32_t, const fb::model::bulletin*>>{};
    auto bulletin_table = table::bulletin;
    for (const auto& pair : bulletin_table)
    {
        sorted_items.emplace_back(pair.first, &pair.second);
    }

    std::sort(sorted_items.begin(), sorted_items.end(), [](const auto& a, const auto& b) {
        return a.first < b.first;
    });

    for (const auto& [k, v] : sorted_items)
    {
        writer.write<uint16_t>(k);
        writer.write<std::string>(fb::model::text(v->name));
    }
}
#else
void bulletin_sections::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>();
    auto size = reader.read<uint16_t>();
    for (auto i = 0; i < size; i++)
    {
        auto id    = reader.read<uint16_t>();
        auto title = reader.read<std::string, uint8_t>();

        this->bulletins.push_back(fb::bot::bulletin(id, title));
    }
}
#endif

} // namespace fb::protocol::game::response