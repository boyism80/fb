#include <fb/game/protocol/hired_merchant_action.h>

#include <cstdint>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
hired_merchant_action<V>::hired_merchant_action(uint32_t token, uint8_t action, uint32_t target, uint32_t value) :
    token(token),
    action(action),
    target(target),
    value(value)
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void hired_merchant_action<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(0x01);
    writer.write<uint32_t>(this->token);
    writer.write<uint8_t>(this->action);
    switch (this->action)
    {
    case ADD:
        writer.write<uint8_t>(static_cast<uint8_t>(this->target));
        writer.write<uint32_t>(this->value);
        break;

    case WITHDRAW:
        writer.write<uint32_t>(0);
        writer.write<uint32_t>(this->value);
        writer.write<uint16_t>(0);
        writer.write<uint16_t>(0);
        break;

    case PRICE:
        writer.write<uint32_t>(this->target);
        writer.write<uint32_t>(this->value);
        writer.write<uint32_t>(1);
        break;

    case TAKE:
        writer.write<uint32_t>(this->target);
        break;
    }
}
#else
template <CLIENT_VERSION V>
void hired_merchant_action<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>(); // constant 0x01
    this->token  = reader.read<uint32_t>();
    this->action = reader.read<uint8_t>();
}

template <>
void hired_merchant_action<CLIENT_VERSION::v651>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>(); // constant 0x01
    this->token  = reader.read<uint32_t>();
    this->action = reader.read<uint8_t>();
    switch (this->action)
    {
    case ADD:
        this->target = reader.read<uint8_t>();
        this->value  = reader.read<uint32_t>();
        break;

    case WITHDRAW:
        reader.read<uint32_t>(); // 0
        this->value = reader.read<uint32_t>();
        reader.read<uint16_t>(); // 0
        reader.read<uint16_t>(); // 0
        break;

    case PRICE:
        this->target = reader.read<uint32_t>();
        this->value  = reader.read<uint32_t>();
        reader.read<uint32_t>(); // 1
        break;

    case TAKE:
        this->target = reader.read<uint32_t>();
        break;
    }
}
#endif

template class hired_merchant_action<CLIENT_VERSION::v550>;
template class hired_merchant_action<CLIENT_VERSION::v565>;
template class hired_merchant_action<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
