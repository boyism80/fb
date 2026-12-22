#include <fb/game/handler/protocol/map_update.h>

#include <fb/game/server.h>

namespace game_reqs = fb::protocol::game::request;
namespace game_resp = fb::protocol::game::response;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
map_update<V>::map_update(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::map_update<V>>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> map_update<V>::handle(fb::socket<character>& session, game_reqs::map_update<V>& request)
{
    auto ch  = session.self();
    auto map = ch->map();
    if (map == nullptr)
        co_return true;

    if (request.size.width > fb::game::map::MAX_UPDATE_WIDTH || request.size.height > fb::game::map::MAX_UPDATE_HEIGHT)
        co_return true;

    if constexpr (V == fb::protocol::CLIENT_VERSION::v550)
    {
        auto stream = this->server.maps.map_update_stream(*ch, *map, request.begin, request.size, request.crc);
        if (stream.has_value())
            ch->send(*stream);
        else if ((*map)(request.begin.x, request.begin.y) != nullptr)
            ch->send(game_resp::map_update(*map, request.begin, fb::model::size8_t(1, 1)));
    }
    else
    {
        ch->update_map(*map, request.begin, request.size, request.crc);
    }
    co_return true;
}

template class map_update<fb::protocol::CLIENT_VERSION::v550>;
template class map_update<fb::protocol::CLIENT_VERSION::v565>;
template class map_update<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
