#include <fb/game/protocol/bulletin/form.h>

#include <cstdint>
#include <string>
#include <vector>

namespace fb::protocol::game::response {

#ifndef BOT
bulletin_form::bulletin_form(const std::vector<fb::game::bulletin::field>& fields) :
    fields(fields)
{ }

void bulletin_form::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(SUBTYPE_FORM);
    writer.write<uint8_t>(0x00);
    for (auto& field : this->fields)
    {
        writer.write<std::string>(field.name);
        writer.write<uint8_t>(0x00);
        writer.write<uint8_t>(field.single);
        writer.write<uint8_t>(field.size);
        writer.write<std::string>(field.value.empty() ? "empty" : field.value);
        writer.write<uint8_t>(field.newline);
    }

    writer.write<uint8_t>(0x00);
}
#else
void bulletin_form::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>();
    reader.read<uint8_t>();
    this->fields.clear();
    while (reader.readable_size() > 1)
    {
        auto field = fb::game::bulletin::field{};
        field.name = reader.read<std::string, uint8_t>();
        reader.read<uint8_t>();
        field.single  = reader.read<uint8_t>() != 0;
        field.size    = reader.read<uint8_t>();
        field.value   = reader.read<std::string, uint8_t>();
        field.newline = reader.read<uint8_t>() != 0;
        this->fields.push_back(field);
    }
}
#endif

} // namespace fb::protocol::game::response
