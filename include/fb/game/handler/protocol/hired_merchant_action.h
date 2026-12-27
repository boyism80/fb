#ifndef FB_GAME_HANDLER_PROTOCOL_HIRED_MERCHANT_ACTION_H
#define FB_GAME_HANDLER_PROTOCOL_HIRED_MERCHANT_ACTION_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

/**
 * Handler for C2S hired_merchant_action (0x54), sent by the window that S2C hired_merchant (0x4F) opens.
 * No server side behaviour yet.
 */
template <fb::protocol::CLIENT_VERSION V>
class hired_merchant_action : public fb::handler::protocol<fb::game::server, game_reqs::hired_merchant_action<V>>
{
public:
    hired_merchant_action(fb::game::server& server) :
        fb::handler::protocol<fb::game::server, game_reqs::hired_merchant_action<V>>(server)
    { }
    hired_merchant_action(const hired_merchant_action&)             = delete;
    hired_merchant_action(hired_merchant_action&&)                  = delete;
    hired_merchant_action& operator= (const hired_merchant_action&) = delete;
    hired_merchant_action& operator= (hired_merchant_action&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::hired_merchant_action<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif
