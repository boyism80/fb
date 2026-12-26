#include <fb/game/handler/amqp/answer_visit.h>

#include <fb/game/character.h>
#include <fb/game/server.h>

using namespace fb::game::handler::amqp;

answer_visit::answer_visit(fb::game::server& server) :
    fb::handler::amqp<fb::game::server, internal_resp::AnswerVisit>(server)
{ }

async::task<void> answer_visit::handle(const internal_resp::AnswerVisit& message)
{
    this->server.characters.address(message.uid).post([message](fb::game::character& ch) -> async::task<void> {
        co_await ch.marriage.visit(message);
    });
    co_return;
}
