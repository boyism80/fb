#ifndef FB_GAME_HANDLER_EMOTION_H
#define FB_GAME_HANDLER_EMOTION_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class emotion : public fb::game::handler::character_protocol<game_reqs::emotion<V>>
{
public:
    emotion(fb::game::server& server);
    emotion(const emotion&)             = delete;
    emotion(emotion&&)                  = delete;
    emotion& operator= (const emotion&) = delete;
    emotion& operator= (emotion&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::emotion<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_EMOTION_H
