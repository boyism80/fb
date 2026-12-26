#include <fb/game/handler/amqp/ask_visit.h>

#include <fb/game/character.h>
#include <fb/game/server.h>

using namespace fb::game::handler::amqp;

ask_visit::ask_visit(fb::game::server& server) :
    fb::handler::amqp<fb::game::server, internal_resp::AskVisit>(server)
{ }

async::task<void> ask_visit::handle(const internal_resp::AskVisit& message)
{
    this->server.characters.address(message.to).post([host = message.host, uid = message.uid](fb::game::character& ch) -> async::task<void> {
        co_await ch.marriage.answer_visit(host, uid);
    });
    co_return;
}
