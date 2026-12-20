#include <fb/game/builtin/model.h>
#include <fb/game/server.h>
#include <fb/model/model.h>

#include <cstdint>
#include <unordered_set>

using namespace fb::game;
using table = fb::model::table;

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::model::mob, "fb.model.mob")
{"speed",               builtin::model::mob::builtin_speed},
{"size",                builtin::model::mob::builtin_size},
{"damage",              builtin::model::mob::builtin_damage},
{"drop",                builtin::model::mob::builtin_drop},
{"exp",                 builtin::model::mob::builtin_exp},
{"idle",                builtin::model::mob::builtin_idle},
{"damaged",             builtin::model::mob::builtin_damaged},
{"die",                 builtin::model::mob::builtin_die},
END_LUA_EXTENSION;
// clang-format on

int builtin::model::mob::builtin_speed(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto mob = lua->touserdata<fb::model::mob>(1);
    if (mob == nullptr)
        return 0;

    lua->pushinteger(mob->speed.total_milliseconds());
    return 1;
}

int builtin::model::mob::builtin_size(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto mob = lua->touserdata<fb::model::mob>(1);
    if (mob == nullptr)
        return 0;

    lua->pushinteger(static_cast<uint8_t>(mob->size));
    return 1;
}

int builtin::model::mob::builtin_damage(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto mob = lua->touserdata<fb::model::mob>(1);
    if (mob == nullptr)
        return 0;

    lua->pushinteger(mob->damage.min);
    lua->pushinteger(mob->damage.max);
    return 2;
}

int builtin::model::mob::builtin_drop(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto model = lua->touserdata<fb::model::mob>(1);
    if (model == nullptr)
        return 0;

    lua->new_table();
    if (table::drop->contains(model->drop))
    {
        auto  i          = 0;
        auto  visit      = std::unordered_set<uint32_t>();
        auto  drop_table = table::drop;
        auto& drop       = drop_table[model->drop];
        for (auto& dsl : drop.dsl)
        {
            switch (dsl.header)
            {
            case fb::model::enum_value::DSL::item:
                auto params = fb::model::dsl::item(dsl.params);
                if (visit.contains(params.id))
                    continue;

                visit.insert(params.id);
                lua->pushinteger(i + 1);
                lua->pushobject(table::item[params.id]);
                lua_settable(L, -3);
                i++;
                break;
            }
        }
    }

    return 1;
}

int builtin::model::mob::builtin_exp(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto mob = lua->touserdata<fb::model::mob>(1);
    if (mob == nullptr)
        return 0;

    lua->pushinteger(static_cast<lua_Integer>(mob->exp));
    return 1;
}

int builtin::model::mob::builtin_idle(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto hooks = lua->env<script_hooks>(script_hooks::REGISTRY_KEY);
    if (hooks == nullptr)
        return luaL_error(L, "idle is only available in on_init");

    hooks->idles.push_back(script_hook{.chance = lua_tonumber(L, 2), .func = lua->tostring(3)});
    return 0;
}

int builtin::model::mob::builtin_damaged(lua_State* L)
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

int builtin::model::mob::builtin_die(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto hooks = lua->env<script_hooks>(script_hooks::REGISTRY_KEY);
    if (hooks == nullptr)
        return luaL_error(L, "die is only available in on_init");

    hooks->dies.push_back(lua->tostring(2));
    return 0;
}
