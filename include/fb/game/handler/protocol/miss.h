#ifndef FB_GAME_HANDLER_MISS_H
#define FB_GAME_HANDLER_MISS_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class miss : public fb::game::handler::character_protocol<game_reqs::miss<V>>
{
public:
    miss(fb::game::server& server);
    miss(const miss&)             = delete;
    miss(miss&&)                  = delete;
    miss& operator= (const miss&) = delete;
    miss& operator= (miss&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::miss<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_MISS_H
