#ifndef FB_GAME_HANDLER_ITEM_EAT_H
#define FB_GAME_HANDLER_ITEM_EAT_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_eat : public fb::handler::protocol<fb::game::server, game_reqs::item_eat<V>>
{
public:
    item_eat(fb::game::server& server);
    item_eat(const item_eat&)             = delete;
    item_eat(item_eat&&)                  = delete;
    item_eat& operator= (const item_eat&) = delete;
    item_eat& operator= (item_eat&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::item_eat<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_EAT_H
