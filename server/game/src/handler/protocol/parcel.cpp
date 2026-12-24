#include <fb/game/handler/protocol/parcel.h>

#include <fb/game/server.h>

#include <utility>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
parcel<V>::parcel(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::parcel<V>>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> parcel<V>::handle(fb::socket<character>& session, game_reqs::parcel<V>& request)
{
    auto ch  = session.self();
    auto lua = this->server.lua.open("scripts/server.lua", "on_parcel");
    if (!lua)
        co_return true;

    ch->dialog.cancel("dialog cancelled");
    lua->pushobject(*ch);
    fb::lua::run_async(std::move(lua), 1);
    co_return true;
}

template class parcel<fb::protocol::CLIENT_VERSION::v550>;
template class parcel<fb::protocol::CLIENT_VERSION::v565>;
template class parcel<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
