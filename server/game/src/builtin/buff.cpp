#include <fb/actor/lua.h>
#include <fb/game/builtin/spell.h>
#include <fb/game/server.h>
#include <fb/game/spell.h>

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <memory>

using namespace fb::game;

// clang-format off
IMPLEMENT_LUA_EXTENSION(buff, "fb.game.buff")
{"model",              builtin::buff::builtin_model},
{"time",               builtin::buff::builtin_time},
{"strike",             builtin::buff::builtin_strike},
END_LUA_EXTENSION; // clang-format on

int builtin::buff::builtin_model(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto buff = lua->touserdata<fb::game::buff>(1);
    if (buff == nullptr)
        return 0;

    lua->pushobject(buff->model());
    return 1;
}

int builtin::buff::builtin_time(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto buff = lua->touserdata<fb::game::buff>(1);
    if (buff == nullptr)
        return 0;

    // The buff timer reads and extends the duration on the owner's thread.
    auto weak         = buff->weak_from_this_as<fb::game::buff>();
    auto owner        = lua->executor.actors.address(buff->owner.lock());
    auto seconds      = argc == 1 ? 0 : lua->tointeger(2);
    auto remaining_ms = std::make_shared<int64_t>(0);
    auto builder      = lua->new_co_builder(owner);
    builder.yield     = [=](fb::game::object& owner) -> async::task<void> {
        auto locked = weak.lock();
        if (locked == nullptr)
            co_return;

        if (argc == 1)
        {
            *remaining_ms = (std::max)(static_cast<int64_t>(locked->remaining().total_milliseconds()), int64_t(0));
            co_return;
        }

        if (owner.buffs.find(locked->model().id) == locked)
            owner.buffs.renew(locked->model().id, static_cast<uint32_t>(std::clamp<lua_Integer>(seconds, 0, UINT32_MAX)));

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (argc == 1)
        {
            lua->pushinteger(static_cast<lua_Integer>(*remaining_ms / 1000));
            co_return 1;
        }
        else
        {
            co_return 0;
        }
    };

    return builder.run();
}

int builtin::buff::builtin_strike(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto buff = lua->touserdata<fb::game::buff>(1);
    if (buff == nullptr || lua_istable(L, 2) == false)
        return 0;

    auto effect = fb::game::strike_effect{};
    lua_getfield(L, 2, "rate");
    if (!lua_isnil(L, -1))
        effect.rate = static_cast<float>(lua_tonumber(L, -1));
    lua_pop(L, 1);

    lua_getfield(L, 2, "side");
    effect.side = lua_toboolean(L, -1) != 0;
    lua_pop(L, 1);

    lua_getfield(L, 2, "back");
    effect.back = lua_toboolean(L, -1) != 0;
    lua_pop(L, 1);

    lua_getfield(L, 2, "swings");
    if (!lua_isnil(L, -1))
        effect.swings = static_cast<uint8_t>(std::clamp<lua_Integer>(lua_tointeger(L, -1), 0, UINT8_MAX));
    lua_pop(L, 1);

    lua_getfield(L, 2, "fade_hit");
    effect.fade_hit = lua_toboolean(L, -1) != 0;
    lua_pop(L, 1);

    lua_getfield(L, 2, "fade_action");
    effect.fade_action = lua_toboolean(L, -1) != 0;
    lua_pop(L, 1);

    auto weak     = buff->weak_from_this_as<fb::game::buff>();
    auto owner    = lua->executor.actors.address(buff->owner.lock());
    auto builder  = lua->new_co_builder(owner);
    builder.yield = [=](fb::game::object& owner) -> async::task<void> {
        auto locked = weak.lock();
        if (locked != nullptr && owner.buffs.find(locked->model().id) == locked)
            locked->strike(effect);

        co_return;
    };

    builder.resume = []() -> async::task<int> {
        co_return 0;
    };

    return builder.run();
}
