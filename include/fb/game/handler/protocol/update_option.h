#ifndef FB_GAME_HANDLER_UPDATE_OPTION_H
#define FB_GAME_HANDLER_UPDATE_OPTION_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

// Waits for each option change to finish so the next toggle reads the stored result.
template <fb::protocol::CLIENT_VERSION V>
class update_option : public fb::game::handler::character_protocol<game_reqs::update_option<V>, 1000, 10, true>
{
public:
    update_option(fb::game::server& server);
    update_option(const update_option&)             = delete;
    update_option(update_option&&)                  = delete;
    update_option& operator= (const update_option&) = delete;
    update_option& operator= (update_option&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::update_option<V>& request) override;
};

// clang-format off
template <>
async::task<bool> update_option<fb::protocol::CLIENT_VERSION::v651>::handle(fb::actor::self<character> ch, game_reqs::update_option<fb::protocol::CLIENT_VERSION::v651>& request);
// clang-format on

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_UPDATE_OPTION_H
