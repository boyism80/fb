#ifndef FB_GAME_HANDLER_PARCEL_H
#define FB_GAME_HANDLER_PARCEL_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class parcel : public fb::handler::protocol<fb::game::server, game_reqs::parcel<V>>
{
public:
    parcel(fb::game::server& server);
    parcel(const parcel&)             = delete;
    parcel(parcel&&)                  = delete;
    parcel& operator= (const parcel&) = delete;
    parcel& operator= (parcel&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::parcel<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_PARCEL_H
