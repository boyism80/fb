#include <fb/game/handler/protocol/save_request.h>

#include <fb/game/server.h>

#include <tuple>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
save_request<V>::save_request(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::save_request<V>, 10000, 1>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> save_request<V>::handle(fb::socket<character>& session, game_reqs::save_request<V>& request)
{
    auto ch     = session.self();
    std::ignore = co_await this->server.save(*ch);
    co_return true;
}

template class save_request<fb::protocol::CLIENT_VERSION::v550>;
template class save_request<fb::protocol::CLIENT_VERSION::v565>;
template class save_request<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
