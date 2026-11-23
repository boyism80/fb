#ifndef FB_GAME_HANDLER_ITEM_INFO_H
#define FB_GAME_HANDLER_ITEM_INFO_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class item_info : public fb::game::handler::character_protocol<game_reqs::item_info<V>>
{
public:
    item_info(fb::game::server& server);
    item_info(const item_info&)             = delete;
    item_info(item_info&&)                  = delete;
    item_info& operator= (const item_info&) = delete;
    item_info& operator= (item_info&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::item_info<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ITEM_INFO_H
