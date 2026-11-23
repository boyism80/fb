#include <fb/game/handler/amqp/friend_relation.h>

#include <fb/game/character.h>
#include <fb/game/server.h>

using namespace fb::game::handler::amqp;

friend_relation::friend_relation(fb::game::server& server) :
    fb::handler::amqp<fb::game::server, internal_resp::FriendRelation>(server)
{ }

async::task<void> friend_relation::handle(const internal_resp::FriendRelation& message)
{
    std::ignore = co_await this->server.characters.address(message.user).call([&message](fb::game::character& ch) {
        ch.friends.update(message.friend_uid, message.friend_name, message.mutual);
    });
}
