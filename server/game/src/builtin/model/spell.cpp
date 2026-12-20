#include <fb/game/builtin/model.h>
#include <fb/game/server.h>
#include <fb/model/model.h>

using namespace fb::game;

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::model::spell, "fb.model.spell")
{"type",                builtin::model::spell::builtin_type},
{"name",                builtin::model::spell::builtin_name},
{"named",               builtin::model::spell::builtin_named},
{"concast",             builtin::model::spell::builtin_concast},
{"damaged",             builtin::model::spell::builtin_damaged},
{"message",             builtin::model::spell::builtin_message},
END_LUA_EXTENSION;
// clang-format on

int builtin::model::spell::builtin_type(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto spell = lua->touserdata<fb::model::spell>(1);
    if (spell == nullptr)
        return 0;

    lua->pushinteger(spell->type);
    return 1;
}

int builtin::model::spell::builtin_name(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto spell = lua->touserdata<fb::model::spell>(1);
    if (spell == nullptr)
        return 0;

    lua->pushstring(fb::model::text(spell->name));
    return 1;
}

int builtin::model::spell::builtin_named(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto spell = lua->touserdata<fb::model::spell>(1);
    if (spell == nullptr)
        return 0;

    lua->pushboolean(fb::model::named(spell->name, lua->tostring(2), lua->tostring(3, "locale", "ko")));
    return 1;
}

int builtin::model::spell::builtin_message(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto spell = lua->touserdata<fb::model::spell>(1);
    if (spell == nullptr)
        return 0;

    lua->pushstring(spell->message.has_value() ? fb::model::text(*spell->message) : std::string{});
    return 1;
}

int builtin::model::spell::builtin_concast(lua_State* L)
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

int builtin::model::spell::builtin_damaged(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto hooks = lua->env<script_hooks>(script_hooks::REGISTRY_KEY);
    if (hooks == nullptr)
        return luaL_error(L, "damaged is only available in on_init");

    hooks->damaged.push_back(lua->tostring(2));
    return 0;
}
