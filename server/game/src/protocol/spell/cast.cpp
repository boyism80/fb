#include <fb/game/protocol/spell/cast.h>

#include <cstdint>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
spell_cast<V>::spell_cast(SPELL_TYPE type, uint8_t slot, std::string_view message, uint32_t oid, const fb::model::point<uint16_t>& position) :
    type(type),
    slot(slot),
    message(std::string(message)),
    oid(oid),
    position(position)
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void spell_cast<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(this->slot + 1);

    switch (this->type)
    {
    case SPELL_TYPE::INPUT:
    {
        auto message = cp949(this->message);
        writer.write((const void*)message.c_str(), message.size() + 1);
    }

    break;

    case SPELL_TYPE::TARGET:
        writer.write<uint32_t>(this->oid);
        writer.write<uint16_t>(this->position.x);
        writer.write<uint16_t>(this->position.y);
        break;
    }
}
#else
template <CLIENT_VERSION V>
void spell_cast<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    this->slot = reader.read<uint8_t>() - 1;

    auto remained = reader.readable_size();
    auto buffer   = std::make_unique<uint8_t[]>(remained);
    reader.read(buffer.get(), remained);

    auto writer = fb::stream_writer(this->buffer);
    writer.write(buffer.get(), remained);
}

template <CLIENT_VERSION V>
void spell_cast<V>::parse(SPELL_TYPE type)
{
    auto reader = fb::stream_reader<big_endian>(this->buffer);
    switch (type)
    {
    case SPELL_TYPE::INPUT:
    {
        if (this->buffer.empty())
            throw std::runtime_error("spell_cast::parse: buffer is empty");

        this->message = utf8((const char*)this->buffer.data());
    }

    break;

    case SPELL_TYPE::TARGET:
    {
        this->oid        = reader.read<uint32_t>();
        this->position.x = reader.read<uint16_t>();
        this->position.y = reader.read<uint16_t>();
    }

    break;

    case SPELL_TYPE::NUMBER4:
        this->numbers.push_back(reader.read<uint16_t>());
        [[fallthrough]];

    case SPELL_TYPE::NUMBER3:
        this->numbers.push_back(reader.read<uint16_t>());
        [[fallthrough]];

    case SPELL_TYPE::NUMBER2:
        this->numbers.push_back(reader.read<uint16_t>());
        [[fallthrough]];

    case SPELL_TYPE::NUMBER:
        this->numbers.push_back(reader.read<uint16_t>());
        break;

    case SPELL_TYPE::ITEM:
        this->item = reader.read<uint8_t>() - 1;
        break;
    }
}

template <>
void spell_cast<CLIENT_VERSION::v651>::parse(SPELL_TYPE type)
{
    auto reader = fb::stream_reader<big_endian>(this->buffer);
    switch (type)
    {
    case SPELL_TYPE::INPUT:
    {
        if (this->buffer.empty())
            throw std::runtime_error("spell_cast::parse: buffer is empty");

        auto n = this->buffer.size();
        while (n > 0 && this->buffer[n - 1] == 0)
        {
            --n;
        }
        this->message = utf8(std::string_view(reinterpret_cast<const char*>(this->buffer.data()), n));
    }

    break;

    case SPELL_TYPE::TARGET:
    {
        this->oid        = reader.read<uint32_t>();
        this->position.x = reader.read<uint16_t>();
        this->position.y = reader.read<uint16_t>();
    }

    break;

    case SPELL_TYPE::NUMBER4:
        this->numbers.push_back(reader.read<uint16_t>());
        [[fallthrough]];

    case SPELL_TYPE::NUMBER3:
        this->numbers.push_back(reader.read<uint16_t>());
        [[fallthrough]];

    case SPELL_TYPE::NUMBER2:
        this->numbers.push_back(reader.read<uint16_t>());
        [[fallthrough]];

    case SPELL_TYPE::NUMBER:
        this->numbers.push_back(reader.read<uint16_t>());
        break;

    case SPELL_TYPE::ITEM:
        this->item = reader.read<uint8_t>() - 1;
        break;
    }
}
#endif

template class spell_cast<CLIENT_VERSION::v550>;
template class spell_cast<CLIENT_VERSION::v565>;
template class spell_cast<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
