#include <fb/game/protocol/employee_request.h>

#include <cstdint>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
employee_request<V>::employee_request(uint32_t id, uint8_t action, uint32_t target, uint32_t amount) :
    id(id),
    action(action),
    target(target),
    amount(amount)
{ }
#endif

#ifdef BOT
template <CLIENT_VERSION V>
void employee_request<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    writer.write<uint8_t>(0x01);
    writer.write<uint32_t>(this->id);
    writer.write<uint8_t>(this->action);
    switch (static_cast<EMPLOYEE_ACTION>(this->action))
    {
    case EMPLOYEE_ACTION::ADD:
        writer.write<uint8_t>(static_cast<uint8_t>(this->target));
        writer.write<uint32_t>(this->amount);
        break;

    case EMPLOYEE_ACTION::WITHDRAW:
    case EMPLOYEE_ACTION::PRICE:
        writer.write<uint32_t>(this->target);
        writer.write<uint32_t>(this->amount);
        writer.write<uint32_t>(0);
        break;

    case EMPLOYEE_ACTION::TAKE:
        writer.write<uint32_t>(this->target);
        break;

    default:
        break;
    }
}
#else
template <CLIENT_VERSION V>
void employee_request<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    reader.read<uint8_t>();
    this->id     = reader.read<uint32_t>();
    this->action = reader.read<uint8_t>();
    switch (static_cast<EMPLOYEE_ACTION>(this->action))
    {
    case EMPLOYEE_ACTION::ADD:
        this->target = reader.read<uint8_t>();
        this->amount = reader.read<uint32_t>();
        break;

    case EMPLOYEE_ACTION::WITHDRAW:
    case EMPLOYEE_ACTION::PRICE:
        this->target = reader.read<uint32_t>();
        this->amount = reader.read<uint32_t>();
        break;

    case EMPLOYEE_ACTION::TAKE:
        this->target = reader.read<uint32_t>();
        break;

    default:
        break;
    }
}
#endif

template class employee_request<CLIENT_VERSION::v550>;
template class employee_request<CLIENT_VERSION::v565>;
template class employee_request<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
