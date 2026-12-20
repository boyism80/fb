#include <fb/game/appearance.h>
#include <fb/game/builtin/model.h>
#include <fb/game/server.h>
#include <fb/model/model.h>

#include <exception>

using namespace fb::game;

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::model::object, "fb.model.object")
{"id",                  builtin::model::object::builtin_id},
{"name",                builtin::model::object::builtin_name},
{"named",               builtin::model::object::builtin_named},
{"look",                builtin::model::object::builtin_look},
{"color",               builtin::model::object::builtin_color},
{"appearance",          builtin::model::object::builtin_appearance},
{"strike",              builtin::model::object::builtin_strike},
END_LUA_EXTENSION;
// clang-format on

int builtin::model::object::builtin_id(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto object = lua->touserdata<fb::model::object>(1);
    if (object == nullptr)
        return 0;

    lua->pushinteger(object->id);
    return 1;
}

int builtin::model::object::builtin_name(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto object = lua->touserdata<fb::model::object>(1);
    if (object == nullptr)
        return 0;

    lua->pushstring(fb::model::text(object->name));
    return 1;
}

int builtin::model::object::builtin_named(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto object = lua->touserdata<fb::model::object>(1);
    if (object == nullptr)
        return 0;

    lua->pushboolean(fb::model::named(object->name, lua->tostring(2), lua->tostring(3, "locale", "ko")));
    return 1;
}

int builtin::model::object::builtin_look(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto object = lua->touserdata<fb::model::object>(1);
    if (object == nullptr)
        return 0;

    lua->pushinteger(object->look);
    return 1;
}

int builtin::model::object::builtin_color(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto object = lua->touserdata<fb::model::object>(1);
    if (object == nullptr)
        return 0;

    lua->pushinteger(object->color);
    return 1;
}

int builtin::model::object::builtin_appearance(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto obj = lua->touserdata<fb::model::object>(1);
    if (obj == nullptr)
        return 0;

    try
    {
        obj->create_appearance()->to_lua(lua);
        return 1;
    }
    catch (const std::exception&)
    {
        lua->pushnil();
        return 1;
    }
}

int builtin::model::object::builtin_strike(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto hooks = lua->env<script_hooks>(script_hooks::REGISTRY_KEY);
    if (hooks == nullptr)
        return luaL_error(L, "strike is only available in on_init");

    hooks->strikes.push_back(script_hook{.chance = lua_tonumber(L, 2), .func = lua->tostring(3)});
    return 0;
}
