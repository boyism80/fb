#include <fb/game/handler/amqp/friend_message.h>

#include <fb/game/character.h>
#include <fb/game/server.h>

using namespace fb::game::handler::amqp;

friend_message::friend_message(fb::game::server& server) :
    fb::handler::amqp<fb::game::server, internal_resp::FriendMessage>(server)
{ }

async::task<void> friend_message::handle(const internal_resp::FriendMessage& message)
{
    std::ignore = co_await this->server.characters.address(message.to_uid).call([&message](fb::game::character& ch) {
        ch.message(message.message, static_cast<fb::game::MESSAGE_TYPE>(message.type));
    });
}
