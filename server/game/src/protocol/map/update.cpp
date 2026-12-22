#include <fb/game/protocol/map/update.h>

#include <cstdint>

namespace fb::protocol::game::request {

using namespace fb::model::enum_value;

#ifndef BOT // server only
template <CLIENT_VERSION V>
void map_update<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->begin.x     = reader.read<uint16_t>();
    this->begin.y     = reader.read<uint16_t>();
    this->size.width  = reader.read<uint8_t>();
    this->size.height = reader.read<uint8_t>();
    this->crc         = reader.read<uint16_t>();
}

template <>
void map_update<CLIENT_VERSION::v550>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->begin.x     = reader.read<uint16_t>();
    this->begin.y     = reader.read<uint16_t>();
    this->size.width  = reader.read<uint8_t>();
    this->size.height = reader.read<uint8_t>();
    auto b2           = reader.read<uint8_t>();
    auto b1           = reader.read<uint8_t>();
    auto b0           = reader.read<uint8_t>();
    this->crc         = static_cast<uint16_t>((b1 << 8) | b0);
    (void)b2;
}

template <>
void map_update<CLIENT_VERSION::v651>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->begin.x     = reader.read<uint16_t>();
    this->begin.y     = reader.read<uint16_t>();
    this->size.width  = reader.read<uint8_t>();
    this->size.height = reader.read<uint8_t>();
    auto b2           = reader.read<uint8_t>();
    auto b1           = reader.read<uint8_t>();
    auto b0           = reader.read<uint8_t>();
    this->crc         = static_cast<uint16_t>((b1 << 8) | b0);
    (void)b2;
}
#else // bot only
template <CLIENT_VERSION V>
void map_update<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint16_t>(this->begin_x);
    writer.write<uint16_t>(this->begin_y);
    writer.write<uint8_t>(this->width);
    writer.write<uint8_t>(this->height);
    writer.write<uint16_t>(this->crc);
}

template <>
void map_update<CLIENT_VERSION::v550>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint16_t>(this->begin_x);
    writer.write<uint16_t>(this->begin_y);
    writer.write<uint8_t>(this->width);
    writer.write<uint8_t>(this->height);
    writer.write<uint8_t>(0);
    writer.write<uint8_t>(static_cast<uint8_t>(this->crc >> 8));
    writer.write<uint8_t>(static_cast<uint8_t>(this->crc));
}

template <>
void map_update<CLIENT_VERSION::v651>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint16_t>(this->begin_x);
    writer.write<uint16_t>(this->begin_y);
    writer.write<uint8_t>(this->width);
    writer.write<uint8_t>(this->height);
    writer.write<uint8_t>(0);
    writer.write<uint8_t>(static_cast<uint8_t>(this->crc >> 8));
    writer.write<uint8_t>(static_cast<uint8_t>(this->crc));
}
#endif

template class map_update<CLIENT_VERSION::v550>;
template class map_update<CLIENT_VERSION::v565>;
template class map_update<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request

namespace fb::protocol::game::response {

#ifndef BOT
map_update::map_update(const fb::game::map& map, const fb::model::point16_t& begin, const fb::model::size8_t& size) :
    map(map),
    begin(begin),
    size(size)
{ }
#endif

using namespace fb::model::enum_value;

#ifndef BOT
void map_update::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);

    if (this->map.model().effect == MAP_EFFECT_TYPE::NONE)
    {
        writer.write<uint8_t>(0x00);
    }
    else
    {
        writer.write<uint8_t>(0x04);
        writer.write<uint8_t>(static_cast<uint8_t>(this->map.model().effect));
    }

    writer.write<uint16_t>(this->begin.x);
    writer.write<uint16_t>(this->begin.y);
    writer.write<uint8_t>(this->size.width);
    writer.write<uint8_t>(this->size.height);

    uint32_t map_size = this->size.width * this->size.height * sizeof(uint16_t) * 3; // tile id, block, object
    for (int row = this->begin.y; row < this->begin.y + this->size.height; row++)
    {
        for (int col = this->begin.x; col < this->begin.x + this->size.width; col++)
        {
            auto tile = this->map(col, row);
            if (tile == nullptr)
                continue;

            writer.write<uint16_t>(tile->id);
            writer.write<uint16_t>(tile->blocked);
            writer.write<uint16_t>(tile->object);

            this->crc = (this->crc << 8) ^ CRC16_TAB[this->crc >> 8] ^ tile->id;
            this->crc = (this->crc << 8) ^ CRC16_TAB[this->crc >> 8] ^ uint16_t(tile->blocked);
            this->crc = (this->crc << 8) ^ CRC16_TAB[this->crc >> 8] ^ tile->object;
        }
    }
}
#else
void map_update::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);

    uint8_t effect_flag = reader.read<uint8_t>();
    if (effect_flag == 0x04)
    {
        this->effect = reader.read<uint8_t>();
    }
    else
    {
        this->effect = 0; // NONE
    }

    this->begin_x = reader.read<uint16_t>();
    this->begin_y = reader.read<uint16_t>();
    this->width   = reader.read<uint8_t>();
    this->height  = reader.read<uint8_t>();

    // Fully implement map tile data
    this->tiles.clear();
    uint32_t tile_count = this->width * this->height;

    for (uint32_t i = 0; i < tile_count; i++)
    {
        tile_data tile;
        tile.id      = reader.read<uint16_t>();
        tile.blocked = reader.read<uint16_t>();
        tile.object  = reader.read<uint16_t>();
        this->tiles.push_back(tile);
    }
}
#endif

} // namespace fb::protocol::game::response
