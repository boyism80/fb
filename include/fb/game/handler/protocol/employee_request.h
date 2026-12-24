#ifndef FB_GAME_HANDLER_PROTOCOL_EMPLOYEE_REQUEST_H
#define FB_GAME_HANDLER_PROTOCOL_EMPLOYEE_REQUEST_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class employee_request : public fb::handler::protocol<fb::game::server, game_reqs::employee_request<V>>
{
public:
    employee_request(fb::game::server& server) :
        fb::handler::protocol<fb::game::server, game_reqs::employee_request<V>>(server)
    { }
    employee_request(const employee_request&)             = delete;
    employee_request(employee_request&&)                  = delete;
    employee_request& operator= (const employee_request&) = delete;
    employee_request& operator= (employee_request&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::employee_request<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif
