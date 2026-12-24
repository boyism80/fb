#include <fb/game/handler/protocol/item_look.h>

#include <fb/game/server.h>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
item_look<V>::item_look(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::item_look<V>>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> item_look<V>::handle(fb::socket<character>& session, game_reqs::item_look<V>& request)
{
    auto ch  = session.self();
    auto map = ch->map();
    if (map == nullptr)
        co_return true;

    for (const auto& below : map->belows(fb::model::point16_t(request.x, request.y), OBJECT_TYPE::ITEM))
    {
        if (ch->sight(*below) == false)
            continue;

        ch->message(static_cast<item&>(*below).inven_name(), MESSAGE_TYPE::STATE);
    }

    co_return true;
}

template class item_look<fb::protocol::CLIENT_VERSION::v550>;
template class item_look<fb::protocol::CLIENT_VERSION::v565>;
template class item_look<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
