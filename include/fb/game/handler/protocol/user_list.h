#ifndef FB_GAME_HANDLER_USER_LIST_H
#define FB_GAME_HANDLER_USER_LIST_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class user_list : public fb::game::handler::character_protocol<game_reqs::user_list<V>>
{
public:
    user_list(fb::game::server& server);
    user_list(const user_list&)             = delete;
    user_list(user_list&&)                  = delete;
    user_list& operator= (const user_list&) = delete;
    user_list& operator= (user_list&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::user_list<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_USER_LIST_H
