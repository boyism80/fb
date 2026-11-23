#ifndef FB_GAME_HANDLER_ITEM_DROP_H
#define FB_GAME_HANDLER_ITEM_DROP_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_drop : public fb::game::handler::character_protocol<game_reqs::item_drop<V>>
{
public:
    item_drop(fb::game::server& server);
    item_drop(const item_drop&)             = delete;
    item_drop(item_drop&&)                  = delete;
    item_drop& operator= (const item_drop&) = delete;
    item_drop& operator= (item_drop&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::item_drop<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_DROP_H
