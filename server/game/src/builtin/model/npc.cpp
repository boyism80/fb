#include <fb/game/builtin/model.h>
#include <fb/game/server.h>
#include <fb/model/model.h>

#include <cstdint>

using namespace fb::game;
using table = fb::model::table;

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::model::npc, "fb.model.npc")
{"sell",                builtin::model::npc::builtin_sell},
{"sell_price",          builtin::model::npc::builtin_sell_price},
{"buy",                 builtin::model::npc::builtin_buy},
{"buy_price",           builtin::model::npc::builtin_buy_price},
{"interaction",         builtin::model::npc::builtin_interaction},
END_LUA_EXTENSION;
// clang-format on

int builtin::model::npc::builtin_sell(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto npc = lua->touserdata<fb::model::npc>(1);
    if (npc == nullptr)
        return 0;

    lua->new_table();
    for (int i = 0; i < npc->sell.size(); i++)
    {
        lua->pushinteger(i + 1);
        lua->pushinteger(npc->sell[i]);
        lua_settable(L, -3);
    }

    return 1;
}

int builtin::model::npc::builtin_sell_price(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto npc = lua->touserdata<fb::model::npc>(1);
    if (npc == nullptr)
        return 0;

    auto item = lua->is_userdata<fb::model::item>(2) ? lua->touserdata<fb::model::item>(2).get() : table::item->name2item(lua->tostring(2), lua->tostring(3, "locale", "ko"));
    if (item == nullptr)
        return 0;

    auto sell = table::sell->find(*npc, *item);
    if (sell == nullptr)
        return 0;

    lua->pushinteger(sell->calculate_price());
    return 1;
}

int builtin::model::npc::builtin_buy_price(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto npc = lua->touserdata<fb::model::npc>(1);
    if (npc == nullptr)
        return 0;

    auto item = lua->is_userdata<fb::model::item>(2) ? lua->touserdata<fb::model::item>(2).get() : table::item->name2item(lua->tostring(2), lua->tostring(3, "locale", "ko"));
    if (item == nullptr)
        return 0;

    auto buy = table::buy->find(*npc, *item);
    if (buy == nullptr)
        return 0;

    lua->pushinteger(buy->calculate_price());
    return 1;
}

int builtin::model::npc::builtin_buy(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto npc = lua->touserdata<fb::model::npc>(1);
    if (npc == nullptr)
        return 0;

    if (npc->buy.has_value())
        lua->pushinteger(npc->buy.value());
    else
        lua->pushnil();

    return 1;
}

int builtin::model::npc::builtin_interaction(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto npc = lua->touserdata<fb::model::npc>(1);
    if (npc == nullptr)
        return 0;

    lua->pushinteger(static_cast<uint8_t>(npc->interaction));
    return 1;
}
