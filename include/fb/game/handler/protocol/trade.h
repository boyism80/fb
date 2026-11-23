#ifndef FB_GAME_HANDLER_TRADE_H
#define FB_GAME_HANDLER_TRADE_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class trade : public fb::game::handler::character_protocol<game_reqs::trade<V>>
{
public:
    trade(fb::game::server& server);
    trade(const trade&)             = delete;
    trade(trade&&)                  = delete;
    trade& operator= (const trade&) = delete;
    trade& operator= (trade&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> me, game_reqs::trade<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_TRADE_H
