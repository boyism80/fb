#ifndef FB_GAME_HANDLER_SAVE_REQUEST_H
#define FB_GAME_HANDLER_SAVE_REQUEST_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class save_request : public fb::handler::protocol<fb::game::server, game_reqs::save_request<V>, 10000, 1>
{
public:
    save_request(fb::game::server& server);
    save_request(const save_request&)             = delete;
    save_request(save_request&&)                  = delete;
    save_request& operator= (const save_request&) = delete;
    save_request& operator= (save_request&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::save_request<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_SAVE_REQUEST_H
