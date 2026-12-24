#ifndef FB_GAME_HANDLER_ITEM_WEAR_H
#define FB_GAME_HANDLER_ITEM_WEAR_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_wear : public fb::handler::protocol<fb::game::server, game_reqs::item_wear<V>>
{
public:
    item_wear(fb::game::server& server);
    item_wear(const item_wear&)             = delete;
    item_wear(item_wear&&)                  = delete;
    item_wear& operator= (const item_wear&) = delete;
    item_wear& operator= (item_wear&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::item_wear<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_WEAR_H
