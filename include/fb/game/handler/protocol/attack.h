#ifndef FB_GAME_HANDLER_ATTACK_H
#define FB_GAME_HANDLER_ATTACK_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class attack : public fb::game::handler::character_protocol<game_reqs::attack<V>>
{
public:
    attack(fb::game::server& server);
    attack(const attack&)             = delete;
    attack(attack&&)                  = delete;
    attack& operator= (const attack&) = delete;
    attack& operator= (attack&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::attack<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_ATTACK_H
