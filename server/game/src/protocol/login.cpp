#include <fb/game/protocol/login.h>

#include <cstdint>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace fb::protocol::game::request {

#ifdef BOT
template <CLIENT_VERSION V>
login<V>::login(const fb::stream& params)
{
    auto reader = fb::stream_reader<big_endian>{params};
    this->deserialize(reader);
}
#endif

template <CLIENT_VERSION V>
void login<V>::write_parameter(fb::stream_writer<big_endian>& writer) const
{
    writer.write<uint32_t>(this->id);
    writer.write<std::string, uint8_t>(this->name);

    auto flags = TRANSFER_PARAM::NONE;
    if (this->transfer.has_value())
        flags |= TRANSFER_PARAM::MAP;

    if (this->match.has_value() && this->match->id != 0)
        flags |= TRANSFER_PARAM::MATCH;

    if (this->client_version == CLIENT_VERSION::v651 && this->ui_mode == CLIENT_UI_MODE::NEW)
        flags |= TRANSFER_PARAM::UI_MODE;

    if (this->follow.has_value())
        flags |= TRANSFER_PARAM::FOLLOW;

    writer.write<uint8_t>(static_cast<uint8_t>(flags));
    if (ENUM_IN(flags, TRANSFER_PARAM::MAP))
    {
        writer.write<uint32_t>(this->transfer.value().world);
        writer.write<uint16_t>(static_cast<uint16_t>(this->transfer.value().map));
        writer.write<uint16_t>(this->transfer.value().position.x);
        writer.write<uint16_t>(this->transfer.value().position.y);
    }

    if (ENUM_IN(flags, TRANSFER_PARAM::MATCH))
    {
        writer.write<uint64_t>(this->match->id);
        writer.write<uint32_t>(this->match->type);
        writer.write<uint32_t>(this->match->team);
        writer.write<uint32_t>(this->match->expected);
        writer.write<uint32_t>(this->match->team_count);
    }

    if (ENUM_IN(flags, TRANSFER_PARAM::UI_MODE))
        writer.write<uint8_t>(static_cast<uint8_t>(this->ui_mode));

    if (ENUM_IN(flags, TRANSFER_PARAM::FOLLOW))
    {
        writer.write<uint8_t>(static_cast<uint8_t>(this->follow->type));
        writer.write<std::string, uint8_t>(this->follow->name);
    }
}

template <CLIENT_VERSION V>
void login<V>::serialize(fb::stream_writer<big_endian>& writer) const
{
    header::serialize(writer);
    writer.write<uint8_t>(opcode);
    if (this->ticket.has_value())
    {
        // The tag covers the exact received bytes; re-encoding the fields could change them.
        writer.write(this->ticket->signed_bytes.data(), this->ticket->signed_bytes.size());
        writer.write(this->ticket->tag.data(), this->ticket->tag.size());
    }
    else
    {
        writer.write<uint8_t>(this->enc_type);
        writer.write<uint8_t>(this->key_size);
        writer.write((void*)this->enc_key, this->key_size);
        writer.write<uint8_t>(static_cast<uint8_t>(this->from));
        writer.write<uint16_t>(static_cast<uint16_t>(this->client_version));
        this->write_parameter(writer);
    }
}

template <CLIENT_VERSION V>
void login<V>::deserialize(fb::stream_reader<big_endian>& reader)
{
    header::deserialize(reader);
    auto begin     = reader.seek();
    this->enc_type = reader.read<uint8_t>();
    this->key_size = reader.read<uint8_t>();
    if (this->key_size > sizeof(this->enc_key))
        throw std::runtime_error("invalid encryption key size in login transfer");

    reader.read((void*)this->enc_key, this->key_size);
#ifndef BOT
    this->from = static_cast<fb::protocol::internal::Service>(reader.read<uint8_t>());
#else
    this->from = reader.read<uint8_t>();
#endif

    auto packed = reader.read<uint16_t>();
    if (is_supported(packed) == false)
        throw std::runtime_error("unsupported client version in login transfer");

    this->client_version = static_cast<CLIENT_VERSION>(packed);

    this->id   = reader.read<uint32_t>();
    this->name = reader.read<std::string, uint8_t>();

    auto flags = static_cast<TRANSFER_PARAM>(reader.read<uint8_t>());
    if (ENUM_IN(flags, TRANSFER_PARAM::MAP))
    {
        auto world     = reader.read<uint32_t>();
        auto map       = reader.read<uint16_t>();
        auto x         = reader.read<uint16_t>();
        auto y         = reader.read<uint16_t>();
        this->transfer = transfer_param{.world = world, .map = map, .position = fb::model::point<uint16_t>(x, y)};
    }

    if (ENUM_IN(flags, TRANSFER_PARAM::MATCH))
    {
        auto id         = reader.read<uint64_t>();
        auto type       = reader.read<uint32_t>();
        auto team       = reader.read<uint32_t>();
        auto expected   = reader.read<uint32_t>();
        auto team_count = reader.read<uint32_t>();
        this->match     = match_param{.id = id, .type = type, .team = team, .expected = expected, .team_count = team_count};
    }

    if (ENUM_IN(flags, TRANSFER_PARAM::UI_MODE))
        this->ui_mode = static_cast<CLIENT_UI_MODE>(reader.read<uint8_t>());
    else
        this->ui_mode = CLIENT_UI_MODE::OLD;

    if (ENUM_IN(flags, TRANSFER_PARAM::FOLLOW))
    {
        auto type = reader.read<uint8_t>();
        if (type > static_cast<uint8_t>(fb::game::FOLLOW_TYPE::RETURN))
            throw std::runtime_error("invalid follow type in login transfer");

        auto name    = reader.read<std::string, uint8_t>();
        this->follow = fb::game::transfer_follow{.type = static_cast<fb::game::FOLLOW_TYPE>(type), .name = std::move(name)};
    }

    auto ticket   = ticket_param{};
    ticket.expire = reader.read<uint32_t>();
    ticket.nonce  = reader.read<uint64_t>();

    auto end = reader.seek();
    ticket.signed_bytes.resize(end - begin);
    reader.seek(begin);
    reader.read(ticket.signed_bytes.data(), ticket.signed_bytes.size());
    reader.read(ticket.tag.data(), ticket.tag.size());
    this->ticket = std::move(ticket);
}

template class login<CLIENT_VERSION::v550>;
template class login<CLIENT_VERSION::v565>;
template class login<CLIENT_VERSION::v651>;

} // namespace fb::protocol::game::request
