#ifndef FB_GAME_HANDLER_SWAP_H
#define FB_GAME_HANDLER_SWAP_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class swap : public fb::game::handler::character_protocol<game_reqs::swap<V>>
{
public:
    swap(fb::game::server& server);
    swap(const swap&)             = delete;
    swap(swap&&)                  = delete;
    swap& operator= (const swap&) = delete;
    swap& operator= (swap&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::swap<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_SWAP_H
