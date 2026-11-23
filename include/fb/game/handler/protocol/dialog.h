#ifndef FB_GAME_HANDLER_DIALOG_H
#define FB_GAME_HANDLER_DIALOG_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>
#include <fb/lua.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class dialog : public fb::game::handler::character_protocol<game_reqs::dialog<V>>
{
public:
    dialog(fb::game::server& server);
    dialog(const dialog&)             = delete;
    dialog(dialog&&)                  = delete;
    dialog& operator= (const dialog&) = delete;
    dialog& operator= (dialog&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::dialog<V>& request) override;

private:
    lua_Integer selected(const std::vector<std::string>& choices, const game_reqs::dialog<V>& request);
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_DIALOG_H
