#ifndef FB_GAME_HANDLER_ITEM_LOOK_H
#define FB_GAME_HANDLER_ITEM_LOOK_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_look : public fb::handler::protocol<fb::game::server, game_reqs::item_look<V>>
{
public:
    item_look(fb::game::server& server);
    item_look(const item_look&)             = delete;
    item_look(item_look&&)                  = delete;
    item_look& operator= (const item_look&) = delete;
    item_look& operator= (item_look&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::item_look<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_LOOK_H
