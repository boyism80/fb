#ifndef FB_GAME_HANDLER_AMQP_ANSWER_VISIT_H
#define FB_GAME_HANDLER_AMQP_ANSWER_VISIT_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::amqp {

namespace internal_resp = fb::protocol::internal::response;

class answer_visit : public fb::handler::amqp<fb::game::server, internal_resp::AnswerVisit>
{
public:
    answer_visit(fb::game::server& server);
    answer_visit(const answer_visit&)             = delete;
    answer_visit(answer_visit&&)                  = delete;
    answer_visit& operator= (const answer_visit&) = delete;
    answer_visit& operator= (answer_visit&&)      = delete;

    async::task<void> handle(const internal_resp::AnswerVisit& message) override;
};

} // namespace fb::game::handler::amqp

#endif // FB_GAME_HANDLER_AMQP_ANSWER_VISIT_H
