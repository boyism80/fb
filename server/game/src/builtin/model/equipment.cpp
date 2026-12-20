#include <fb/game/builtin/model.h>
#include <fb/game/server.h>
#include <fb/model/model.h>

using namespace fb::game;

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::model::equipment, "fb.model.equipment")
{"dress",               builtin::model::equipment::builtin_dress},
{"concast",             builtin::model::equipment::builtin_concast},
END_LUA_EXTENSION;
// clang-format on

int builtin::model::equipment::builtin_dress(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto model = lua->touserdata<fb::model::equipment>(1);
    lua->pushinteger(model->dress);
    return 1;
}

int builtin::model::equipment::builtin_concast(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto hooks = lua->env<script_hooks>(script_hooks::REGISTRY_KEY);
    if (hooks == nullptr)
        return luaL_error(L, "concast is only available in on_init");

    hooks->concasts.push_back(lua->tostring(2));
    return 0;
}
