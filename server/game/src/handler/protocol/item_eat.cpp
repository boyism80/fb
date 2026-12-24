#include <fb/game/handler/protocol/item_eat.h>

#include <fb/game/server.h>

#include <tuple>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
item_eat<V>::item_eat(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::item_eat<V>>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> item_eat<V>::handle(fb::socket<character>& session, game_reqs::item_eat<V>& request)
{
    auto ch     = session.self();
    std::ignore = co_await ch->items.active(request.index);
    co_return true;
}

template class item_eat<fb::protocol::CLIENT_VERSION::v550>;
template class item_eat<fb::protocol::CLIENT_VERSION::v565>;
template class item_eat<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
