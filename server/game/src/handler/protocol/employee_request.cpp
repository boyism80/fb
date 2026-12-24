#include <fb/game/handler/protocol/employee_request.h>

#include <fb/game/npc.h>
#include <fb/game/server.h>
#include <macro.h>

#include <format>
#include <utility>

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> employee_request<V>::handle(fb::socket<character>& session, game_reqs::employee_request<V>& request)
{
    using ACTION = game_reqs::EMPLOYEE_ACTION;

    auto ch  = session.self();
    auto map = ch->map();
    if (map == nullptr)
        co_return true;

    auto you = map->objects[request.id];
    if (you == nullptr || you->what() != OBJECT_TYPE::NPC || you->hidden(*ch) || ch->sight(*you) == false)
        co_return true;

    auto action = static_cast<ACTION>(request.action);
    if (action != ACTION::TITLE && action != ACTION::CLOSE)
    {
        if (ch->trade != nullptr)
        {
            ch->message(_TEXT(MESSAGE_TRADE_BLOCKED_WHILE_TRADING));
            co_return true;
        }

        ch->dialog.cancel("dialog cancelled");
    }

    auto& npc = static_cast<fb::game::npc&>(*you);
    auto  lua = this->server.lua.open(std::format("scripts/npc/{}.lua", npc.model().id), "on_employee");
    if (!lua)
        co_return true;

    lua->pushobject(*ch);
    lua->pushobject(npc);
    lua->pushinteger(request.action);
    lua->pushinteger(request.target);
    lua->pushinteger(request.amount);
    fb::lua::run_async(std::move(lua), 5);
    co_return true;
}

template class employee_request<fb::protocol::CLIENT_VERSION::v550>;
template class employee_request<fb::protocol::CLIENT_VERSION::v565>;
template class employee_request<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
