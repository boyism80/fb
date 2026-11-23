#ifndef FB_GAME_HANDLER_GROUP_H
#define FB_GAME_HANDLER_GROUP_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class group : public fb::game::handler::character_protocol<game_reqs::group<V>>
{
public:
    group(fb::game::server& server);
    group(const group&)             = delete;
    group(group&&)                  = delete;
    group& operator= (const group&) = delete;
    group& operator= (group&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> me, game_reqs::group<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_GROUP_H
