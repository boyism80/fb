#include <fb/game/handler/protocol/whisper_block.h>

#include <fb/game/server.h>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
whisper_block<V>::whisper_block(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::whisper_block<V>, 1000, 20>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> whisper_block<V>::handle(fb::socket<character>& session, game_reqs::whisper_block<V>& request)
{
    using action = typename game_reqs::whisper_block<V>::ACTION;

    auto ch = session.self();
    switch (request.action)
    {
    case action::ADD:
        co_await ch->whisper_block.add(request.name);
        break;

    case action::REMOVE:
        co_await ch->whisper_block.remove(request.name);
        break;

    default:
        break;
    }

    co_return true;
}

template class whisper_block<fb::protocol::CLIENT_VERSION::v550>;
template class whisper_block<fb::protocol::CLIENT_VERSION::v565>;
template class whisper_block<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
