#ifndef FB_GAME_HANDLER_ITEM_DROP_MONEY_H
#define FB_GAME_HANDLER_ITEM_DROP_MONEY_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_drop_money : public fb::game::handler::character_protocol<game_reqs::item_drop_money<V>>
{
public:
    item_drop_money(fb::game::server& server);
    item_drop_money(const item_drop_money&)             = delete;
    item_drop_money(item_drop_money&&)                  = delete;
    item_drop_money& operator= (const item_drop_money&) = delete;
    item_drop_money& operator= (item_drop_money&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::item_drop_money<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_DROP_MONEY_H
