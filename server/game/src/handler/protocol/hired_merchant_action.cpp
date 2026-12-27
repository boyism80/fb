#include <fb/game/handler/protocol/hired_merchant_action.h>

#include <fb/game/server.h>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> hired_merchant_action<V>::handle(fb::socket<character>& session, game_reqs::hired_merchant_action<V>& request)
{
    auto ch = session.self();
    fb::logger::info("hired_merchant_action action={} token={:#x} from {}", request.action, request.token, ch->name());
    co_return true;
}

template class hired_merchant_action<fb::protocol::CLIENT_VERSION::v550>;
template class hired_merchant_action<fb::protocol::CLIENT_VERSION::v565>;
template class hired_merchant_action<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
