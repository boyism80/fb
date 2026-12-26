#ifndef FB_GAME_HANDLER_AMQP_ASK_VISIT_H
#define FB_GAME_HANDLER_AMQP_ASK_VISIT_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::amqp {

namespace internal_resp = fb::protocol::internal::response;

class ask_visit : public fb::handler::amqp<fb::game::server, internal_resp::AskVisit>
{
public:
    ask_visit(fb::game::server& server);
    ask_visit(const ask_visit&)             = delete;
    ask_visit(ask_visit&&)                  = delete;
    ask_visit& operator= (const ask_visit&) = delete;
    ask_visit& operator= (ask_visit&&)      = delete;

    async::task<void> handle(const internal_resp::AskVisit& message) override;
};

} // namespace fb::game::handler::amqp

#endif // FB_GAME_HANDLER_AMQP_ASK_VISIT_H
