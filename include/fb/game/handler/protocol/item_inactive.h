#ifndef FB_GAME_HANDLER_ITEM_INACTIVE_H
#define FB_GAME_HANDLER_ITEM_INACTIVE_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_inactive : public fb::game::handler::character_protocol<game_reqs::item_inactive<V>>
{
public:
    item_inactive(fb::game::server& server);
    item_inactive(const item_inactive&)             = delete;
    item_inactive(item_inactive&&)                  = delete;
    item_inactive& operator= (const item_inactive&) = delete;
    item_inactive& operator= (item_inactive&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::item_inactive<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_INACTIVE_H
