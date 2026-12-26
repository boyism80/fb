#ifndef FB_GAME_HANDLER_AMQP_SUMMON_H
#define FB_GAME_HANDLER_AMQP_SUMMON_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::amqp {

namespace internal_resp = fb::protocol::internal::response;

class summon : public fb::handler::amqp<fb::game::server, internal_resp::Summon>
{
public:
    summon(fb::game::server& server);
    summon(const summon&)             = delete;
    summon(summon&&)                  = delete;
    summon& operator= (const summon&) = delete;
    summon& operator= (summon&&)      = delete;

    async::task<void> handle(const internal_resp::Summon& message) override;
};

} // namespace fb::game::handler::amqp

#endif // FB_GAME_HANDLER_AMQP_SUMMON_H
