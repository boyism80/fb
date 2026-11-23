#ifndef FB_GAME_HANDLER_GIVE_MONEY_H
#define FB_GAME_HANDLER_GIVE_MONEY_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class give_money : public fb::game::handler::character_protocol<game_reqs::give_money<V>>
{
public:
    give_money(fb::game::server& server);
    give_money(const give_money&)             = delete;
    give_money(give_money&&)                  = delete;
    give_money& operator= (const give_money&) = delete;
    give_money& operator= (give_money&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> me, game_reqs::give_money<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_GIVE_MONEY_H
