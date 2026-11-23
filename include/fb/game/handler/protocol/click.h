#ifndef FB_GAME_HANDLER_CLICK_H
#define FB_GAME_HANDLER_CLICK_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class click : public fb::game::handler::character_protocol<game_reqs::click<V>>
{
public:
    click(fb::game::server& server);
    click(const click&)             = delete;
    click(click&&)                  = delete;
    click& operator= (const click&) = delete;
    click& operator= (click&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::click<V>& request) override;

private:
    async::task<void> handle_f1(fb::actor::self<character> ch);
    async::task<void> handle_f2(fb::actor::self<character> ch);
    async::task<void> handle_object_click(fb::actor::self<character> ch, game_reqs::click<V>& request);
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_CLICK_H
