#ifndef FB_GAME_HANDLER_ITEM_WIELD_H
#define FB_GAME_HANDLER_ITEM_WIELD_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_wield : public fb::handler::protocol<fb::game::server, game_reqs::item_wield<V>>
{
public:
    item_wield(fb::game::server& server);
    item_wield(const item_wield&)             = delete;
    item_wield(item_wield&&)                  = delete;
    item_wield& operator= (const item_wield&) = delete;
    item_wield& operator= (item_wield&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::item_wield<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_WIELD_H
