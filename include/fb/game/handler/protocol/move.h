#ifndef FB_GAME_HANDLER_MOVE_H
#define FB_GAME_HANDLER_MOVE_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

#include <cstdint>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class move : public fb::game::handler::character_protocol<game_reqs::move<V>>
{
public:
    move(fb::game::server& server);
    move(const move&)             = delete;
    move(move&&)                  = delete;
    move& operator= (const move&) = delete;
    move& operator= (move&&)      = delete;

    // clang-format off
    async::task<bool> handle(fb::actor::self<character> ch, DIRECTION direction, const fb::model::point16_t& position, uint8_t walk_queue_slot);
    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::move<V>& request) override;
    // clang-format on
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_MOVE_H
