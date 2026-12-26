#include <fb/game/handler/amqp/summon.h>

#include <fb/game/character.h>
#include <fb/game/server.h>

using namespace fb::game::handler::amqp;

summon::summon(fb::game::server& server) :
    fb::handler::amqp<fb::game::server, internal_resp::Summon>(server)
{ }

async::task<void> summon::handle(const internal_resp::Summon& message)
{
    this->server.characters.address(message.to).post([from = message.from, map = message.map](fb::game::character& ch) -> async::task<void> {
        auto results = co_await ch.script("scripts/follow.lua", "on_summon", {fb::lua::value::of(static_cast<lua_Number>(map))});
        if (results.has_value() && results->empty() == false && results->front().is_true())
            std::ignore = co_await ch.follow.start(fb::game::FOLLOW_TYPE::SUMMON, from);
    });
    co_return;
}
