#ifndef FB_GAME_HANDLER_DIRECTION_H
#define FB_GAME_HANDLER_DIRECTION_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class direction : public fb::game::handler::character_protocol<game_reqs::direction<V>>
{
public:
    direction(fb::game::server& server);
    direction(const direction&)             = delete;
    direction(direction&&)                  = delete;
    direction& operator= (const direction&) = delete;
    direction& operator= (direction&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::direction<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_DIRECTION_H
