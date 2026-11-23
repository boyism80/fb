#ifndef FB_GAME_HANDLER_ITEM_THROWS_H
#define FB_GAME_HANDLER_ITEM_THROWS_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_throws : public fb::game::handler::character_protocol<game_reqs::item_throws<V>>
{
public:
    item_throws(fb::game::server& server);
    item_throws(const item_throws&)             = delete;
    item_throws(item_throws&&)                  = delete;
    item_throws& operator= (const item_throws&) = delete;
    item_throws& operator= (item_throws&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::item_throws<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_THROWS_H
