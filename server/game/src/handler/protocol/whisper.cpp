#include <fb/game/handler/protocol/whisper.h>

#include <fb/game/server.h>
#include <fb/http_client.h>
#include <fb/logger.h>

#include <exception>
#include <optional>
#include <string>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
whisper<V>::whisper(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::whisper<V>>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> whisper<V>::handle(fb::socket<character>& session, game_reqs::whisper<V>& request)
{
    auto me = session.self();
    if (me->map() == nullptr)
        co_return true;

    auto error = std::optional<std::string>{};
    try
    {
        co_await me->whisper(request.name, request.message);
    }
    catch (fb::http_error& e)
    {
        fb::logger::warn("whisper to {} failed: {}", request.name, e.what());
        error = _TEXT(MESSAGE_CHAT_UNCONFIRMED);
    }
    catch (std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
        me->message(error.value(), MESSAGE_TYPE::NOTIFY);

    co_return true;
}

template class whisper<fb::protocol::CLIENT_VERSION::v550>;
template class whisper<fb::protocol::CLIENT_VERSION::v565>;
template class whisper<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
