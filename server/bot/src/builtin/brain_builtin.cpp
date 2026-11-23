#include <fb/bot/brain/brain.h>
#include <fb/bot/builtin/brain.h>
#include <fb/bot/game_controller.h>
#include <fb/bot/integration/dialog_bot.h>
#include <fb/bot/integration/dialog_ext_bot.h>
#include <fb/bot/integration/lua_integration_protocol.h>
#include <fb/encoding.h>
#include <fb/game/inventory.h>
#include <fb/lua.h>
#include <algorithm>
#include <json/json.h>

#include <algorithm>
#include <array>
#include <deque>
#include <chrono>
#include <cmath>
#include <exception>
#include <filesystem>
#include <format>
#include <fstream>
#include <mutex>
#include <string>
#include <tuple>
#include <unordered_set>
#include <vector>

using namespace fb::bot;
using namespace std::chrono_literals;

namespace game_reqs = fb::protocol::game::request;
namespace game_resp = fb::protocol::game::response;

constexpr auto LOOT_TIMEOUT = 3s;

constexpr auto TREE_ROOT    = 1;
constexpr auto TREE_SNAP    = 2;
constexpr auto TREE_FACTS   = 3;
constexpr auto TREE_FRAMES  = 4;
constexpr auto TREE_PATH    = 5;
constexpr auto TREE_FRAME   = 6;
constexpr auto TREE_NODE    = 7;
constexpr auto TREE_WHEN    = lua_KContext{1};
constexpr auto TREE_ACT     = lua_KContext{2};
constexpr auto TREE_RUN     = lua_KContext{3};
constexpr auto TREE_MEASURE = lua_KContext{4};

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::bot::brain, "fb.bot.brain")
    {"state",    builtin::brain::builtin_state},
    {"states",   builtin::brain::builtin_states},
    {"progress", builtin::brain::builtin_progress},
    {"npc",      builtin::brain::builtin_npc},
    {"ally",     builtin::brain::builtin_ally},
    {"persona",  builtin::brain::builtin_persona},
    {"active",   builtin::brain::builtin_active},
    {"observe",  builtin::brain::builtin_observe},
    {"route",    builtin::brain::builtin_route},
    {"reach",    builtin::brain::builtin_reach},
    {"distances", builtin::brain::builtin_distances},
    {"warp_at",  builtin::brain::builtin_warp_at},
    {"lane",     builtin::brain::builtin_lane},
    {"untangle", builtin::brain::builtin_untangle},
    {"direct",   builtin::brain::builtin_direct},
    {"directed", builtin::brain::builtin_directed},
    {"present",  builtin::brain::builtin_present},
    {"presences", builtin::brain::builtin_presences},
    {"region",   builtin::brain::builtin_region},
    {"walk",     builtin::brain::builtin_walk},
    {"leaps",    builtin::brain::builtin_leaps},
    {"remember", builtin::brain::builtin_remember},
    {"npcs",     builtin::brain::builtin_npcs},
    {"talk",     builtin::brain::builtin_talk},
    {"death",    builtin::brain::builtin_death},
    {"bury",     builtin::brain::builtin_bury},
    {"inventory", builtin::brain::builtin_inventory},
    {"loot",     builtin::brain::builtin_loot},
    {"watch",    builtin::brain::builtin_watch},
    {"pick",     builtin::brain::builtin_pick},
    {"items",    builtin::brain::builtin_items},
    {"concern",  builtin::brain::builtin_concern},
    {"activities", builtin::brain::builtin_activities},
    {"failure",  builtin::brain::builtin_failure},
    {"expect",   builtin::brain::builtin_expect},
    {"trace",    builtin::brain::builtin_trace},
    {"grid",     builtin::brain::builtin_grid},
    {"steps",    builtin::brain::builtin_steps},
    {"worn",     builtin::brain::builtin_worn},
    {"item",     builtin::brain::builtin_item},
    {"reserve",  builtin::brain::builtin_reserve},
    {"release",  builtin::brain::builtin_release},
    {"reservations", builtin::brain::builtin_reservations},
    {"occupy",       builtin::brain::builtin_occupy},
    {"demand",       builtin::brain::builtin_demand},
    {"demands",      builtin::brain::builtin_demands},
    {"plan",         builtin::brain::builtin_plan},
    {"planned",      builtin::brain::builtin_planned},
    {"await_plan",   builtin::brain::builtin_await_plan},
    {"post",         builtin::brain::builtin_post},
    {"roster",       builtin::brain::builtin_roster},
    {"recall",   builtin::brain::builtin_recall},
    {"mobs",     builtin::brain::builtin_mobs},
    {"occupied", builtin::brain::builtin_occupied},
    {"native",     builtin::brain::builtin_native},
    {"cast",       builtin::brain::builtin_cast},
    {"face",       builtin::brain::builtin_face},
    {"aside",      builtin::brain::builtin_aside},
    {"habitats",   builtin::brain::builtin_habitats},
    {"spawns",   builtin::brain::builtin_spawns},
    {"engage",   builtin::brain::builtin_engage},
    {"stat",     builtin::brain::builtin_stat},
END_LUA_EXTENSION; // clang-format on

int builtin::brain::builtin_stat(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    bot->controller.container.stats.add(lua->tostring(3), lua_tonumber(L, 4), false);
    return 0;
}

int builtin::brain::builtin_tree(lua_State* L)
{
    lua_settop(L, TREE_FACTS);
    lua_newtable(L);
    lua_newtable(L);
    builtin::brain::tree_push(L, TREE_ROOT);
    return builtin::brain::tree_walk(L);
}

void builtin::brain::tree_push(lua_State* L, int node)
{
    node = lua_absindex(L, node);
    lua_createtable(L, 0, 2);
    lua_pushvalue(L, node);
    lua_setfield(L, -2, "node");
    lua_pushinteger(L, 1);
    lua_setfield(L, -2, "next");
    lua_rawseti(L, TREE_FRAMES, static_cast<lua_Integer>(lua_rawlen(L, TREE_FRAMES)) + 1);
    if (lua_getfield(L, node, "name") == LUA_TSTRING)
        lua_rawseti(L, TREE_PATH, static_cast<lua_Integer>(lua_rawlen(L, TREE_PATH)) + 1);
    else
        lua_pop(L, 1);
}

void builtin::brain::tree_pop(lua_State* L)
{
    auto depth = static_cast<lua_Integer>(lua_rawlen(L, TREE_FRAMES));
    lua_rawgeti(L, TREE_FRAMES, depth);
    lua_getfield(L, -1, "node");
    auto named = lua_getfield(L, -1, "name") == LUA_TSTRING;
    lua_pop(L, 3);
    lua_pushnil(L);
    lua_rawseti(L, TREE_FRAMES, depth);
    if (named)
    {
        lua_pushnil(L);
        lua_rawseti(L, TREE_PATH, static_cast<lua_Integer>(lua_rawlen(L, TREE_PATH)));
    }
}

int builtin::brain::tree_walk(lua_State* L)
{
    while (true)
    {
        lua_settop(L, TREE_PATH);
        auto depth = static_cast<lua_Integer>(lua_rawlen(L, TREE_FRAMES));
        if (depth == 0)
        {
            lua_pushnil(L);
            lua_pushvalue(L, TREE_PATH);
            return 2;
        }

        lua_rawgeti(L, TREE_FRAMES, depth);
        lua_getfield(L, TREE_FRAME, "node");
        lua_getfield(L, TREE_NODE, "kind");
        auto kind = std::string_view(lua_tostring(L, -1));
        lua_pop(L, 1);
        lua_getfield(L, TREE_FRAME, "next");
        auto next = lua_tointeger(L, -1);
        lua_pop(L, 1);

        if (kind == "select")
        {
            lua_getfield(L, TREE_NODE, "children");
            if (lua_rawgeti(L, -1, next) == LUA_TNIL)
            {
                builtin::brain::tree_pop(L);
            }
            else
            {
                lua_pushinteger(L, next + 1);
                lua_setfield(L, TREE_FRAME, "next");
                builtin::brain::tree_push(L, -1);
            }
        }
        else if (kind == "when" && next > 1)
        {
            builtin::brain::tree_pop(L);
        }
        else if (kind == "when")
        {
            lua_pushinteger(L, next + 1);
            lua_setfield(L, TREE_FRAME, "next");
            lua_getfield(L, TREE_NODE, "test");
            lua_pushvalue(L, TREE_SNAP);
            lua_pushvalue(L, TREE_FACTS);
            lua_callk(L, 2, 1, TREE_WHEN, builtin::brain::tree_resume);
            return builtin::brain::tree_resume(L, LUA_OK, TREE_WHEN);
        }
        else if (kind == "act")
        {
            lua_getfield(L, TREE_NODE, "run");
            lua_pushvalue(L, TREE_SNAP);
            lua_pushvalue(L, TREE_FACTS);
            lua_callk(L, 2, 1, TREE_ACT, builtin::brain::tree_resume);
            return builtin::brain::tree_resume(L, LUA_OK, TREE_ACT);
        }
        else if (kind == "pick")
        {
            lua_getfield(L, TREE_NODE, "children");
            if (lua_rawgeti(L, -1, next) == LUA_TNIL)
            {
                if (lua_getfield(L, TREE_FRAME, "best") != LUA_TNIL)
                {
                    lua_pushvalue(L, TREE_PATH);
                    return 2;
                }
                builtin::brain::tree_pop(L);
            }
            else
            {
                lua_pushinteger(L, next + 1);
                lua_setfield(L, TREE_FRAME, "next");
                lua_getfield(L, -1, "run");
                lua_pushvalue(L, TREE_SNAP);
                lua_pushvalue(L, TREE_FACTS);
                lua_callk(L, 2, 1, TREE_RUN, builtin::brain::tree_resume);
                return builtin::brain::tree_resume(L, LUA_OK, TREE_RUN);
            }
        }
        else
        {
            return luaL_error(L, "unknown tree node kind: %s", kind.data());
        }
    }
}

int builtin::brain::tree_resume(lua_State* L, int status, lua_KContext phase)
{
    if (phase == TREE_WHEN)
    {
        if (lua_toboolean(L, -1))
        {
            lua_getfield(L, TREE_NODE, "child");
            builtin::brain::tree_push(L, -1);
        }
        else
        {
            builtin::brain::tree_pop(L);
        }
    }
    else if (phase == TREE_ACT)
    {
        if (lua_isnil(L, -1) == false)
        {
            lua_pushvalue(L, TREE_PATH);
            return 2;
        }
        builtin::brain::tree_pop(L);
    }
    else if (phase == TREE_RUN)
    {
        if (lua_isnil(L, -1) == false)
        {
            auto result = lua_gettop(L);
            lua_pushvalue(L, result);
            lua_setfield(L, TREE_FRAME, "held");
            lua_getfield(L, TREE_NODE, "measure");
            lua_pushvalue(L, TREE_SNAP);
            lua_pushvalue(L, TREE_FACTS);
            lua_pushvalue(L, result);
            lua_callk(L, 3, 1, TREE_MEASURE, builtin::brain::tree_resume);
            return builtin::brain::tree_resume(L, LUA_OK, TREE_MEASURE);
        }
    }
    else if (phase == TREE_MEASURE)
    {
        if (lua_isnumber(L, -1))
        {
            auto worth = lua_tonumber(L, -1);
            lua_getfield(L, TREE_FRAME, "most");
            if (lua_isnil(L, -1) || worth > lua_tonumber(L, -1))
            {
                lua_pushnumber(L, worth);
                lua_setfield(L, TREE_FRAME, "most");
                lua_getfield(L, TREE_FRAME, "held");
                lua_setfield(L, TREE_FRAME, "best");
            }
        }
    }
    return builtin::brain::tree_walk(L);
}

int builtin::brain::builtin_clock(lua_State* L)
{
    lua_pushnumber(
        L,
        std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now().time_since_epoch()).count());
    return 1;
}

int builtin::brain::builtin_state(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return std::tuple{mind.transitions > 0 || mind.failures > 0,
                          mind.current.state,
                          mind.role,
                          mind.since,
                          mind.current.reason,
                          mind.failures};
    });
    if (found.has_value() == false || std::get<0>(found.value()) == false)
    {
        lua->pushnil();
        return 1;
    }

    auto& [decided, state, role, since, reason, failures] = found.value();
    lua->new_table();
    lua->pushstring("name");
    lua->pushstring(fb::bot::brain::name(state));
    lua->settable(-3);
    lua->pushstring("role");
    lua->pushstring(fb::bot::brain::name(role));
    lua->settable(-3);
    lua->pushstring("since");
    lua_pushnumber(L, fb::bot::brain::seconds(since));
    lua->settable(-3);
    lua->pushstring("reason");
    lua->pushstring(reason);
    lua->settable(-3);
    lua->pushstring("failures");
    lua->pushinteger(failures);
    lua->settable(-3);
    return 1;
}

int builtin::brain::builtin_states(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto since = lua->argc() >= 3 && lua_type(L, 3) == LUA_TNUMBER ? lua_tonumber(L, 3) : 0.0;
    auto found = brain->read(bot->id, [since](const fb::bot::brain::mind& mind) {
        auto result = std::vector<std::tuple<fb::bot::brain::STATE, std::string, uint8_t, std::string, double>>{};
        for (auto& transition : mind.history)
        {
            auto at = fb::bot::brain::seconds(transition.at);
            if (at >= since)
                result.emplace_back(transition.to.state,
                                    transition.to.task,
                                    transition.to.step,
                                    transition.to.reason,
                                    at);
        }
        return result;
    });
    auto index = 1;
    lua->new_table();
    for (auto& [state, task, step, reason, at] : found.value_or(decltype(found)::value_type{}))
    {
        lua->pushinteger(index++);
        lua->new_table();
        lua->pushstring("name");
        lua->pushstring(fb::bot::brain::name(state));
        lua->settable(-3);
        lua->pushstring("task");
        lua->pushstring(task);
        lua->settable(-3);
        lua->pushstring("step");
        lua->pushinteger(step);
        lua->settable(-3);
        lua->pushstring("reason");
        lua->pushstring(reason);
        lua->settable(-3);
        lua->pushstring("at");
        lua_pushnumber(L, at);
        lua->settable(-3);
        lua->settable(-3);
    }
    return 1;
}

int builtin::brain::builtin_progress(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return std::tuple{mind.transitions > 0, mind.current.task, mind.current.step};
    });
    if (found.has_value() == false || std::get<0>(found.value()) == false)
    {
        lua->pushnil();
        return 1;
    }

    auto& [decided, task, step] = found.value();
    lua->new_table();
    lua->pushstring("task");
    lua->pushstring(task);
    lua->settable(-3);
    lua->pushstring("step");
    lua->pushinteger(step);
    lua->settable(-3);
    return 1;
}

int builtin::brain::builtin_npc(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = fb::bot::brain::npc(*bot, lua->tostring(3));
    if (found.has_value() == false)
    {
        lua->pushnil();
        return 1;
    }

    lua->new_table();
    lua->pushstring("oid");
    lua->pushinteger(found->oid);
    lua->settable(-3);
    lua->pushstring("x");
    lua->pushinteger(found->position.x);
    lua->settable(-3);
    lua->pushstring("y");
    lua->pushinteger(found->position.y);
    lua->settable(-3);
    return 1;
}

int builtin::brain::builtin_ally(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto name = lua->tostring(3);
    for (auto& [_, entry] : bot->sight.entries())
    {
        if (entry.name != name)
            continue;

        lua->new_table();
        lua->pushstring("oid");
        lua->pushinteger(entry.oid);
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(entry.position.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(entry.position.y);
        lua->settable(-3);
        lua->pushstring("percent");
        lua->pushinteger(entry.percent);
        lua->settable(-3);
        return 1;
    }
    lua->pushnil();
    return 1;
}

int builtin::brain::builtin_persona(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return mind.traits.persona;
    });
    lua->new_table();
    for (auto& [key, value] : found.value_or(std::unordered_map<std::string, double>{}))
    {
        lua->pushstring(key);
        lua_pushnumber(L, value);
        lua->settable(-3);
    }
    return 1;
}

int builtin::brain::builtin_active(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    lua->pushboolean(brain->active(bot->id));
    return 1;
}

int builtin::brain::builtin_observe(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto seen  = fb::bot::brain::observe(*bot);
    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return std::tuple{mind.jumped, mind.paces, mind.casted, mind.swung};
    });
    auto [jumped, paces, casted, swung] =
        found.value_or(std::tuple{std::string{},
                                  std::unordered_map<std::string, fb::bot::brain::pace>{},
                                  std::optional<fb::bot::brain::clock::time_point>{},
                                  std::optional<fb::bot::brain::clock::time_point>{}});
    lua->new_table();
    lua->pushstring("level");
    lua->pushinteger(seen.level);
    lua->settable(-3);
    lua->pushstring("class");
    lua->pushstring(fb::model::enum_value::enum_tostring(seen.cls));
    lua->settable(-3);
    lua->pushstring("promotion");
    lua->pushinteger(seen.promotion);
    lua->settable(-3);
    lua->pushstring("ghost");
    lua->pushboolean(seen.ghost);
    lua->settable(-3);
    lua->pushstring("cloaked");
    lua->pushboolean(bot->state() == fb::model::enum_value::STATE::CLOACK ||
                     bot->state() == fb::model::enum_value::STATE::HALF_CLOACK ||
                     bot->state() == fb::model::enum_value::STATE::ADV_CLOACK);
    lua->settable(-3);
    lua->pushstring("riding");
    lua->pushboolean(bot->state() == fb::model::enum_value::STATE::RIDING);
    lua->settable(-3);
    auto map = fb::model::table::map->find(seen.map);
    lua->pushstring("no_spell");
    lua->pushboolean(map != nullptr && (static_cast<uint32_t>(map->option) &
                                        static_cast<uint32_t>(fb::model::enum_value::MAP_OPTION::DISABLE_SPELL)) != 0);
    lua->settable(-3);
    lua->pushstring("map");
    lua->pushinteger(seen.map);
    lua->settable(-3);
    lua->pushstring("nation");
    lua->pushinteger(seen.nation);
    lua->settable(-3);
    lua->pushstring("online");
    lua->pushboolean(bot->aborted() == false);
    lua->settable(-3);
    lua->pushstring("bag");
    lua->pushinteger(static_cast<lua_Integer>(bot->items().size()));
    lua->settable(-3);
    lua->pushstring("capacity");
    lua->pushinteger(fb::game::CONTAINER_CAPACITY);
    lua->settable(-3);
    lua->pushstring("dialog");
    lua->pushboolean(brain->talking(*bot));
    lua->settable(-3);
    lua->pushstring("group");
    lua->pushstring(bot->group_info());
    lua->settable(-3);
    lua->pushstring("grouping");
    lua->pushboolean(bot->group_option() != 0);
    lua->settable(-3);
    lua->pushstring("phydef");
    lua->pushinteger(bot->prowess().phydef);
    lua->settable(-3);
    lua->pushstring("dam");
    lua->pushinteger(bot->prowess().dam);
    lua->settable(-3);
    lua->pushstring("hit");
    lua->pushinteger(bot->prowess().hit);
    lua->settable(-3);
    lua->pushstring("prowess_buffs");
    lua->new_table();
    auto counted = lua_Integer{1};
    for (auto& name : bot->prowess().counted)
    {
        lua->pushstring(name);
        lua_rawseti(L, -2, counted++);
    }
    lua->settable(-3);
    if (jumped.empty() == false)
    {
        lua->pushstring("jumped");
        lua->pushstring(jumped);
        lua->settable(-3);
    }
    lua->pushstring("hp");
    lua->pushinteger(bot->hp());
    lua->settable(-3);
    lua->pushstring("max_hp");
    lua->pushinteger(bot->base_hp());
    lua->settable(-3);
    lua->pushstring("mp");
    lua->pushinteger(bot->mp());
    lua->settable(-3);
    lua->pushstring("max_mp");
    lua->pushinteger(bot->base_mp());
    lua->settable(-3);
    lua->pushstring("money");
    lua->pushinteger(bot->money());
    lua->settable(-3);
    lua->pushstring("exp");
    lua->pushinteger(bot->exp());
    lua->settable(-3);
    lua->pushstring("buffs");
    lua->new_table();
    auto buff = lua_Integer{1};
    for (auto& entry : bot->active_buffs())
    {
        lua->pushstring(entry.first);
        lua_rawseti(L, -2, buff++);
    }
    lua->settable(-3);
    lua->pushstring("buff_left");
    lua->new_table();
    for (auto& [name, ends] : bot->active_buffs())
    {
        auto left = std::chrono::duration_cast<std::chrono::milliseconds>(ends - std::chrono::steady_clock::now());
        lua->pushstring(name);
        lua->pushinteger(std::max<lua_Integer>(0, left.count()));
        lua->settable(-3);
    }
    lua->settable(-3);
    lua->pushstring("spells");
    lua->new_table();
    auto spell = lua_Integer{1};
    for (auto& [slot, learned] : bot->spells())
    {
        lua->new_table();
        lua->pushstring("slot");
        lua->pushinteger(slot);
        lua->settable(-3);
        lua->pushstring("name");
        lua->pushstring(learned.name);
        lua->settable(-3);
        lua_rawseti(L, -2, spell++);
    }
    lua->settable(-3);
    if (bot->struck() != std::chrono::steady_clock::time_point{})
    {
        lua->pushstring("struck");
        lua->pushinteger(
            std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - bot->struck())
                .count());
        lua->settable(-3);
    }
    for (auto [field, at] : {
             std::pair{"casted", &casted},
             std::pair{"swung",  &swung }
    })
    {
        if (at->has_value() == false)
            continue;

        lua->pushstring(field);
        lua->pushinteger(
            std::chrono::duration_cast<std::chrono::milliseconds>(fb::bot::brain::clock::now() - at->value()).count());
        lua->settable(-3);
    }
    lua->pushstring("now");
    lua->pushinteger(
        std::chrono::duration_cast<std::chrono::milliseconds>(fb::bot::brain::clock::now().time_since_epoch()).count());
    lua->settable(-3);
    lua->pushstring("pace");
    lua->new_table();
    for (auto& [action, pace] : paces)
    {
        lua->pushstring(action);
        lua->pushinteger(pace.total.count() / std::max<uint32_t>(pace.count, 1u));
        lua->settable(-3);
    }
    lua->settable(-3);
    return 1;
}

fb::bot::brain::destination builtin::brain::read_destination(lua_State* L, int index)
{
    auto lua    = fb::lua::get(L);
    auto result = fb::bot::brain::destination{};
    index       = lua_absindex(L, index);
    if (lua_istable(L, index) == false)
        return result;

    lua_getfield(L, index, "names");
    if (lua_istable(L, -1))
    {
        auto names = std::unordered_set<std::string>{};
        for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) == LUA_TSTRING; i++)
        {
            names.insert(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);

        auto maps = fb::model::table::map;
        for (auto& [id, model] : maps)
        {
            if (names.contains(model.name))
                result.maps.insert(static_cast<uint16_t>(id));
        }
    }
    lua_pop(L, 1);

    lua_getfield(L, index, "pace");
    if (lua_isnumber(L, -1))
        result.pace = std::chrono::milliseconds{lua_tointeger(L, -1)};
    lua_pop(L, 1);

    lua_getfield(L, index, "maps");
    if (lua_istable(L, -1))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) == LUA_TNUMBER; i++)
        {
            result.maps.insert(static_cast<uint16_t>(lua_tointeger(L, -1)));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }
    lua_pop(L, 1);

    lua_getfield(L, index, "map");
    if (lua_isinteger(L, -1))
    {
        result.maps.insert(static_cast<uint16_t>(lua_tointeger(L, -1)));
    }
    else if (lua_isstring(L, -1))
    {
        auto model = fb::model::table::map->name2map(lua->tostring(-1));
        if (model != nullptr)
            result.maps.insert(static_cast<uint16_t>(model->id));
    }
    lua_pop(L, 1);

    lua_getfield(L, index, "x");
    lua_getfield(L, index, "y");
    if (lua_isinteger(L, -2) && lua_isinteger(L, -1))
        result.at =
            atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
    lua_pop(L, 2);

    lua_getfield(L, index, "range");
    result.range = static_cast<uint16_t>(lua_tointeger(L, -1));
    lua_pop(L, 1);

    lua_getfield(L, index, "steps");
    result.steps = static_cast<uint16_t>(lua_tointeger(L, -1));
    lua_pop(L, 1);

    lua_getfield(L, index, "leeway");
    if (lua_isnumber(L, -1))
        result.leeway = static_cast<uint16_t>(std::min<lua_Integer>(lua_tointeger(L, -1), UINT16_MAX));

    lua_pop(L, 1);

    return result;
}

fb::bot::brain::detour builtin::brain::read_detour(lua_State* L, int index)
{
    auto lua    = fb::lua::get(L);
    auto result = fb::bot::brain::detour{};
    index       = lua_absindex(L, index);
    if (lua_istable(L, index) == false)
        return result;

    for (auto [field, keys] : {
             std::pair{"closed", &result.closed},
             std::pair{"avoid",  &result.avoid }
    })
    {
        lua_getfield(L, index, field);
        if (lua_istable(L, -1))
        {
            for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) == LUA_TTABLE; i++)
            {
                lua_getfield(L, -1, "map");
                lua_getfield(L, -2, "x");
                lua_getfield(L, -3, "y");
                keys->insert(atlas::gate(static_cast<uint16_t>(lua_tointeger(L, -3)),
                                         atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)),
                                                         static_cast<uint16_t>(lua_tointeger(L, -1)))));
                lua_pop(L, 4);
            }
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    for (auto [field, ids] : {
             std::pair{"perilous", &result.perilous},
             std::pair{"threats",  &result.threats },
             std::pair{"braved",   &result.braved  }
    })
    {
        lua_getfield(L, index, field);
        if (lua_istable(L, -1))
        {
            for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) != LUA_TNIL; i++)
            {
                ids->insert(static_cast<uint32_t>(lua_tointeger(L, -1)));
                lua_pop(L, 1);
            }
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    lua_getfield(L, index, "shunned");
    if (lua_istable(L, -1))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) != LUA_TNIL; i++)
        {
            result.shunned.insert(static_cast<uint16_t>(lua_tointeger(L, -1)));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }
    lua_pop(L, 1);

    lua_getfield(L, index, "jumps");
    if (lua_istable(L, -1))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) == LUA_TTABLE; i++)
        {
            auto jump = fb::bot::brain::jump{};
            lua_getfield(L, -1, "spell");
            if (lua_isstring(L, -1))
                jump.spell = lua->tostring(-1);
            lua_getfield(L, -2, "item");
            if (lua_isstring(L, -1))
                jump.item = lua->tostring(-1);
            lua_getfield(L, -3, "via");
            auto via          = lua_isstring(L, -1) ? lua->tostring(-1) : std::string{};
            jump.teleport.via = via == "CARDINAL" ? atlas::VIA::CARDINAL
                                : via == "REVIVE" ? atlas::VIA::REVIVE
                                : via == "RANDOM" ? atlas::VIA::RANDOM
                                                  : atlas::VIA::FIXED;
            lua_getfield(L, -4, "cost");
            jump.teleport.cost = static_cast<uint32_t>(lua_tointeger(L, -1));
            lua_pop(L, 4);

            lua_getfield(L, -1, "to");
            if (lua_istable(L, -1))
            {
                for (auto j = lua_Integer{1}; lua_rawgeti(L, -1, j) != LUA_TNIL; j++)
                {
                    auto model = lua_isinteger(L, -1)
                                     ? fb::model::table::map->find(static_cast<uint32_t>(lua_tointeger(L, -1)))
                                     : fb::model::table::map->name2map(lua->tostring(-1));
                    if (model != nullptr)
                        jump.teleport.to.push_back(static_cast<uint16_t>(model->id));
                    lua_pop(L, 1);
                }
                lua_pop(L, 1);
            }
            lua_pop(L, 1);

            lua_getfield(L, -1, "inputs");
            if (lua_istable(L, -1))
            {
                for (auto side :
                     {atlas::CARDINAL::EAST, atlas::CARDINAL::WEST, atlas::CARDINAL::SOUTH, atlas::CARDINAL::NORTH})
                {
                    lua_getfield(L, -1, fb::model::enum_value::enum_tostring(side));
                    if (lua_isstring(L, -1))
                        jump.inputs[side] = lua->tostring(-1);
                    lua_pop(L, 1);
                }
            }
            lua_pop(L, 1);

            result.jumps.push_back(std::move(jump));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }
    lua_pop(L, 1);

    if (lua_getfield(L, index, "leap"); lua_isinteger(L, -1))
        result.leap = static_cast<size_t>(lua_tointeger(L, -1) - 1);
    lua_pop(L, 1);

    if (lua_getfield(L, index, "side"); lua_isinteger(L, -1))
        result.side = static_cast<atlas::CARDINAL>(lua_tointeger(L, -1));
    lua_pop(L, 1);
    return result;
}

int builtin::brain::builtin_reach(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot    = lua->touserdata<fb::bot::game_bot>(2);
    auto detour = builtin::brain::read_detour(L, 3);
    auto origin = std::optional<std::pair<uint16_t, atlas::position>>{};
    auto level  = std::optional<uint8_t>{};
    if (lua_istable(L, 4))
    {
        lua_getfield(L, 4, "map");
        lua_getfield(L, 4, "x");
        lua_getfield(L, 4, "y");
        origin = std::pair{
            static_cast<uint16_t>(lua_tointeger(L, -3)),
            atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)))};
        lua_pop(L, 3);
        if (lua_getfield(L, 4, "level"); lua_isinteger(L, -1))
            level = static_cast<uint8_t>(lua_tointeger(L, -1));
        lua_pop(L, 1);
    }
    if (bot == nullptr && (origin.has_value() == false || level.has_value() == false))
        return 0;

    auto result = std::make_shared<std::unordered_set<uint16_t>>();
    auto push   = [lua, result]() -> int {
        lua->new_table();
        for (auto map : *result)
        {
            lua->pushinteger(map);
            lua->pushboolean(true);
            lua->settable(-3);
        }
        return 1;
    };
    if (bot == nullptr)
    {
        *result = atlas::get().reach(origin->first,
                                     origin->second,
                                     level.value(),
                                     detour.closed,
                                     detour.perilous,
                                     detour.shunned);
        return push();
    }

    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, detour, origin, level, result]() -> async::task<void> {
        auto map  = origin.has_value() ? origin->first : bot->map();
        auto here = origin.has_value() ? origin->second : atlas::position(bot->position());
        auto rank = level.has_value() ? level.value() : bot->level();
        if (bot == nullptr)
        {
            *result = atlas::get().reach(map, here, rank, detour.closed, detour.perilous, detour.shunned);
            co_return;
        }
        *result = co_await brain->offload<std::unordered_set<uint16_t>>(bot, [map, here, rank, detour]() {
            return atlas::get().reach(map, here, rank, detour.closed, detour.perilous, detour.shunned);
        });
    };
    builder.resume = [push]() -> async::task<int> {
        co_return push();
    };
    return builder.run();
}

int builtin::brain::builtin_distances(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot    = lua->touserdata<fb::bot::game_bot>(2);
    auto detour = builtin::brain::read_detour(L, 3);
    auto origin = std::optional<std::pair<uint16_t, atlas::position>>{};
    auto level  = std::optional<uint8_t>{};
    if (lua_istable(L, 4))
    {
        lua_getfield(L, 4, "map");
        lua_getfield(L, 4, "x");
        lua_getfield(L, 4, "y");
        origin = std::pair{
            static_cast<uint16_t>(lua_tointeger(L, -3)),
            atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)))};
        lua_pop(L, 3);
        if (lua_getfield(L, 4, "level"); lua_isinteger(L, -1))
            level = static_cast<uint8_t>(lua_tointeger(L, -1));
        lua_pop(L, 1);
    }
    if (bot == nullptr && (origin.has_value() == false || level.has_value() == false))
        return 0;

    auto teleports = std::vector<atlas::teleport>{};
    for (auto& jump : detour.jumps)
    {
        teleports.push_back(jump.teleport);
    }

    auto result = std::make_shared<std::unordered_map<uint16_t, uint32_t>>();
    auto push   = [lua, result]() -> int {
        lua->new_table();
        for (auto& [map, cost] : *result)
        {
            lua->pushinteger(map);
            lua->pushinteger(cost);
            lua->settable(-3);
        }
        return 1;
    };
    if (bot == nullptr)
    {
        *result = atlas::get().distances(origin->first,
                                         origin->second,
                                         level.value(),
                                         detour.closed,
                                         detour.perilous,
                                         detour.shunned,
                                         teleports);
        return push();
    }

    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, detour, origin, level, teleports, result]() -> async::task<void> {
        auto map  = origin.has_value() ? origin->first : bot->map();
        auto here = origin.has_value() ? origin->second : atlas::position(bot->position());
        auto rank = level.has_value() ? level.value() : bot->level();
        *result   = co_await brain->offload<std::unordered_map<uint16_t, uint32_t>>(
            bot,
            [map, here, rank, detour, teleports]() {
                return atlas::get()
                    .distances(map, here, rank, detour.closed, detour.perilous, detour.shunned, teleports);
            });
    };
    builder.resume = [push]() -> async::task<int> {
        co_return push();
    };
    return builder.run();
}

int builtin::brain::builtin_leaps(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot         = lua->touserdata<fb::bot::game_bot>(2);
    auto destination = builtin::brain::read_destination(L, 3);
    auto detour      = builtin::brain::read_detour(L, 4);
    auto result      = std::make_shared<atlas::leap_options>();
    lua_getfield(L, 5, "map");
    lua_getfield(L, 5, "x");
    lua_getfield(L, 5, "y");
    lua_getfield(L, 5, "level");
    auto map = static_cast<uint16_t>(lua_tointeger(L, -4));
    auto here =
        atlas::position(static_cast<uint16_t>(lua_tointeger(L, -3)), static_cast<uint16_t>(lua_tointeger(L, -2)));
    auto level = static_cast<uint8_t>(lua_tointeger(L, -1));
    lua_pop(L, 4);

    auto teleports = std::vector<atlas::teleport>{};
    for (auto& jump : detour.jumps)
    {
        teleports.push_back(jump.teleport);
    }

    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, map, here, level, destination, detour, teleports, result]() -> async::task<void> {
        if (bot == nullptr)
        {
            *result = atlas::get().leaps(map,
                                         here,
                                         destination.maps,
                                         destination.at,
                                         level,
                                         detour.closed,
                                         detour.perilous,
                                         detour.shunned,
                                         teleports);
            co_return;
        }
        *result =
            co_await brain->offload<atlas::leap_options>(bot, [map, here, level, &destination, &detour, &teleports]() {
                return atlas::get().leaps(map,
                                          here,
                                          destination.maps,
                                          destination.at,
                                          level,
                                          detour.closed,
                                          detour.perilous,
                                          detour.shunned,
                                          teleports);
            });
    };
    builder.resume = [lua, result]() -> async::task<int> {
        lua->new_table();
        if (result->walk.has_value())
        {
            lua->pushstring("walk");
            lua->pushinteger(result->walk.value());
            lua->settable(-3);
        }
        lua->pushstring("options");
        lua->new_table();
        auto index = lua_Integer{1};
        for (auto& option : result->options)
        {
            lua->new_table();
            lua->pushstring("index");
            lua->pushinteger(static_cast<lua_Integer>(option.index) + 1);
            lua->settable(-3);
            lua->pushstring("side");
            lua->pushinteger(static_cast<lua_Integer>(option.side));
            lua->settable(-3);
            lua->pushstring("dest");
            lua->pushinteger(option.dest);
            lua->settable(-3);
            lua->pushstring("cost");
            lua->pushinteger(option.cost);
            lua->settable(-3);
            lua->pushstring("x");
            lua->pushinteger(option.landing.x);
            lua->settable(-3);
            lua->pushstring("y");
            lua->pushinteger(option.landing.y);
            lua->settable(-3);
            lua_rawseti(static_cast<lua_State*>(*lua), -2, index++);
        }
        lua->settable(-3);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_route(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot         = lua->touserdata<fb::bot::game_bot>(2);
    auto destination = builtin::brain::read_destination(L, 3);
    auto detour      = builtin::brain::read_detour(L, 4);
    auto result      = std::make_shared<std::optional<atlas::plan>>();
    auto origin      = std::optional<std::pair<uint16_t, atlas::position>>{};
    auto level       = std::optional<uint8_t>{};
    if (lua_istable(L, 5))
    {
        lua_getfield(L, 5, "map");
        lua_getfield(L, 5, "x");
        lua_getfield(L, 5, "y");
        origin = std::pair{
            static_cast<uint16_t>(lua_tointeger(L, -3)),
            atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)))};
        lua_pop(L, 3);
        if (lua_getfield(L, 5, "level"); lua_isinteger(L, -1))
            level = static_cast<uint8_t>(lua_tointeger(L, -1));
        lua_pop(L, 1);
    }
    if (bot == nullptr && (origin.has_value() == false || level.has_value() == false))
        return 0;

    auto push = [lua, result]() -> int {
        if (result->has_value() == false)
        {
            lua->pushnil();
            return 1;
        }

        lua->new_table();
        lua->pushstring("dest");
        lua->pushinteger(result->value().dest);
        lua->settable(-3);
        lua->pushstring("cost");
        lua->pushinteger(result->value().cost);
        lua->settable(-3);
        lua->pushstring("hops");
        lua->pushinteger(static_cast<lua_Integer>(result->value().hops.size()));
        lua->settable(-3);
        lua->pushstring("path");
        lua->new_table();
        auto index = lua_Integer{1};
        for (auto& hop : result->value().hops)
        {
            lua->new_table();
            lua->pushstring("map");
            lua->pushinteger(hop.map);
            lua->settable(-3);
            lua->pushstring("x");
            lua->pushinteger(hop.before.x);
            lua->settable(-3);
            lua->pushstring("y");
            lua->pushinteger(hop.before.y);
            lua->settable(-3);
            lua->pushstring("dest");
            lua->pushinteger(hop.dest);
            lua->settable(-3);
            lua->pushstring("ax");
            lua->pushinteger(hop.after.x);
            lua->settable(-3);
            lua->pushstring("ay");
            lua->pushinteger(hop.after.y);
            lua->settable(-3);
            lua->pushstring("world");
            lua->pushboolean(hop.world != atlas::NO_WORLD);
            lua->settable(-3);
            lua_rawseti(static_cast<lua_State*>(*lua), -2, index++);
        }
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(result->value().arrival.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(result->value().arrival.y);
        lua->settable(-3);
        return 1;
    };
    if (bot == nullptr)
    {
        *result = atlas::get().route(origin->first,
                                     origin->second,
                                     destination.maps,
                                     level.value(),
                                     detour.closed,
                                     detour.perilous,
                                     detour.shunned);
        return push();
    }

    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, destination, detour, origin, level, result]() -> async::task<void> {
        auto map  = origin.has_value() ? origin->first : bot->map();
        auto here = origin.has_value() ? origin->second : atlas::position(bot->position());
        auto rank = level.has_value() ? level.value() : bot->level();
        if (bot == nullptr)
        {
            *result =
                atlas::get().route(map, here, destination.maps, rank, detour.closed, detour.perilous, detour.shunned);
            co_return;
        }
        *result = co_await brain->offload<std::optional<atlas::plan>>(bot, [map, here, destination, rank, detour]() {
            return atlas::get()
                .route(map, here, destination.maps, rank, detour.closed, detour.perilous, detour.shunned);
        });
    };
    builder.resume = [push]() -> async::task<int> {
        co_return push();
    };
    return builder.run();
}

int builtin::brain::builtin_remember(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto key   = std::string(lua_tostring(L, 3));
    auto value = lua_isnoneornil(L, 4) ? std::optional<fb::lua::value>{} : fb::lua::value::copy_data(L, 4);
    brain->remember(bot->id, key, value);
    return 0;
}

int builtin::brain::builtin_npcs(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto names = std::unordered_set<std::string>{};
    if (lua_istable(L, 3))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TSTRING; i++)
        {
            names.insert(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    auto index = lua_Integer{1};
    lua->new_table();
    for (auto& dweller : atlas::get().dwellers(names))
    {
        lua->new_table();
        lua->pushstring("name");
        lua->pushstring(dweller.name);
        lua->settable(-3);
        lua->pushstring("map");
        lua->pushinteger(dweller.map);
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(dweller.at.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(dweller.at.y);
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_talk(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto opening = lua_isnil(L, 3) ? std::shared_ptr<fb::protocol::header>{}
                                   : fb::bot::integration::lua_protocol::to_request(L, 3, bot->client_version());

    auto answers = std::vector<fb::bot::brain::answer>{};
    if (lua_istable(L, 4))
    {
        for (auto index = lua_Integer{1}; lua_rawgeti(L, 4, index) != LUA_TNIL; index++)
        {
            auto chosen = fb::bot::brain::answer{};
            if (lua_type(L, -1) == LUA_TSTRING)
                chosen.name = lua->tostring(-1);
            else
                chosen.index = static_cast<uint16_t>(lua_tointeger(L, -1));
            answers.push_back(chosen);
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    auto result   = std::make_shared<fb::bot::brain::event>();
    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, opening, answers, result]() -> async::task<void> {
        brain->act(bot->id, "talk");
        *result = co_await brain->talk(bot, opening, answers);
    };
    builder.resume = [lua, result]() -> async::task<int> {
        lua->pushstring(result->type);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_death(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return mind.died;
    });
    if (found.has_value() == false || found->has_value() == false)
    {
        lua->pushnil();
        return 1;
    }

    auto& died     = found->value();
    auto  age      = std::chrono::duration<double>(fb::bot::brain::clock::now() - died.when).count();
    auto  lifetime = std::chrono::duration<double>(
                        static_cast<std::chrono::microseconds>(fb::model::const_value::time::GROUND_ITEM) +
                        static_cast<std::chrono::microseconds>(fb::model::const_value::death_penalty::warmth_time))
                        .count();
    lua->new_table();
    lua->pushstring("map");
    lua->pushinteger(died.map);
    lua->settable(-3);
    lua->pushstring("x");
    lua->pushinteger(died.at.x);
    lua->settable(-3);
    lua->pushstring("y");
    lua->pushinteger(died.at.y);
    lua->settable(-3);
    lua->pushstring("age");
    lua_pushnumber(L, age);
    lua->settable(-3);
    lua->pushstring("left");
    lua_pushnumber(L, lifetime - age);
    lua->settable(-3);
    lua->pushstring("money");
    lua->pushinteger(died.money);
    lua->settable(-3);
    lua->pushstring("items");
    lua->new_table();
    for (auto& [name, count] : died.items)
    {
        lua->pushstring(name);
        lua->pushinteger(count);
        lua->settable(-3);
    }
    lua->settable(-3);
    return 1;
}

int builtin::brain::builtin_bury(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    brain->bury(*bot, lua_isstring(L, 3) ? lua->tostring(3) : std::string{});
    return 0;
}

int builtin::brain::builtin_inventory(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto models = fb::model::table::item;
    auto index  = lua_Integer{1};
    lua->new_table();
    for (auto& [slot, item] : bot->items())
    {
        auto name  = item.name;
        auto count = static_cast<uint32_t>(item.count);
        auto open  = name.find('[');
        auto close = open != std::string::npos ? name.find(']', open) : std::string::npos;
        if (open != std::string::npos && close != std::string::npos)
        {
            count = static_cast<uint32_t>(std::strtoul(name.c_str() + open + 1, nullptr, 10));
            name  = name.substr(0, open);
            while (name.empty() == false && name.back() == ' ')
            {
                name.pop_back();
            }
        }
        auto suffix = std::format(" {}개", count);
        if (name.size() > suffix.size() && name.ends_with(suffix))
            name.resize(name.size() - suffix.size());
        auto model = models->name2item(name);
        lua->new_table();
        lua->pushstring("slot");
        lua->pushinteger(slot);
        lua->settable(-3);
        lua->pushstring("name");
        lua->pushstring(name);
        lua->settable(-3);
        lua->pushstring("count");
        lua->pushinteger(count);
        lua->settable(-3);
        lua->pushstring("type");
        lua->pushstring(model != nullptr ? fb::model::enum_value::enum_tostring(model->type) : "");
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_loot(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto picked   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder();
    builder.yield = [bot, picked]() -> async::task<void> {
        try
        {
            constexpr auto ITEM    = game_resp::item_update<fb::protocol::CLIENT_VERSION::v550>::opcode;
            constexpr auto MESSAGE = game_resp::message::opcode;
            auto           money   = bot->money();
            auto           refusal =
                std::unordered_set<std::string>{fb::model::const_value::string::MESSAGE_ITEM_FULL,
                                                fb::model::const_value::string::MESSAGE_ITEM_DEATH_PENALTY_WARMTH};
            constexpr auto SYNCED = game_resp::internal_info<fb::protocol::CLIENT_VERSION::v550>::opcode;
            bot->send(*bot->make<game_reqs::loot>(true));
            auto answer = co_await bot->first_of(
                {ITEM, game_resp::update<fb::protocol::CLIENT_VERSION::v550>::opcode, MESSAGE, SYNCED},
                bot->make<game_reqs::self_info>().get(),
                [bot, money, refusal](uint8_t opcode, const fb::protocol::header& header) {
                    if (opcode == MESSAGE)
                        return refusal.contains(static_cast<const game_resp::message&>(header).text);
                    else
                        return opcode == game_resp::internal_info<fb::protocol::CLIENT_VERSION::v550>::opcode ||
                               opcode == ITEM || bot->money() != money;
                },
                LOOT_TIMEOUT);
            *picked = answer.first != MESSAGE && answer.first != SYNCED;
        }
        catch (const std::exception&)
        { }
    };
    builder.resume = [lua, picked]() -> async::task<int> {
        lua->pushboolean(*picked);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_watch(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto oid      = static_cast<uint32_t>(lua_tointeger(L, 3));
    auto timeout  = std::chrono::milliseconds(static_cast<int64_t>(std::ceil(lua_tonumber(L, 4))));
    auto changed  = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, oid, timeout, changed]() -> async::task<void> {
        try
        {
            std::ignore = co_await bot->first_of(
                {game_resp::move::opcode, game_resp::hide::opcode, game_resp::die::opcode},
                nullptr,
                [oid](uint8_t opcode, const fb::protocol::header& header) {
                    if (opcode == game_resp::move::opcode)
                        return static_cast<const game_resp::move&>(header).id == oid;
                    else if (opcode == game_resp::hide::opcode)
                        return static_cast<const game_resp::hide&>(header).oid == oid;
                    else
                        return static_cast<const game_resp::die&>(header).oid == oid;
                },
                timeout);
            *changed = true;
        }
        catch (const std::exception&)
        { }
        brain->progress(bot->id);
    };
    builder.resume = [lua, changed]() -> async::task<int> {
        lua->pushboolean(*changed);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_activities(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return mind.activities;
    });
    auto index = lua_Integer{1};
    lua->new_table();
    for (auto& activity : found.value_or(std::vector<std::string>{}))
    {
        lua->pushstring(activity);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_failure(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto task  = std::string(lua_tostring(L, 3));
    auto found = brain->read(bot->id, [&task](const fb::bot::brain::mind& mind) {
        auto record = mind.records.find(task);
        return record != mind.records.end() ? std::make_optional(record->second) : std::nullopt;
    });
    if (found.has_value() == false || found->has_value() == false)
    {
        lua->pushnil();
        return 1;
    }

    auto& entry = found->value();
    lua->new_table();
    lua->pushstring("failures");
    lua->pushinteger(entry.failures);
    lua->settable(-3);
    lua->pushstring("reason");
    lua->pushstring(entry.reason);
    lua->settable(-3);
    lua->pushstring("age");
    lua->pushinteger(
        std::chrono::duration_cast<std::chrono::milliseconds>(fb::bot::brain::clock::now() - entry.at).count());
    lua->settable(-3);
    lua->pushstring("duration");
    lua->pushinteger(entry.duration.count());
    lua->settable(-3);
    lua->pushstring("map");
    lua->pushinteger(entry.map);
    lua->settable(-3);
    lua->pushstring("level");
    lua->pushinteger(entry.level);
    lua->settable(-3);
    return 1;
}

std::string builtin::brain::text(std::string_view value)
{
    auto index = size_t(0);
    while (index < value.size())
    {
        auto lead   = static_cast<unsigned char>(value[index]);
        auto length = lead < 0x80 ? 1 : (lead >> 5) == 0x6 ? 2 : (lead >> 4) == 0xE ? 3 : (lead >> 3) == 0x1E ? 4 : 0;
        if (length == 0 || index + length > value.size())
            return fb::utf8(value);

        for (auto next = index + 1; next < index + length; next++)
        {
            if ((static_cast<unsigned char>(value[next]) >> 6) != 0x2)
                return fb::utf8(value);
        }

        index += length;
    }

    return std::string(value);
}

Json::Value builtin::brain::traced(lua_State* L, int index, int depth)
{
    index = lua_absindex(L, index);
    if (depth > 12)
        return Json::Value();
    switch (lua_type(L, index))
    {
    case LUA_TBOOLEAN:
        return Json::Value(lua_toboolean(L, index) != 0);
    case LUA_TNUMBER:
        if (lua_isinteger(L, index))
            return Json::Value(static_cast<Json::Int64>(lua_tointeger(L, index)));
        return Json::Value(lua_tonumber(L, index));
    case LUA_TSTRING:
    {
        auto size  = size_t(0);
        auto value = lua_tolstring(L, index, &size);
        return Json::Value(builtin::brain::text(std::string_view(value, size)));
    }
    case LUA_TTABLE:
    {
        auto length = lua_rawlen(L, index);
        auto count  = size_t(0);
        lua_pushnil(L);
        while (lua_next(L, index) != 0)
        {
            count++;
            lua_pop(L, 1);
        }
        if (length > 0 && length == count)
        {
            auto result = Json::Value(Json::arrayValue);
            for (auto position = lua_Integer(1); position <= static_cast<lua_Integer>(length); position++)
            {
                lua_rawgeti(L, index, position);
                result.append(builtin::brain::traced(L, -1, depth + 1));
                lua_pop(L, 1);
            }
            return result;
        }
        auto result = Json::Value(Json::objectValue);
        lua_pushnil(L);
        while (lua_next(L, index) != 0)
        {
            lua_pushvalue(L, -2);
            auto key = std::string(lua_tostring(L, -1));
            lua_pop(L, 1);
            result[builtin::brain::text(key)] = builtin::brain::traced(L, -1, depth + 1);
            lua_pop(L, 1);
        }
        return result;
    }
    default:
        return Json::Value();
    }
}

int builtin::brain::builtin_trace(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr || lua_istable(L, 3) == false)
        return 0;

    auto entry   = builtin::brain::traced(L, 3, 0);
    entry["bot"] = builtin::brain::text(bot->name());
    entry["t"]   = std::format("{:%Y-%m-%dT%H:%M:%S}",
                             std::chrono::floor<std::chrono::milliseconds>(std::chrono::system_clock::now()));

    auto writer           = Json::StreamWriterBuilder();
    writer["indentation"] = "";
    writer["emitUTF8"]    = true;
    auto        line      = Json::writeString(writer, entry);
    static auto mutex     = std::mutex();
    static auto file      = std::ofstream();
    auto        guard     = std::lock_guard(mutex);
    if (file.is_open() == false)
    {
        std::filesystem::create_directories("logs/brain");
        file.open(std::format("logs/brain/{}.jsonl", std::chrono::system_clock::now().time_since_epoch().count()),
                  std::ios::app | std::ios::binary);
    }
    file << line << std::endl;
    return 0;
}

int builtin::brain::builtin_expect(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    brain->expect(bot->id, std::chrono::milliseconds(lua_tointeger(L, 3)));
    return 0;
}

int builtin::brain::builtin_warp_at(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = static_cast<uint16_t>(lua_tointeger(L, 2));
    auto at  = atlas::position(static_cast<uint16_t>(lua_tointeger(L, 3)), static_cast<uint16_t>(lua_tointeger(L, 4)));
    lua_pushboolean(L, atlas::get().warp_at(map, at));
    return 1;
}

int builtin::brain::builtin_lane(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = static_cast<uint16_t>(lua_tointeger(L, 2));
    auto at  = atlas::position(static_cast<uint16_t>(lua_tointeger(L, 3)), static_cast<uint16_t>(lua_tointeger(L, 4)));
    lua_pushboolean(L, atlas::get().lane(map, at));
    return 1;
}

int builtin::brain::builtin_region(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto grid = atlas::get().find_grid(static_cast<uint16_t>(lua_tointeger(L, 2)));
    auto at   = atlas::position(static_cast<uint16_t>(lua_tointeger(L, 3)), static_cast<uint16_t>(lua_tointeger(L, 4)));
    lua_pushinteger(L, grid != nullptr ? grid->region(at) : 0);
    return 1;
}

int builtin::brain::builtin_worn(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    using ITEM_TYPE = fb::model::enum_value::ITEM_TYPE;
    struct slot
    {
        ITEM_TYPE type;
        bool      dress;
        uint16_t  value;
        uint8_t   color;
    };

    auto slots = std::vector<slot>{
        {ITEM_TYPE::WEAPON, true, bot->weapon_dress(), bot->weapon_color()},
        {ITEM_TYPE::ARMOR,  true, bot->armor_dress(),  bot->armor_color() },
        {ITEM_TYPE::SHIELD, true, bot->shield_dress(), bot->shield_color()},
    };
    auto accessories =
        std::array{ITEM_TYPE::HELMET, ITEM_TYPE::RING, ITEM_TYPE::RING, ITEM_TYPE::AUXILIARY, ITEM_TYPE::AUXILIARY};
    for (auto i = size_t{0}; i < bot->accessories().size() && i < accessories.size(); i++)
    {
        auto& [look, color] = bot->accessories().at(i);
        slots.push_back(slot{accessories.at(i), false, look, color});
    }

    auto models = fb::model::table::item;
    auto index  = lua_Integer{1};
    lua->new_table();
    for (auto& entry : slots)
    {
        lua->new_table();
        lua->pushstring("type");
        lua->pushstring(fb::model::enum_value::enum_tostring(entry.type));
        lua->settable(-3);
        lua->pushstring("names");
        lua->new_table();
        auto name  = lua_Integer{1};
        auto empty = entry.dress ? entry.value == 0 : entry.value == 0xFFFF;
        for (auto& [_, model] : models)
        {
            auto equipment = dynamic_cast<const fb::model::equipment*>(&model);
            if (empty || equipment == nullptr || model.type != entry.type)
                continue;

            auto matched = entry.dress ? equipment->dress == entry.value && model.color == entry.color
                                       : model.look == entry.value && model.color == entry.color;
            if (matched == false)
                continue;

            lua->pushstring(model.name);
            lua_rawseti(L, -2, name++);
        }
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_item(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto model = fb::model::table::item->name2item(lua->tostring(2));
    if (model == nullptr)
    {
        lua->pushnil();
        return 1;
    }

    lua->new_table();
    lua->pushstring("type");
    lua->pushstring(fb::model::enum_value::enum_tostring(model->type));
    lua->settable(-3);
    lua->pushstring("price");
    lua->pushinteger(model->price);
    lua->settable(-3);
    auto equipment = dynamic_cast<const fb::model::equipment*>(model);
    if (equipment != nullptr)
    {
        lua->pushstring("defense");
        lua->pushinteger(equipment->defensive_physical);
        lua->settable(-3);
        lua->pushstring("hp");
        lua->pushinteger(equipment->base_hp);
        lua->settable(-3);
        lua->pushstring("hit");
        lua->pushinteger(equipment->hit);
        lua->settable(-3);
        lua->pushstring("bonus");
        lua->pushinteger(equipment->damage);
        lua->settable(-3);
    }
    auto weapon = dynamic_cast<const fb::model::weapon*>(model);
    if (weapon != nullptr)
    {
        lua->pushstring("dress");
        lua->pushinteger(weapon->dress);
        lua->settable(-3);
        lua->pushstring("sound");
        lua->pushinteger(weapon->sound);
        lua->settable(-3);
        lua->pushstring("damage");
        lua_pushnumber(L, (weapon->damage_small.min + weapon->damage_small.max) / 2.0);
        lua->settable(-3);
        lua->pushstring("small");
        lua->new_table();
        lua->pushstring("min");
        lua->pushinteger(weapon->damage_small.min);
        lua->settable(-3);
        lua->pushstring("max");
        lua->pushinteger(weapon->damage_small.max);
        lua->settable(-3);
        lua->settable(-3);
        lua->pushstring("large");
        lua->new_table();
        lua->pushstring("min");
        lua->pushinteger(weapon->damage_large.min);
        lua->settable(-3);
        lua->pushstring("max");
        lua->pushinteger(weapon->damage_large.max);
        lua->settable(-3);
        lua->settable(-3);
    }
    return 1;
}

int builtin::brain::builtin_concern(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto value = fb::bot::brain::concern{};
    if (lua_istable(L, 3))
    {
        lua_getfield(L, 3, "attacks");
        if (lua_istable(L, -1))
        {
            lua_pushnil(L);
            while (lua_next(L, -2) != 0)
            {
                if (lua_type(L, -2) == LUA_TSTRING && lua_toboolean(L, -1))
                    value.attacks.insert(lua_tostring(L, -2));
                lua_pop(L, 1);
            }
        }
        lua_pop(L, 1);

        lua_getfield(L, 3, "crew");
        if (lua_istable(L, -1))
        {
            lua_pushnil(L);
            while (lua_next(L, -2) != 0)
            {
                if (lua_type(L, -2) == LUA_TSTRING && lua_isnumber(L, -1))
                    value.crew.insert_or_assign(
                        lua->tostring(-2),
                        static_cast<uint8_t>(std::clamp<lua_Integer>(lua_tointeger(L, -1), 0, 100)));
                else if (lua_type(L, -2) == LUA_TSTRING && lua_toboolean(L, -1))
                    value.crew.insert_or_assign(lua->tostring(-2), uint8_t{100});
                lua_pop(L, 1);
            }
        }
        lua_pop(L, 1);

        lua_getfield(L, 3, "hp");
        value.hp = static_cast<uint32_t>(lua_tointeger(L, -1));
        lua_pop(L, 1);
    }
    brain->watch(bot->id, value);
    return 0;
}

int builtin::brain::builtin_items(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto models = fb::model::table::item;
    auto index  = lua_Integer{1};
    lua->new_table();
    for (auto& [oid, entry] : bot->sight.entries())
    {
        if (entry.look < fb::bot::game_bot::sight::ITEM_LOOK)
            continue;

        lua->new_table();
        lua->pushstring("oid");
        lua->pushinteger(oid);
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(entry.position.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(entry.position.y);
        lua->settable(-3);
        lua->pushstring("names");
        lua->new_table();
        auto name = lua_Integer{1};
        for (auto& [_, model] : models)
        {
            if (model.look != entry.look || model.color != entry.color)
                continue;

            lua->pushstring(model.name);
            lua_rawseti(L, -2, name++);
        }
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_pick(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto weights = std::vector<std::pair<std::string, double>>{};
    if (lua_istable(L, 3))
    {
        lua_pushnil(L);
        while (lua_next(L, 3) != 0)
        {
            if (lua_type(L, -2) == LUA_TSTRING && lua_type(L, -1) == LUA_TNUMBER)
                weights.emplace_back(lua_tostring(L, -2), lua_tonumber(L, -1));
            lua_pop(L, 1);
        }
    }
    std::sort(weights.begin(), weights.end());

    auto picked = brain->pick(bot->id, weights);
    if (picked.has_value())
        lua_pushstring(L, picked->c_str());
    else
        lua->pushnil();
    return 1;
}

int builtin::brain::builtin_reserve(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::brain::reserve(bot->name(), lua_tostring(L, 3));
    return 0;
}

int builtin::brain::builtin_release(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::brain::release(bot->name());
    return 0;
}

int builtin::brain::builtin_reservations(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    lua->new_table();
    for (auto& [value, count] : fb::bot::brain::reservations(bot->name()))
    {
        lua_pushstring(L, value.c_str());
        lua->pushinteger(count);
        lua->settable(-3);
    }
    return 1;
}

int builtin::brain::builtin_occupy(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::brain::occupy(bot->name(), static_cast<uint16_t>(lua_tointeger(L, 3)), lua_tonumber(L, 4));
    return 0;
}

int builtin::brain::builtin_post(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::brain::post(bot->name(), bot->map(), fb::lua::value::copy_data(L, 3));
    return 0;
}

int builtin::brain::builtin_roster(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    lua->new_table();
    auto index = lua_Integer{1};
    for (auto& [name, entry] : fb::bot::brain::roster(bot->name()))
    {
        lua->new_table();
        lua->pushstring("name");
        lua->pushstring(name);
        lua->settable(-3);
        lua->pushstring("map");
        lua->pushinteger(entry.map);
        lua->settable(-3);
        lua->pushstring("profile");
        entry.profile.push(*lua);
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_untangle(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr || lua_istable(L, 4) == false)
        return 0;

    auto map    = static_cast<uint16_t>(lua_tointeger(L, 3));
    auto limit  = static_cast<uint32_t>(lua_isinteger(L, 6) ? lua_tointeger(L, 6) : 0);
    auto movers = std::vector<atlas::mover>{};
    auto count  = lua_rawlen(L, 4);
    for (auto index = lua_Integer{1}; index <= static_cast<lua_Integer>(count); index++)
    {
        lua_rawgeti(L, 4, index);
        auto mover = atlas::mover{};
        lua_getfield(L, -1, "x");
        lua_getfield(L, -2, "y");
        mover.start =
            atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
        lua_pop(L, 2);
        lua_getfield(L, -1, "gx");
        lua_getfield(L, -2, "gy");
        if (lua_isinteger(L, -2) && lua_isinteger(L, -1))
            mover.goal = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)),
                                         static_cast<uint16_t>(lua_tointeger(L, -1)));
        lua_pop(L, 2);
        lua_getfield(L, -1, "range");
        mover.range = static_cast<uint16_t>(lua_isinteger(L, -1) ? lua_tointeger(L, -1) : 0);
        lua_pop(L, 1);
        lua_getfield(L, -1, "priority");
        mover.priority = lua_isnumber(L, -1) ? lua_tonumber(L, -1) : 0.0;
        lua_pop(L, 2);
        movers.push_back(mover);
    }

    auto blocked = std::unordered_set<uint32_t>{};
    if (lua_istable(L, 5))
    {
        auto size = lua_rawlen(L, 5);
        for (auto index = lua_Integer{1}; index <= static_cast<lua_Integer>(size); index++)
        {
            lua_rawgeti(L, 5, index);
            lua_getfield(L, -1, "x");
            lua_getfield(L, -2, "y");
            blocked.insert((static_cast<uint32_t>(lua_tointeger(L, -1)) << 16) |
                           static_cast<uint32_t>(lua_tointeger(L, -2)));
            lua_pop(L, 3);
        }
    }

    auto paths = atlas::get().untangle(map, movers, blocked, limit);
    if (paths.has_value() == false)
    {
        lua_pushnil(L);
        return 1;
    }

    lua->new_table();
    for (auto index = size_t{0}; index < paths->size(); index++)
    {
        lua->new_table();
        auto& path = paths->at(index);
        for (auto step = size_t{0}; step < path.size(); step++)
        {
            lua->new_table();
            lua->pushstring("x");
            lua->pushinteger(path[step].x);
            lua->settable(-3);
            lua->pushstring("y");
            lua->pushinteger(path[step].y);
            lua->settable(-3);
            lua_rawseti(L, -2, static_cast<lua_Integer>(step + 1));
        }
        lua_rawseti(L, -2, static_cast<lua_Integer>(index + 1));
    }
    return 1;
}

int builtin::brain::builtin_direct(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto name = lua->tostring(2);
    if (lua_istable(L, 3) == false)
    {
        fb::bot::brain::direct(name, std::nullopt);
        return 0;
    }

    auto moves = fb::bot::brain::direction{};
    lua_getfield(L, 3, "id");
    moves.id = lua_isstring(L, -1) ? lua->tostring(-1) : std::string{};
    lua_pop(L, 1);
    lua_getfield(L, 3, "map");
    moves.map = static_cast<uint16_t>(lua_tointeger(L, -1));
    lua_pop(L, 1);
    lua_getfield(L, 3, "done");
    moves.done = static_cast<uint32_t>(lua_isinteger(L, -1) ? lua_tointeger(L, -1) : 1);
    lua_pop(L, 1);
    lua_getfield(L, 3, "made");
    moves.made = static_cast<uint64_t>(lua_isinteger(L, -1) ? lua_tointeger(L, -1) : 0);
    lua_pop(L, 1);
    lua_getfield(L, 3, "members");
    if (lua_istable(L, -1))
    {
        auto count = lua_rawlen(L, -1);
        for (auto index = lua_Integer{1}; index <= static_cast<lua_Integer>(count); index++)
        {
            lua_rawgeti(L, -1, index);
            moves.members.push_back(lua->tostring(-1));
            lua_pop(L, 1);
        }
    }
    lua_pop(L, 1);
    lua_getfield(L, 3, "steps");
    if (lua_istable(L, -1))
    {
        auto count = lua_rawlen(L, -1);
        for (auto index = lua_Integer{1}; index <= static_cast<lua_Integer>(count); index++)
        {
            lua_rawgeti(L, -1, index);
            lua_getfield(L, -1, "x");
            lua_getfield(L, -2, "y");
            moves.steps.emplace_back(static_cast<uint16_t>(lua_tointeger(L, -2)),
                                     static_cast<uint16_t>(lua_tointeger(L, -1)));
            lua_pop(L, 3);
        }
    }
    lua_pop(L, 1);
    fb::bot::brain::direct(name, std::move(moves));
    return 0;
}

int builtin::brain::builtin_directed(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto found = fb::bot::brain::directed(lua->tostring(2));
    if (found.has_value() == false)
    {
        lua_pushnil(L);
        return 1;
    }

    lua->new_table();
    lua->pushstring("id");
    lua->pushstring(found->id);
    lua->settable(-3);
    lua->pushstring("map");
    lua->pushinteger(found->map);
    lua->settable(-3);
    lua->pushstring("done");
    lua->pushinteger(found->done);
    lua->settable(-3);
    lua->pushstring("made");
    lua->pushinteger(static_cast<lua_Integer>(found->made));
    lua->settable(-3);
    lua->pushstring("members");
    lua->new_table();
    for (auto index = size_t{0}; index < found->members.size(); index++)
    {
        lua->pushstring(found->members[index]);
        lua_rawseti(L, -2, static_cast<lua_Integer>(index + 1));
    }
    lua->settable(-3);
    lua->pushstring("steps");
    lua->new_table();
    for (auto index = size_t{0}; index < found->steps.size(); index++)
    {
        lua->new_table();
        lua->pushstring("x");
        lua->pushinteger(found->steps[index].x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(found->steps[index].y);
        lua->settable(-3);
        lua_rawseti(L, -2, static_cast<lua_Integer>(index + 1));
    }
    lua->settable(-3);
    return 1;
}

int builtin::brain::builtin_present(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto name = lua->tostring(2);
    if (lua_istable(L, 3) == false)
    {
        fb::bot::brain::present(name, std::nullopt);
        return 0;
    }

    auto at = fb::bot::brain::presence{};
    lua_getfield(L, 3, "map");
    lua_getfield(L, 3, "x");
    lua_getfield(L, 3, "y");
    at.map = static_cast<uint16_t>(lua_tointeger(L, -3));
    at.at  = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
    lua_pop(L, 3);
    lua_getfield(L, 3, "gx");
    lua_getfield(L, 3, "gy");
    if (lua_isinteger(L, -2) && lua_isinteger(L, -1))
        at.going =
            atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
    lua_pop(L, 2);
    fb::bot::brain::present(name, at);
    return 0;
}

int builtin::brain::builtin_presences(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    lua->new_table();
    auto index = lua_Integer{1};
    for (auto& [name, entry] : fb::bot::brain::presences(lua_isstring(L, 2) ? lua->tostring(2) : std::string{}))
    {
        lua->new_table();
        lua->pushstring("name");
        lua->pushstring(name);
        lua->settable(-3);
        lua->pushstring("map");
        lua->pushinteger(entry.map);
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(entry.at.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(entry.at.y);
        lua->settable(-3);
        if (entry.going.has_value())
        {
            lua->pushstring("gx");
            lua->pushinteger(entry.going->x);
            lua->settable(-3);
            lua->pushstring("gy");
            lua->pushinteger(entry.going->y);
            lua->settable(-3);
        }
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_demand(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot    = lua->touserdata<fb::bot::game_bot>(2);
    auto except = std::unordered_set<std::string>{};
    if (bot != nullptr)
        except.insert(bot->name());

    lua_pushnil(L);
    while (lua_next(L, 4) != 0)
    {
        except.insert(lua->tostring(-1));
        lua_pop(L, 1);
    }

    lua_pushnumber(L, fb::bot::brain::demand(static_cast<uint16_t>(lua_tointeger(L, 3)), except));
    return 1;
}

int builtin::brain::builtin_demands(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot    = lua->touserdata<fb::bot::game_bot>(2);
    auto except = std::unordered_set<std::string>{};
    if (bot != nullptr)
        except.insert(bot->name());

    lua_pushnil(L);
    while (lua_next(L, 3) != 0)
    {
        except.insert(lua->tostring(-1));
        lua_pop(L, 1);
    }

    lua->new_table();
    for (auto& [map, rate] : fb::bot::brain::demands(except))
    {
        lua->pushinteger(map);
        lua_pushnumber(L, rate);
        lua->settable(-3);
    }

    return 1;
}

int builtin::brain::builtin_plan(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr || lua_isstring(L, 3) == false)
        return 0;

    brain->plan(*bot, lua_tostring(L, 3), fb::lua::value::copy_data(L, 4));
    return 0;
}

int builtin::brain::builtin_planned(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto known = lua_isinteger(L, 3) ? static_cast<uint64_t>(lua_tointeger(L, 3)) : uint64_t{0};
    auto found = brain->plan_of(bot->name(), known);
    if (found.has_value() == false)
        return 0;

    lua->new_table();
    lua->pushstring("key");
    lua_pushlstring(L, found->key.data(), found->key.size());
    lua->settable(-3);
    lua->pushstring("version");
    lua->pushinteger(static_cast<lua_Integer>(found->version));
    lua->settable(-3);
    if (found->version != known)
    {
        lua->pushstring("value");
        found->value.push(*lua);
        lua->settable(-3);
    }
    return 1;
}

int builtin::brain::builtin_await_plan(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr || lua_isstring(L, 3) == false)
        return 0;

    auto key      = std::string(lua_tostring(L, 3));
    auto shared   = bot->shared_from_this_as<fb::bot::game_bot>();
    auto result   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder();
    builder.yield = [brain, shared, key, result]() -> async::task<void> {
        *result = co_await brain->await_plan(shared, key);
    };
    builder.resume = [lua, result]() -> async::task<int> {
        lua->pushboolean(*result);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_recall(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    if (lua_isstring(L, 3) == false)
    {
        auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
            return mind.memory;
        });
        lua->new_table();
        for (auto& [key, remembered] : found.value_or(std::unordered_map<std::string, fb::lua::value>{}))
        {
            lua->pushstring(key);
            remembered.push(*lua);
            lua->settable(-3);
        }
        return 1;
    }

    auto value = brain->recall(bot->id, std::string(lua_tostring(L, 3)));
    if (value.has_value())
        value->push(*lua);
    else
        lua->pushnil();
    return 1;
}

int builtin::brain::builtin_walk(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto destination = builtin::brain::read_destination(L, 3);
    auto detour      = builtin::brain::read_detour(L, 4);
    auto result      = std::make_shared<fb::bot::brain::event>();

    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, destination, detour, result]() -> async::task<void> {
        brain->act(bot->id, "walk");
        *result = co_await brain->walk(bot, destination, detour);
    };
    builder.resume = [lua, result]() -> async::task<int> {
        lua->new_table();
        lua->pushstring("type");
        lua->pushstring(result->type);
        lua->settable(-3);
        lua->pushstring("detail");
        lua->pushstring(result->detail);
        lua->settable(-3);
        lua->pushstring("oid");
        lua->pushinteger(result->oid);
        lua->settable(-3);
        lua->pushstring("gx");
        lua->pushinteger(result->goal.x);
        lua->settable(-3);
        lua->pushstring("gy");
        lua->pushinteger(result->goal.y);
        lua->settable(-3);
        lua->pushstring("dest");
        lua->pushinteger(result->dest);
        lua->settable(-3);
        lua->pushstring("count");
        lua->pushinteger(result->count);
        lua->settable(-3);
        lua->pushstring("map");
        lua->pushinteger(result->map);
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(result->at.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(result->at.y);
        lua->settable(-3);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_mobs(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto& atlas = atlas::get();
    auto  mobs  = fb::model::table::mob;
    auto  index = lua_Integer{1};
    lua->new_table();
    for (auto& [oid, entry] : bot->sight.entries())
    {
        auto id = atlas.mob(bot->map(), entry.look, entry.color);
        if (id.has_value() == false)
            continue;

        auto model = mobs->find(id.value());
        lua->new_table();
        lua->pushstring("oid");
        lua->pushinteger(oid);
        lua->settable(-3);
        lua->pushstring("id");
        lua->pushinteger(id.value());
        lua->settable(-3);
        lua->pushstring("name");
        lua->pushstring(model != nullptr ? model->name : "");
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(entry.position.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(entry.position.y);
        lua->settable(-3);
        lua->pushstring("ratio");
        lua_pushnumber(L, entry.percent / 100.0);
        lua->settable(-3);
        if (model != nullptr)
            builtin::brain::push_mob(L, *model);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_occupied(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto skipped = std::unordered_set<std::string>{};
    if (lua_istable(L, 3))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TSTRING; i++)
        {
            skipped.insert(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    auto index = lua_Integer{1};
    lua->new_table();
    for (auto& [_, entry] : bot->sight.entries())
    {
        if (entry.look >= game_bot::sight::ITEM_LOOK || skipped.contains(entry.name))
            continue;

        lua->new_table();
        lua->pushstring("x");
        lua->pushinteger(entry.position.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(entry.position.y);
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

void builtin::brain::push_mob(lua_State* L, const fb::model::mob& model)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return;

    lua->pushstring("hp");
    lua->pushinteger(model.hp);
    lua->settable(-3);
    lua->pushstring("damage");
    lua->pushinteger(model.damage.max);
    lua->settable(-3);
    lua->pushstring("least");
    lua->pushinteger(model.damage.min);
    lua->settable(-3);
    lua->pushstring("size");
    lua->pushstring(fb::model::enum_value::enum_tostring(model.size));
    lua->settable(-3);
    lua->pushstring("defense");
    lua->pushinteger(model.defensive_physical);
    lua->settable(-3);
    lua->pushstring("ward");
    lua->pushinteger(model.defensive_magical);
    lua->settable(-3);
    lua->pushstring("resists");
    lua->new_table();
    for (auto& [kind, value] : model.resist)
    {
        lua->pushstring(fb::model::enum_value::enum_tostring(kind));
        lua_pushnumber(L, value);
        lua->settable(-3);
    }
    lua->settable(-3);
    lua->pushstring("attack");
    lua->pushstring(fb::model::enum_value::enum_tostring(model.attack_type));
    lua->settable(-3);
    lua->pushstring("speed");
    lua->pushinteger(
        std::chrono::duration_cast<std::chrono::milliseconds>(static_cast<std::chrono::microseconds>(model.speed))
            .count());
    lua->settable(-3);
}

int builtin::brain::builtin_native(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto  map    = static_cast<uint16_t>(lua_tointeger(L, 3));
    auto  mob    = static_cast<uint32_t>(lua_tointeger(L, 4));
    auto& spawns = atlas::get().spawns(map);
    lua->pushboolean(std::any_of(spawns.begin(), spawns.end(), [mob](const atlas::spawn& spawn) {
        return spawn.mob == mob;
    }));
    return 1;
}

int builtin::brain::builtin_habitats(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto names = std::unordered_set<std::string>{};
    if (lua_istable(L, 3))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TSTRING; i++)
        {
            names.insert(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    auto maps  = fb::model::table::map;
    auto index = lua_Integer{1};
    lua->new_table();
    for (auto map : atlas::get().habitats(names))
    {
        auto model = maps->find(map);
        if (model == nullptr)
            continue;

        lua->new_table();
        lua->pushstring("id");
        lua->pushinteger(map);
        lua->settable(-3);
        lua->pushstring("name");
        lua->pushstring(model->name);
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_grid(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr || lua_isinteger(L, 2) == false)
        return 0;

    auto  map   = static_cast<uint16_t>(lua_tointeger(L, 2));
    auto& world = atlas::get();
    auto  grid  = world.find_grid(map);
    if (grid == nullptr)
        return 0;

    auto blocked = std::string(grid->blocked.size(), char{0});
    auto warped  = std::string(grid->blocked.size(), char{0});
    for (auto i = size_t{0}; i < grid->blocked.size(); i++)
    {
        auto at    = atlas::position(static_cast<uint16_t>(i % grid->width), static_cast<uint16_t>(i / grid->width));
        blocked[i] = grid->blocked[i] ? 1 : 0;
        warped[i]  = world.warp_at(map, at) ? 1 : 0;
    }

    lua->new_table();
    lua->pushstring("width");
    lua->pushinteger(grid->width);
    lua->settable(-3);
    lua->pushstring("height");
    lua->pushinteger(grid->height);
    lua->settable(-3);
    lua->pushstring("blocked");
    lua_pushlstring(L, blocked.data(), blocked.size());
    lua->settable(-3);
    lua->pushstring("collisions");
    lua_pushlstring(L, reinterpret_cast<const char*>(grid->collisions.data()), grid->collisions.size());
    lua->settable(-3);
    lua->pushstring("warped");
    lua_pushlstring(L, warped.data(), warped.size());
    lua->settable(-3);
    lua->pushstring("warps");
    lua->new_table();
    auto hop = lua_Integer{1};
    for (auto& warp : world.warps(map))
    {
        if (warp.world != atlas::NO_WORLD)
            continue;

        lua->new_table();
        lua->pushstring("x");
        lua->pushinteger(warp.before.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(warp.before.y);
        lua->settable(-3);
        lua->pushstring("dest");
        lua->pushinteger(warp.dest);
        lua->settable(-3);
        lua->pushstring("ax");
        lua->pushinteger(warp.after.x);
        lua->settable(-3);
        lua->pushstring("ay");
        lua->pushinteger(warp.after.y);
        lua->settable(-3);
        lua->pushstring("min");
        lua->pushinteger(warp.min_level);
        lua->settable(-3);
        lua->pushstring("max");
        lua->pushinteger(warp.max_level);
        lua->settable(-3);
        lua_rawseti(L, -2, hop++);
    }
    lua->settable(-3);
    auto model = fb::model::table::map->find(map);
    lua->pushstring("option");
    lua->pushinteger(model != nullptr ? static_cast<lua_Integer>(model->option) : 0);
    lua->settable(-3);
    lua->pushstring("spawns");
    lua->new_table();
    auto index = lua_Integer{1};
    for (auto& spawn : world.spawns(map))
    {
        lua->new_table();
        lua->pushstring("mob");
        lua->pushinteger(spawn.mob);
        lua->settable(-3);
        lua->pushstring("x0");
        lua->pushinteger(spawn.begin.x);
        lua->settable(-3);
        lua->pushstring("y0");
        lua->pushinteger(spawn.begin.y);
        lua->settable(-3);
        lua->pushstring("x1");
        lua->pushinteger(spawn.end.x);
        lua->settable(-3);
        lua->pushstring("y1");
        lua->pushinteger(spawn.end.y);
        lua->settable(-3);
        lua->pushstring("count");
        lua->pushinteger(spawn.count);
        lua->settable(-3);
        lua->pushstring("rezen");
        lua->pushinteger(static_cast<lua_Integer>(spawn.rezen));
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    lua->settable(-3);
    return 1;
}

int builtin::brain::builtin_steps(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr || lua_isinteger(L, 2) == false || lua_istable(L, 5) == false)
        return 0;

    auto map  = static_cast<uint16_t>(lua_tointeger(L, 2));
    auto grid = atlas::get().find_grid(map);
    if (grid == nullptr)
        return 0;

    struct goal
    {
        int32_t x     = 0;
        int32_t y     = 0;
        int32_t range = 0;
    };

    auto goals = std::vector<goal>{};
    for (auto i = lua_Integer{1}; lua_rawgeti(L, 5, i) == LUA_TTABLE; i++)
    {
        lua_getfield(L, -1, "x");
        lua_getfield(L, -2, "y");
        lua_getfield(L, -3, "range");
        goals.push_back(goal{static_cast<int32_t>(lua_tointeger(L, -3)),
                             static_cast<int32_t>(lua_tointeger(L, -2)),
                             static_cast<int32_t>(lua_tointeger(L, -1))});
        lua_pop(L, 4);
    }
    lua_pop(L, 1);

    auto found = std::vector<int64_t>(goals.size(), -1);
    auto left  = goals.size();
    auto start =
        atlas::position(static_cast<uint16_t>(lua_tointeger(L, 3)), static_cast<uint16_t>(lua_tointeger(L, 4)));
    auto size    = static_cast<size_t>(grid->width) * grid->height;
    auto steps   = std::vector<int32_t>(size, -1);
    auto avoided = std::vector<bool>(size, false);
    auto warped  = std::vector<bool>(size, false);
    auto queue   = std::vector<atlas::position>{};
    for (const auto& warp : atlas::get().warps(map))
    {
        if (warp.before.x < grid->width && warp.before.y < grid->height)
            warped[static_cast<size_t>(warp.before.y) * grid->width + warp.before.x] = true;
    }

    if (lua_istable(L, 6))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, 6, i) == LUA_TTABLE; i++)
        {
            lua_getfield(L, -1, "x");
            lua_getfield(L, -2, "y");
            auto x = lua_tointeger(L, -2);
            auto y = lua_tointeger(L, -1);
            if (x >= 0 && y >= 0 && x < grid->width && y < grid->height)
                avoided[static_cast<size_t>(y) * grid->width + static_cast<size_t>(x)] = true;
            lua_pop(L, 3);
        }
        lua_pop(L, 1);
    }
    auto traced  = lua_toboolean(L, 7) != 0;
    auto parents = std::vector<int64_t>(traced ? size : 0, -1);
    auto ends    = std::vector<int64_t>(goals.size(), -1);
    auto settle  = [&goals, &found, &ends, &left, &grid](const atlas::position& at, int32_t distance) {
        for (auto i = size_t{0}; i < goals.size(); i++)
        {
            if (found[i] >= 0)
                continue;
            auto gap = std::abs(goals[i].x - at.x) + std::abs(goals[i].y - at.y);
            if (gap <= goals[i].range && (gap > 0 || goals[i].range == 0))
            {
                found[i] = distance;
                ends[i]  = static_cast<int64_t>(at.y) * grid->width + at.x;
                left--;
            }
        }
    };
    if (start.x < grid->width && start.y < grid->height)
    {
        steps[static_cast<size_t>(start.y) * grid->width + start.x] = 0;
        queue.push_back(start);
        settle(start, 0);
    }
    for (auto head = size_t{0}; head < queue.size() && left > 0; head++)
    {
        auto at       = queue[head];
        auto distance = steps[static_cast<size_t>(at.y) * grid->width + at.x];
        for (auto direction :
             {atlas::DIRECTION::TOP, atlas::DIRECTION::RIGHT, atlas::DIRECTION::BOTTOM, atlas::DIRECTION::LEFT})
        {
            if (grid->passable(at, direction) == false)
                continue;
            auto next  = atlas::forward(at, direction);
            auto index = static_cast<size_t>(next.y) * grid->width + next.x;
            if (steps[index] >= 0 || avoided[index])
                continue;

            if (warped[index] && std::none_of(goals.begin(), goals.end(), [&next](const goal& entry) {
                    return entry.x == next.x && entry.y == next.y;
                }))
                continue;

            steps[index] = distance + 1;
            if (traced)
                parents[index] = static_cast<int64_t>(at.y) * grid->width + at.x;
            if (warped[index] == false)
                queue.push_back(next);

            settle(next, distance + 1);
        }
    }

    lua->new_table();
    for (auto i = size_t{0}; i < found.size(); i++)
    {
        if (found[i] >= 0)
            lua->pushinteger(found[i]);
        else
            lua_pushboolean(L, 0);
        lua_rawseti(L, -2, static_cast<lua_Integer>(i + 1));
    }
    if (traced)
    {
        lua->new_table();
        for (auto i = size_t{0}; i < ends.size(); i++)
        {
            if (ends[i] < 0)
            {
                lua_pushboolean(L, 0);
            }
            else
            {
                auto route = std::vector<int64_t>{};
                for (auto at = ends[i]; parents[at] >= 0; at = parents[at])
                {
                    route.push_back(at);
                }
                lua->new_table();
                auto order = lua_Integer{1};
                for (auto at = route.rbegin(); at != route.rend(); at++)
                {
                    lua->new_table();
                    lua->pushstring("x");
                    lua->pushinteger(*at % grid->width);
                    lua->settable(-3);
                    lua->pushstring("y");
                    lua->pushinteger(*at / grid->width);
                    lua->settable(-3);
                    lua_rawseti(L, -2, order++);
                }
            }
            lua_rawseti(L, -2, static_cast<lua_Integer>(i + 1));
        }
    }
    return traced ? 2 : 1;
}

int builtin::brain::builtin_spawns(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr && lua_isinteger(L, 4) == false)
        return 0;

    auto names = std::unordered_set<std::string>{};
    if (lua_istable(L, 3))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TSTRING; i++)
        {
            names.insert(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    auto mobs  = fb::model::table::mob;
    auto index = lua_Integer{1};
    lua->new_table();
    auto map = lua_isinteger(L, 4) ? static_cast<uint16_t>(lua_tointeger(L, 4)) : bot->map();
    for (auto& spawn : atlas::get().spawns(map))
    {
        auto model = mobs->find(spawn.mob);
        if (model == nullptr || (names.empty() == false && names.contains(model->name) == false))
            continue;

        lua->new_table();
        lua->pushstring("name");
        lua->pushstring(model->name);
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger((spawn.begin.x + spawn.end.x) / 2);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger((spawn.begin.y + spawn.end.y) / 2);
        lua->settable(-3);
        lua->pushstring("left");
        lua->pushinteger(spawn.begin.x);
        lua->settable(-3);
        lua->pushstring("top");
        lua->pushinteger(spawn.begin.y);
        lua->settable(-3);
        lua->pushstring("right");
        lua->pushinteger(spawn.end.x);
        lua->settable(-3);
        lua->pushstring("bottom");
        lua->pushinteger(spawn.end.y);
        lua->settable(-3);
        lua->pushstring("count");
        lua->pushinteger(spawn.count);
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_engage(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto oid      = static_cast<uint32_t>(lua_tointeger(L, 3));
    auto maneuver = fb::bot::brain::maneuver{};
    if (lua_istable(L, 4))
    {
        lua_getfield(L, 4, "kind");
        maneuver.kind = static_cast<fb::bot::brain::MANEUVER>(lua_tointeger(L, -1));
        lua_getfield(L, 4, "slot");
        maneuver.slot = static_cast<uint8_t>(lua_tointeger(L, -1));
        lua_getfield(L, 4, "self");
        maneuver.self = lua_toboolean(L, -1);
        lua_getfield(L, 4, "item");
        if (lua_type(L, -1) == LUA_TSTRING)
            maneuver.item = lua->tostring(-1);
        lua_getfield(L, 4, "cost");
        if (lua_isnumber(L, -1))
            maneuver.cost = static_cast<int32_t>(lua_tointeger(L, -1));
        lua_getfield(L, 4, "pace");
        maneuver.pace = std::chrono::milliseconds{lua_tointeger(L, -1)};
        lua_getfield(L, 4, "steps");
        maneuver.steps = static_cast<uint16_t>(lua_tointeger(L, -1));
        lua_getfield(L, 4, "leeway");
        if (lua_isnumber(L, -1))
            maneuver.leeway = static_cast<uint16_t>(std::min<lua_Integer>(lua_tointeger(L, -1), UINT16_MAX));

        lua_getfield(L, 4, "via");
        if (lua_istable(L, -1))
        {
            lua_getfield(L, -1, "x");
            lua_getfield(L, -2, "y");
            if (lua_isinteger(L, -2) && lua_isinteger(L, -1))
                maneuver.via = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)),
                                               static_cast<uint16_t>(lua_tointeger(L, -1)));

            lua_pop(L, 2);
        }

        lua_pop(L, 9);
    }
    auto result = std::make_shared<fb::bot::brain::event>();

    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot, oid, maneuver, result]() -> async::task<void> {
        brain->act(bot->id, "attack");
        *result = co_await brain->engage(bot, oid, maneuver);
    };
    builder.resume = [lua, result]() -> async::task<int> {
        lua->new_table();
        lua->pushstring("type");
        lua->pushstring(result->type);
        lua->settable(-3);
        lua->pushstring("map");
        lua->pushinteger(result->map);
        lua->settable(-3);
        lua->pushstring("x");
        lua->pushinteger(result->at.x);
        lua->settable(-3);
        lua->pushstring("y");
        lua->pushinteger(result->at.y);
        lua->settable(-3);
        lua->pushstring("count");
        lua->pushinteger(result->count);
        lua->settable(-3);
        lua->pushstring("gx");
        lua->pushinteger(result->goal.x);
        lua->settable(-3);
        lua->pushstring("gy");
        lua->pushinteger(result->goal.y);
        lua->settable(-3);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_cast(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto slot    = static_cast<uint8_t>(lua_tointeger(L, 3));
    auto target  = lua_isnoneornil(L, 4) ? bot->oid() : static_cast<uint32_t>(lua_tointeger(L, 4));
    auto at      = lua_isnoneornil(L, 5) ? bot->position()
                                         : fb::model::point<uint16_t>{static_cast<uint16_t>(lua_tointeger(L, 5)),
                                                                      static_cast<uint16_t>(lua_tointeger(L, 6))};
    auto learned = bot->get_spell(slot);
    auto cast    = learned.has_value();
    if (cast)
    {
        bot->send(*bot->make<game_reqs::spell_cast>(static_cast<fb::model::enum_value::SPELL_TYPE>(learned->type),
                                                    slot,
                                                    std::string{},
                                                    target,
                                                    at));
        brain->act(bot->id, "cast");
        brain->casting(bot->id);
        brain->progress(bot->id);
    }

    lua->pushboolean(cast);
    return 1;
}

int builtin::brain::builtin_face(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    using DIRECTION = fb::model::enum_value::DIRECTION;
    auto here       = bot->position();
    auto dx         = static_cast<int>(lua_tointeger(L, 3)) - static_cast<int>(here.x);
    auto dy         = static_cast<int>(lua_tointeger(L, 4)) - static_cast<int>(here.y);
    auto direction = dx < 0 ? DIRECTION::LEFT : dx > 0 ? DIRECTION::RIGHT : dy < 0 ? DIRECTION::TOP : DIRECTION::BOTTOM;
    if (bot->direction() != direction)
    {
        bot->send(*bot->make<game_reqs::direction>(direction));
        bot->set_direction(direction);
    }

    lua->pushboolean(true);
    return 1;
}

int builtin::brain::builtin_aside(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->touserdata<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    using DIRECTION = fb::model::enum_value::DIRECTION;
    auto& atlas     = atlas::get();
    auto  map       = bot->map();
    auto  here      = bot->position();
    auto  grid      = atlas.find_grid(map);
    auto  beside    = [&atlas, map](const atlas::position& at) {
        return std::any_of(atlas.warps(map).begin(), atlas.warps(map).end(), [&at](const atlas::warp& warp) {
            return std::max(std::abs(warp.before.x - at.x), std::abs(warp.before.y - at.y)) <= 1;
        });
    };
    if (grid == nullptr || beside(here) == false)
    {
        lua->pushnil();
        return 1;
    }

    auto occupied = std::unordered_set<uint64_t>{};
    auto crowded  = false;
    for (auto& [_, entry] : bot->sight.entries())
    {
        if (entry.look >= game_bot::sight::ITEM_LOOK)
            continue;
        occupied.insert(atlas::gate(map, entry.position));
        crowded = crowded || std::max(std::abs(entry.position.x - here.x), std::abs(entry.position.y - here.y)) <= 1;
    }
    if (crowded == false)
    {
        lua->pushnil();
        return 1;
    }

    auto seen  = std::unordered_set<uint64_t>{atlas::gate(map, here)};
    auto queue = std::deque<atlas::position>{here};
    while (queue.empty() == false)
    {
        auto at = queue.front();
        queue.pop_front();
        auto key = atlas::gate(map, at);
        if (at != here && beside(at) == false && occupied.contains(key) == false)
        {
            lua->new_table();
            lua->pushstring("x");
            lua->pushinteger(at.x);
            lua->settable(-3);
            lua->pushstring("y");
            lua->pushinteger(at.y);
            lua->settable(-3);
            return 1;
        }

        for (auto direction : {DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM, DIRECTION::LEFT})
        {
            if (grid->passable(at, direction) == false)
                continue;
            auto next = atlas::forward(at, direction);
            if (seen.insert(atlas::gate(map, next)).second && grid->movable(next))
                queue.push_back(next);
        }
    }
    lua->pushnil();
    return 1;
}
