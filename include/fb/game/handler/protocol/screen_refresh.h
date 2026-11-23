#ifndef FB_GAME_HANDLER_SCREEN_REFRESH_H
#define FB_GAME_HANDLER_SCREEN_REFRESH_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class screen_refresh : public fb::game::handler::character_protocol<game_reqs::screen_refresh<V>>
{
public:
    screen_refresh(fb::game::server& server);
    screen_refresh(const screen_refresh&)             = delete;
    screen_refresh(screen_refresh&&)                  = delete;
    screen_refresh& operator= (const screen_refresh&) = delete;
    screen_refresh& operator= (screen_refresh&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::screen_refresh<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_SCREEN_REFRESH_H
