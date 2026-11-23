#ifndef FB_GAME_HANDLER_CHARACTER_PROTOCOL_H
#define FB_GAME_HANDLER_CHARACTER_PROTOCOL_H

#include <async/task.h>
#include <fb/actor/self.h>
#include <fb/game/server.h>
#include <fb/handler.h>

#include <cstdint>

namespace fb::game::handler {

template <typename RequestT,
          uint32_t DurationMs    = 1000,
          uint32_t Limit         = 10,
          bool     AwaitDispatch = false,
          bool     Heartbeat     = false>
class character_protocol
    : public fb::handler::protocol<fb::game::server, RequestT, DurationMs, Limit, AwaitDispatch, Heartbeat>
{
protected:
    character_protocol(fb::game::server& server) :
        fb::handler::protocol<fb::game::server, RequestT, DurationMs, Limit, AwaitDispatch, Heartbeat>(server)
    { }

public:
    async::task<bool> handle(fb::socket<fb::game::character>& session, RequestT& request) override final
    {
        auto ch = session.actor().self();
        if (ch.has_value() == false || (*ch)->inited() == false)
            co_return true;

        co_return co_await this->handle(ch.value(), request);
    }

    virtual async::task<bool> handle(fb::actor::self<fb::game::character> ch, RequestT& request) = 0;
};

} // namespace fb::game::handler

#endif // FB_GAME_HANDLER_CHARACTER_PROTOCOL_H
