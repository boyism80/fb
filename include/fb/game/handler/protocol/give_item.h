#ifndef FB_GAME_HANDLER_GIVE_ITEM_H
#define FB_GAME_HANDLER_GIVE_ITEM_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class give_item : public fb::game::handler::character_protocol<game_reqs::give_item<V>>
{
public:
    give_item(fb::game::server& server);
    give_item(const give_item&)             = delete;
    give_item(give_item&&)                  = delete;
    give_item& operator= (const give_item&) = delete;
    give_item& operator= (give_item&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> me, game_reqs::give_item<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_GIVE_ITEM_H
