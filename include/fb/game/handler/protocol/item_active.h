#ifndef FB_GAME_HANDLER_ITEM_ACTIVE_H
#define FB_GAME_HANDLER_ITEM_ACTIVE_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_active : public fb::game::handler::character_protocol<game_reqs::item_active<V>>
{
public:
    item_active(fb::game::server& server);
    item_active(const item_active&)             = delete;
    item_active(item_active&&)                  = delete;
    item_active& operator= (const item_active&) = delete;
    item_active& operator= (item_active&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::item_active<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_ACTIVE_H
