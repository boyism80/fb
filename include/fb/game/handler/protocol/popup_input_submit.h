#ifndef FB_GAME_HANDLER_PROTOCOL_POPUP_INPUT_SUBMIT_H
#define FB_GAME_HANDLER_PROTOCOL_POPUP_INPUT_SUBMIT_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

/**
 * Handler for C2S popup_input_submit (0x23) from popup_input dismiss.
 * Resumes ch->dialog with the edited text (same session slot as ch:input).
 */
template <fb::protocol::CLIENT_VERSION V>
class popup_input_submit : public fb::game::handler::character_protocol<game_reqs::popup_input_submit<V>>
{
public:
    popup_input_submit(fb::game::server& server) :
        fb::game::handler::character_protocol<game_reqs::popup_input_submit<V>>(server)
    { }
    popup_input_submit(const popup_input_submit&)             = delete;
    popup_input_submit(popup_input_submit&&)                  = delete;
    popup_input_submit& operator= (const popup_input_submit&) = delete;
    popup_input_submit& operator= (popup_input_submit&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::popup_input_submit<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif
