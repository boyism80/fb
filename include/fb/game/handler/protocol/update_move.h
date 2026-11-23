#ifndef FB_GAME_HANDLER_UPDATE_MOVE_H
#define FB_GAME_HANDLER_UPDATE_MOVE_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class update_move : public fb::game::handler::character_protocol<game_reqs::update_move<V>>
{
public:
    update_move(fb::game::server& server);
    update_move(const update_move&)             = delete;
    update_move(update_move&&)                  = delete;
    update_move& operator= (const update_move&) = delete;
    update_move& operator= (update_move&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::update_move<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_UPDATE_MOVE_H
