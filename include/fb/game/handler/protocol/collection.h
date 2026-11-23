#ifndef FB_GAME_HANDLER_PROTOCOL_COLLECTION_H
#define FB_GAME_HANDLER_PROTOCOL_COLLECTION_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class collection : public fb::game::handler::character_protocol<game_reqs::collection<V>>
{
public:
    collection(fb::game::server& server) :
        fb::game::handler::character_protocol<game_reqs::collection<V>>(server)
    { }
    collection(const collection&)             = delete;
    collection(collection&&)                  = delete;
    collection& operator= (const collection&) = delete;
    collection& operator= (collection&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::collection<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif
