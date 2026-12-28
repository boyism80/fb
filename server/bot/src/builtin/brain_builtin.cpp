#include <fb/actor/lua.h>
#include <fb/bot/brain/brain.h>
#include <fb/bot/builtin/brain.h>
#include <fb/bot/crew/herd.h>
#include <fb/bot/crew/hoard.h>
#include <fb/bot/game_controller.h>
#include <fb/bot/integration/dialog_bot.h>
#include <fb/bot/integration/dialog_ext_bot.h>
#include <fb/bot/integration/lua_integration_protocol.h>
#include <fb/encoding.h>
#include <fb/game/inventory.h>
#include <fb/lua.h>

#include <json/json.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <deque>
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
constexpr auto JUMP_TIMEOUT = 5s;

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::bot::brain, "fb.bot.brain")
{"state",               builtin::brain::builtin_state},
{"states",              builtin::brain::builtin_states},
{"progress",            builtin::brain::builtin_progress},
{"npc",                 builtin::brain::builtin_npc},
{"ally",                builtin::brain::builtin_ally},
{"active",              builtin::brain::builtin_active},
{"observe",             builtin::brain::builtin_observe},
{"route",               builtin::brain::builtin_route},
{"reach",               builtin::brain::builtin_reach},
{"yield",               builtin::brain::builtin_yield},
{"warp_at",             builtin::brain::builtin_warp_at},
{"untangle",            builtin::brain::builtin_untangle},
{"direct",              builtin::brain::builtin_direct},
{"directed",            builtin::brain::builtin_directed},
{"present",             builtin::brain::builtin_present},
{"presences",           builtin::brain::builtin_presences},
{"seek",                builtin::brain::builtin_seek},
{"seekers",             builtin::brain::builtin_seekers},
{"join",                builtin::brain::builtin_join},
{"settle",              builtin::brain::builtin_settle},
{"forsake",             builtin::brain::builtin_forsake},
{"pact",                builtin::brain::builtin_pact},
{"reserved",            builtin::brain::builtin_reserved},
{"region",              builtin::brain::builtin_region},
{"walk",                builtin::brain::builtin_walk},
{"leaps",               builtin::brain::builtin_leaps},
{"distances",           builtin::brain::builtin_distances},
{"estimate",            builtin::brain::builtin_estimate},
{"remember",            builtin::brain::builtin_remember},
{"npcs",                builtin::brain::builtin_npcs},
{"talk",                builtin::brain::builtin_talk},
{"death",               builtin::brain::builtin_death},
{"bury",                builtin::brain::builtin_bury},
{"inventory",           builtin::brain::builtin_inventory},
{"loot",                builtin::brain::builtin_loot},
{"sync",                builtin::brain::builtin_sync},
{"watch",               builtin::brain::builtin_watch},
{"items",               builtin::brain::builtin_items},
{"activities",          builtin::brain::builtin_activities},
{"idle",                builtin::brain::builtin_idle},
{"idling",              builtin::brain::builtin_idling},
{"falls",               builtin::brain::builtin_falls},
{"grid",                builtin::brain::builtin_grid},
{"links",               builtin::brain::builtin_links},
{"steps",               builtin::brain::builtin_steps},
{"worn",                builtin::brain::builtin_worn},
{"mend",                builtin::brain::builtin_mend},
{"item",                builtin::brain::builtin_item},
{"occupy",              builtin::brain::builtin_occupy},
{"demands",             builtin::brain::builtin_demands},
{"post",                builtin::brain::builtin_post},
{"roster",              builtin::brain::builtin_roster},
{"recall",              builtin::brain::builtin_recall},
{"mobs",                builtin::brain::builtin_mobs},
{"prey",                builtin::brain::builtin_prey},
{"herd",                builtin::brain::builtin_herd},
{"hoard",               builtin::brain::builtin_hoard},
{"picked",              builtin::brain::builtin_picked},
{"casting",             builtin::brain::builtin_casting},
{"laid",                builtin::brain::builtin_laid},
{"dealt",               builtin::brain::builtin_dealt},
{"occupied",            builtin::brain::builtin_occupied},
{"cast",                builtin::brain::builtin_cast},
{"face",                builtin::brain::builtin_face},
{"step",                builtin::brain::builtin_step},
{"unlatch",             builtin::brain::builtin_unlatch},
{"swing",               builtin::brain::builtin_swing},
{"use",                 builtin::brain::builtin_use},
{"jump",                builtin::brain::builtin_jump},
END_LUA_EXTENSION; // clang-format on

int builtin::brain::builtin_clock(lua_State* L)
{
    lua_pushnumber(L, std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now().time_since_epoch()).count());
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return std::tuple{mind.transitions > 0 || mind.failures > 0, mind.current.state, mind.role, mind.since, mind.current.reason, mind.failures};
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto since = lua->argc() >= 3 && lua_type(L, 3) == LUA_TNUMBER ? lua_tonumber(L, 3) : 0.0;
    auto found = brain->read(bot->id, [since](const fb::bot::brain::mind& mind) {
        auto result = std::vector<std::tuple<fb::bot::brain::STATE, std::string, uint8_t, std::string, double>>{};
        for (auto& transition : mind.history)
        {
            auto at = fb::bot::brain::seconds(transition.at);
            if (at >= since)
                result.emplace_back(transition.to.state, transition.to.task, transition.to.step, transition.to.reason, at);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto name = lua->tostring(3);
    auto oid  = fb::bot::brain::posted_oid(name);
    for (auto& [_, entry] : bot->sight.entries())
    {
        if (entry.name != name || (oid.has_value() && entry.oid != oid.value()))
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

int builtin::brain::builtin_active(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto seen                           = fb::bot::brain::observe(*bot);
    auto found                          = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return std::tuple{mind.jumped, mind.paces, mind.casted, mind.swung};
    });
    auto [jumped, paces, casted, swung] = found.value_or(std::tuple{std::string{},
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
    lua->pushstring("str");
    lua->pushinteger(bot->strength());
    lua->settable(-3);
    lua->pushstring("dex");
    lua->pushinteger(bot->dexterity());
    lua->settable(-3);
    lua->pushstring("gender");
    lua->pushstring(fb::model::enum_value::enum_tostring(bot->gender()));
    lua->settable(-3);
    lua->pushstring("ghost");
    lua->pushboolean(seen.ghost);
    lua->settable(-3);
    lua->pushstring("cloaked");
    lua->pushboolean(bot->state() == fb::model::enum_value::STATE::CLOACK || bot->state() == fb::model::enum_value::STATE::HALF_CLOACK ||
                     bot->state() == fb::model::enum_value::STATE::ADV_CLOACK);
    lua->settable(-3);
    lua->pushstring("riding");
    lua->pushboolean(bot->state() == fb::model::enum_value::STATE::RIDING);
    lua->settable(-3);
    auto map = fb::model::table::map->find(seen.map);
    lua->pushstring("no_spell");
    lua->pushboolean(map != nullptr && (static_cast<uint32_t>(map->option) & static_cast<uint32_t>(fb::model::enum_value::MAP_OPTION::DISABLE_SPELL)) != 0);
    lua->settable(-3);
    lua->pushstring("map");
    lua->pushinteger(seen.map);
    lua->settable(-3);
    lua->pushstring("nation");
    lua->pushinteger(seen.nation);
    lua->settable(-3);
    lua->pushstring("beast");
    lua->pushinteger(bot->divine_beast());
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
    lua->pushstring("defense");
    lua->pushinteger(bot->prowess().defense);
    lua->settable(-3);
    lua->pushstring("facing");
    lua->pushinteger(static_cast<int>(bot->direction()));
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
    lua->pushstring("int");
    lua->pushinteger(bot->intelligence());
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
    for (auto& name : bot->buffs())
    {
        lua->pushstring(name);
        lua_rawseti(L, -2, buff++);
    }
    lua->settable(-3);
    lua->pushstring("buff_left");
    lua->new_table();
    for (auto& [name, left] : bot->left())
    {
        lua->pushstring(name);
        lua->pushinteger(left.count());
        lua->settable(-3);
    }
    lua->settable(-3);
    if (auto refused = bot->refused(); refused.has_value())
    {
        lua->pushstring("refused_ago");
        lua->pushinteger(refused->count());
        lua->settable(-3);
    }
    if (auto ineffective = bot->ineffective(); ineffective.has_value())
    {
        lua->pushstring("ineffective_ago");
        lua->pushinteger(ineffective->count());
        lua->settable(-3);
    }
    if (auto& delayed = bot->delayed(); delayed.has_value())
    {
        lua->pushstring("delayed");
        lua->new_table();
        lua->pushstring("ago");
        lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - delayed->at).count());
        lua->settable(-3);
        lua->pushstring("left");
        lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(delayed->left).count());
        lua->settable(-3);
        lua->settable(-3);
    }
    lua->pushstring("cast_ago");
    lua->new_table();
    for (auto& [name, ago] : bot->casts())
    {
        lua->pushstring(name);
        lua->pushinteger(ago.count());
        lua->settable(-3);
    }
    lua->settable(-3);
    lua->pushstring("wear");
    lua->new_table();
    for (auto& [name, left] : bot->wear())
    {
        lua->pushstring(name);
        lua->pushinteger(left);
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
        lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - bot->struck()).count());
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
        lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(fb::bot::brain::clock::now() - at->value()).count());
        lua->settable(-3);
    }
    lua->pushstring("now");
    lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(fb::bot::brain::clock::now().time_since_epoch()).count());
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
            if (names.contains(fb::model::text(model.name)))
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
        result.at = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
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
    {
        result.closed = atlas::get().passages();
        return result;
    }

    for (auto [field, keys] : {
             std::pair{"closed", &result.closed},
             std::pair{"avoid",  &result.avoid },
             std::pair{"fatal",  &result.fatal }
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
                                         atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)))));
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

    if (lua_getfield(L, index, "passages"); lua_toboolean(L, -1) == 0)
        result.closed.insert(atlas::get().passages().begin(), atlas::get().passages().end());
    lua_pop(L, 1);

    lua_getfield(L, index, "menaces");
    if (lua_istable(L, -1))
    {
        lua_pushnil(L);
        while (lua_next(L, -2) != 0)
        {
            if (lua_isinteger(L, -2) && lua_istable(L, -1))
            {
                lua_getfield(L, -1, "lag");
                lua_getfield(L, -2, "cost");
                if (lua_isnumber(L, -2) && lua_isnumber(L, -1))
                    result.menaces.insert_or_assign(static_cast<uint32_t>(lua_tointeger(L, -4)), fb::bot::brain::menace{lua_tonumber(L, -2), lua_tonumber(L, -1)});
                lua_pop(L, 2);
            }
            lua_pop(L, 1);
        }
    }
    lua_pop(L, 1);

    lua_getfield(L, index, "wound");
    if (lua_isinteger(L, -1))
        result.wound = static_cast<uint32_t>(std::max<lua_Integer>(lua_tointeger(L, -1), 0));
    lua_pop(L, 1);

    lua_getfield(L, index, "wards");
    if (lua_istable(L, -1))
    {
        lua_pushnil(L);
        while (lua_next(L, -2) != 0)
        {
            if (lua_type(L, -2) == LUA_TSTRING && lua_isnumber(L, -1))
                result.wards.insert_or_assign(lua->tostring(-2), static_cast<int>(lua_tonumber(L, -1)));
            lua_pop(L, 1);
        }
    }
    lua_pop(L, 1);

    lua_getfield(L, index, "sight");
    if (lua_istable(L, -1))
    {
        lua_getfield(L, -1, "x");
        lua_getfield(L, -2, "y");
        result.sight = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
        lua_pop(L, 2);
    }
    lua_pop(L, 1);

    lua_getfield(L, index, "tolls");
    if (lua_istable(L, -1))
    {
        lua_pushnil(L);
        while (lua_next(L, -2) != 0)
        {
            if (lua_isinteger(L, -2) && lua_isnumber(L, -1))
                result.tolls.insert_or_assign(static_cast<uint32_t>(lua_tointeger(L, -2)), lua_tonumber(L, -1));
            lua_pop(L, 1);
        }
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
            jump.teleport.via = via == "CARDINAL" ? atlas::VIA::CARDINAL : via == "REVIVE" ? atlas::VIA::REVIVE
                                                                       : via == "RANDOM"   ? atlas::VIA::RANDOM
                                                                                           : atlas::VIA::FIXED;
            lua_getfield(L, -4, "cost");
            jump.teleport.cost = static_cast<uint32_t>(lua_tointeger(L, -1));
            lua_pop(L, 4);

            lua_getfield(L, -1, "to");
            if (lua_istable(L, -1))
            {
                for (auto j = lua_Integer{1}; lua_rawgeti(L, -1, j) != LUA_TNIL; j++)
                {
                    auto model =
                        lua_isinteger(L, -1) ? fb::model::table::map->find(static_cast<uint32_t>(lua_tointeger(L, -1))) : fb::model::table::map->name2map(lua->tostring(-1));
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
                for (auto side : {atlas::CARDINAL::EAST, atlas::CARDINAL::WEST, atlas::CARDINAL::SOUTH, atlas::CARDINAL::NORTH})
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

int builtin::brain::builtin_yield(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto builder  = lua->new_co_builder();
    builder.yield = [bot = bot.shared()]() -> async::task<void> {
        co_await bot->thread()->dispatch([](fb::thread&) -> async::task<void> {
            co_return;
        });
    };
    builder.resume = []() -> async::task<int> {
        co_return 0;
    };
    return builder.run();
}

int builtin::brain::builtin_reach(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot    = lua->tolocal<fb::bot::game_bot>(2);
    auto detour = builtin::brain::read_detour(L, 3);
    auto origin = std::optional<std::pair<uint16_t, atlas::position>>{};
    auto level  = std::optional<uint8_t>{};
    if (lua_istable(L, 4))
    {
        lua_getfield(L, 4, "map");
        lua_getfield(L, 4, "x");
        lua_getfield(L, 4, "y");
        origin = std::pair{static_cast<uint16_t>(lua_tointeger(L, -3)), atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)))};
        lua_pop(L, 3);
        if (lua_getfield(L, 4, "level"); lua_isinteger(L, -1))
            level = static_cast<uint8_t>(lua_tointeger(L, -1));
        lua_pop(L, 1);
    }
    if (bot == nullptr && (origin.has_value() == false || level.has_value() == false))
        return 0;

    auto map   = origin.has_value() ? origin->first : bot->map();
    auto here  = origin.has_value() ? origin->second : atlas::position(bot->position());
    auto rank  = level.has_value() ? level.value() : bot->level();
    auto found = atlas::get().reach(map, here, rank, detour.closed, detour.perilous, detour.shunned);
    lua->new_table();
    for (auto dest : found)
    {
        lua->pushinteger(dest);
        lua->pushboolean(true);
        lua->settable(-3);
    }
    return 1;
}

int builtin::brain::builtin_distances(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot    = lua->tolocal<fb::bot::game_bot>(2);
    auto detour = builtin::brain::read_detour(L, 3);
    lua_getfield(L, 4, "map");
    lua_getfield(L, 4, "x");
    lua_getfield(L, 4, "y");
    lua_getfield(L, 4, "level");
    auto map   = static_cast<uint16_t>(lua_tointeger(L, -4));
    auto here  = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -3)), static_cast<uint16_t>(lua_tointeger(L, -2)));
    auto level = static_cast<uint8_t>(lua_tointeger(L, -1));
    lua_pop(L, 4);

    auto teleports = std::vector<atlas::teleport>{};
    for (auto& jump : detour.jumps)
    {
        teleports.push_back(jump.teleport);
    }

    auto result = std::make_shared<std::unordered_map<uint16_t, uint32_t>>();
    auto push   = [lua, result]() -> int {
        lua->new_table();
        for (auto& [dest, cost] : *result)
        {
            lua->pushinteger(dest);
            lua->pushinteger(cost);
            lua->settable(-3);
        }
        return 1;
    };
    *result = atlas::get().distances(map, here, level, detour.closed, detour.perilous, detour.shunned, teleports, detour.tolls);
    return push();
}

int builtin::brain::builtin_leaps(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot         = lua->tolocal<fb::bot::game_bot>(2);
    auto destination = builtin::brain::read_destination(L, 3);
    auto detour      = builtin::brain::read_detour(L, 4);
    auto result      = std::make_shared<atlas::leap_options>();
    lua_getfield(L, 5, "map");
    lua_getfield(L, 5, "x");
    lua_getfield(L, 5, "y");
    lua_getfield(L, 5, "level");
    auto map   = static_cast<uint16_t>(lua_tointeger(L, -4));
    auto here  = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -3)), static_cast<uint16_t>(lua_tointeger(L, -2)));
    auto level = static_cast<uint8_t>(lua_tointeger(L, -1));
    lua_pop(L, 4);

    auto teleports = std::vector<atlas::teleport>{};
    for (auto& jump : detour.jumps)
    {
        teleports.push_back(jump.teleport);
    }

    *result = atlas::get().leaps(map, here, destination.maps, destination.at, level, detour.closed, detour.perilous, detour.shunned, teleports);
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
    return 1;
}

int builtin::brain::builtin_estimate(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot  = lua->tolocal<fb::bot::game_bot>(2);
    auto aims = std::vector<atlas::aim>{};
    for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TTABLE; i++)
    {
        lua_getfield(L, -1, "map");
        lua_getfield(L, -2, "x");
        lua_getfield(L, -3, "y");
        lua_getfield(L, -4, "range");
        aims.push_back(atlas::aim{static_cast<uint16_t>(lua_tointeger(L, -4)),
                                  atlas::position(static_cast<uint16_t>(lua_tointeger(L, -3)), static_cast<uint16_t>(lua_tointeger(L, -2))),
                                  static_cast<uint16_t>(lua_tointeger(L, -1))});
        lua_pop(L, 5);
    }
    lua_pop(L, 1);

    auto detour = builtin::brain::read_detour(L, 4);
    lua_getfield(L, 5, "map");
    lua_getfield(L, 5, "x");
    lua_getfield(L, 5, "y");
    auto from = static_cast<uint16_t>(lua_tointeger(L, -3));
    auto here = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
    lua_pop(L, 3);

    auto teleports = std::vector<atlas::teleport>{};
    for (auto& jump : detour.jumps)
    {
        teleports.push_back(jump.teleport);
    }

    auto result = std::make_shared<atlas::estimation>();
    auto push   = [lua, result]() {
        if (result->has_value() == false)
        {
            lua->pushnil();
            return 1;
        }
        lua->pushinteger(result->value().first);
        lua->pushinteger(static_cast<lua_Integer>(result->value().second) + 1);
        return 2;
    };
    *result = atlas::get().estimate(from, here, aims, teleports);
    return push();
}

int builtin::brain::builtin_route(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot         = lua->tolocal<fb::bot::game_bot>(2);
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
        origin = std::pair{static_cast<uint16_t>(lua_tointeger(L, -3)), atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)))};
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
    auto map  = origin.has_value() ? origin->first : bot->map();
    auto here = origin.has_value() ? origin->second : atlas::position(bot->position());
    auto rank = level.has_value() ? level.value() : bot->level();
    *result   = atlas::get().route(map, here, destination.maps, rank, detour.closed, detour.perilous, detour.shunned);
    return push();
}

int builtin::brain::builtin_remember(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto key   = std::string(lua_tostring(L, 3));
    auto value = lua_isnoneornil(L, 4) ? std::optional<fb::lua::value>{} : fb::lua::value::copy_data(L, 4);
    brain->remember(bot->id, key, value);
    bot->announce("memory");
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto opening = lua_isnil(L, 3) ? std::shared_ptr<fb::protocol::header>{} : fb::bot::integration::lua_protocol::to_request(L, 3, bot->client_version());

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
    builder.yield = [brain, bot = bot.shared(), opening, answers, result]() -> async::task<void> {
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) -> std::optional<std::pair<fb::bot::brain::death, fb::bot::brain::death>> {
        if (mind.died.empty())
            return std::nullopt;
        return std::pair{*fb::bot::brain::due(mind.died), mind.died.back()};
    });
    if (found.has_value() == false || found->has_value() == false)
    {
        lua->pushnil();
        return 1;
    }

    auto& [died, latest] = found->value();
    auto age             = std::chrono::duration<double>(fb::bot::brain::clock::now() - died.when).count();
    auto lifetime        = fb::bot::brain::lifetime().count();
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
    lua->pushstring("fell");
    lua_pushnumber(L, std::chrono::duration<double>(latest.when.time_since_epoch()).count());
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    brain->bury(*bot, lua_isstring(L, 3) ? lua->tostring(3) : std::string{});
    bot->announce("death");
    return 0;
}

int builtin::brain::builtin_inventory(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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
        auto suffix = _TEXT(MESSAGE_ITEM_NAME_COUNT, "", count);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto boost    = lua_isnoneornil(L, 3) || lua_toboolean(L, 3) != 0;
    auto picked   = std::make_shared<bool>(false);
    auto heard    = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder();
    builder.yield = [bot = bot.shared(), picked, heard, boost]() -> async::task<void> {
        try
        {
            constexpr auto ITEM    = game_resp::item_update<fb::protocol::CLIENT_VERSION::v550>::opcode;
            constexpr auto MESSAGE = game_resp::message::opcode;
            auto           money   = bot->money();
            auto           refusal = std::unordered_set<std::string>{_TEXT(MESSAGE_ITEM_FULL), _TEXT(MESSAGE_ITEM_DEATH_PENALTY_WARMTH)};
            constexpr auto SYNCED  = game_resp::internal_info<fb::protocol::CLIENT_VERSION::v550>::opcode;
            auto           judged  = std::make_shared<bool>(false);
            bot->send(*bot->make<game_reqs::loot>(boost));
            auto ticket = bot->ask();
            std::ignore = co_await bot->first_of(
                {ITEM, game_resp::update<fb::protocol::CLIENT_VERSION::v550>::opcode, MESSAGE, SYNCED},
                bot->make<game_reqs::self_info>().get(),
                [bot, money, refusal, picked, heard, judged, ticket](uint8_t opcode, const fb::protocol::header& header) {
                    if (opcode == SYNCED)
                        return *heard = bot->answered(ticket);

                    auto refused = opcode == MESSAGE && refusal.contains(static_cast<const game_resp::message&>(header).text);
                    auto gained  = opcode == ITEM || (opcode != MESSAGE && bot->money() != money);
                    if (*judged == false && (refused || gained))
                    {
                        *judged = true;
                        *picked = gained;
                    }
                    return false;
                },
                LOOT_TIMEOUT);
        }
        catch (const std::exception&)
        { }
    };
    builder.resume = [lua, picked, heard]() -> async::task<int> {
        lua->pushboolean(*picked);
        lua->pushboolean(*picked || *heard);
        co_return 2;
    };
    return builder.run();
}

int builtin::brain::builtin_sync(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto timeout  = std::chrono::milliseconds(static_cast<int64_t>(std::ceil(lua_tonumber(L, 3))));
    auto synced   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder();
    builder.yield = [bot = bot.shared(), timeout, synced]() -> async::task<void> {
        *synced = co_await bot->sync(timeout);
    };
    builder.resume = [lua, synced]() -> async::task<int> {
        lua->pushboolean(*synced);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_watch(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto oid      = static_cast<uint32_t>(lua_tointeger(L, 3));
    auto timeout  = std::chrono::milliseconds(static_cast<int64_t>(std::ceil(lua_tonumber(L, 4))));
    auto changed  = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot = bot.shared(), oid, timeout, changed]() -> async::task<void> {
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
    };
    builder.resume = [lua, changed]() -> async::task<int> {
        lua->pushboolean(*changed);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_idle(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    brain->idle(bot->id, lua->tostring(3), lua_toboolean(L, 4) != 0);
    return 0;
}

int builtin::brain::builtin_idling(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        auto paused = mind.paused.value_or(fb::bot::brain::pause{std::format("{}/{}", mind.current.task, mind.current.reason), false});
        return std::pair{paused, std::chrono::duration_cast<std::chrono::milliseconds>(fb::bot::brain::clock::now() - (paused.awaits ? paused.since : mind.acted)).count()};
    });
    if (found.has_value() == false)
        return 0;

    lua_newtable(L);
    lua->pushstring(found->first.reason);
    lua_setfield(L, -2, "reason");
    lua_pushboolean(L, found->first.awaits);
    lua_setfield(L, -2, "awaits");
    lua_pushnumber(L, static_cast<lua_Number>(found->second));
    lua_setfield(L, -2, "span");
    return 1;
}

int builtin::brain::builtin_falls(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = brain->read(bot->id, [](const fb::bot::brain::mind& mind) {
        return mind.falls;
    });
    lua_pushinteger(L, static_cast<lua_Integer>(found.value_or(0)));
    return 1;
}

int builtin::brain::builtin_activities(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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

int builtin::brain::builtin_mend(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot != nullptr)
        bot->mend();
    return 0;
}

int builtin::brain::builtin_worn(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    using ITEM_TYPE = fb::model::enum_value::ITEM_TYPE;
    auto slots      = std::array{ITEM_TYPE::WEAPON, ITEM_TYPE::ARMOR, ITEM_TYPE::SHIELD, ITEM_TYPE::HELMET, ITEM_TYPE::RING, ITEM_TYPE::RING, ITEM_TYPE::AUXILIARY, ITEM_TYPE::AUXILIARY};
    auto taken      = std::map<ITEM_TYPE, size_t>{};
    auto index      = lua_Integer{1};
    lua->new_table();
    for (auto type : slots)
    {
        auto worn = bot->gear(type);
        auto nth  = taken[type]++;
        lua->new_table();
        lua->pushstring("type");
        lua->pushstring(fb::model::enum_value::enum_tostring(type));
        lua->settable(-3);
        lua->pushstring("names");
        lua->new_table();
        if (nth < worn.size())
        {
            lua->pushstring(worn.at(nth));
            lua_rawseti(L, -2, 1);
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
    lua->pushstring("trade");
    lua->pushboolean(model->trade);
    lua->settable(-3);
    auto equipment = dynamic_cast<const fb::model::equipment*>(model);
    if (equipment != nullptr)
    {
        lua->pushstring("defense");
        lua->pushinteger(equipment->defense);
        lua->settable(-3);
        lua->pushstring("hp");
        lua->pushinteger(equipment->base_hp);
        lua->settable(-3);
        lua->pushstring("mp");
        lua->pushinteger(equipment->base_mp);
        lua->settable(-3);
        lua->pushstring("hit");
        lua->pushinteger(equipment->hit);
        lua->settable(-3);
        lua->pushstring("bonus");
        lua->pushinteger(equipment->damage);
        lua->settable(-3);
        lua->pushstring("durability");
        lua->pushinteger(equipment->durability);
        lua->settable(-3);
        lua->pushstring("needs");
        lua->new_table();
        for (auto& condition : model->condition)
        {
            switch (condition.header)
            {
            case fb::model::enum_value::DSL::level:
                lua->pushstring("level");
                lua->pushinteger(fb::model::dsl::level(condition.params).min.value_or(0));
                lua->settable(-3);
                break;

            case fb::model::enum_value::DSL::strength:
                lua->pushstring("str");
                lua->pushinteger(fb::model::dsl::strength(condition.params).value);
                lua->settable(-3);
                break;

            case fb::model::enum_value::DSL::dexterity:
                lua->pushstring("dex");
                lua->pushinteger(fb::model::dsl::dexterity(condition.params).value);
                lua->settable(-3);
                break;

            case fb::model::enum_value::DSL::intelligence:
                lua->pushstring("int");
                lua->pushinteger(fb::model::dsl::intelligence(condition.params).value);
                lua->settable(-3);
                break;

            case fb::model::enum_value::DSL::promotion:
                lua->pushstring("promotion");
                lua->pushinteger(fb::model::dsl::promotion(condition.params).value);
                lua->settable(-3);
                break;

            case fb::model::enum_value::DSL::class_t:
                lua->pushstring("class");
                lua->pushstring(fb::model::enum_value::enum_tostring(fb::model::dsl::class_t(condition.params).value));
                lua->settable(-3);
                break;

            case fb::model::enum_value::DSL::gender:
                lua->pushstring("gender");
                lua->pushstring(fb::model::enum_value::enum_tostring(fb::model::dsl::gender(condition.params).value));
                lua->settable(-3);
                break;

            default:
                break;
            }
        }
        lua->settable(-3);
        lua->pushstring("repair");
        lua_pushnumber(L, equipment->repair.value_or(0));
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

int builtin::brain::builtin_items(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto  models = fb::model::table::item;
    auto& atlas  = fb::bot::atlas::get();
    auto  native = atlas.drops(bot->map());
    auto  index  = lua_Integer{1};
    lua->new_table();
    for (auto& [oid, entry] : bot->sight.entries())
    {
        if (entry.look < fb::bot::game_bot::sight::ITEM_LOOK)
            continue;

        auto alike = [&models, &entry](const std::unordered_set<uint32_t>* among) {
            auto found = std::vector<std::string>{};
            for (auto& [id, model] : models)
            {
                if (model.look == entry.look && model.color == entry.color && (among == nullptr || among->contains(id)))
                    found.push_back(fb::model::text(model.name));
            }
            return found;
        };
        auto fallen = bot->sight.fallen(entry.position);
        auto killed = fallen != nullptr ? atlas.drops(bot->map(), fallen->look, fallen->color) : std::unordered_set<uint32_t>{};
        auto known  = entry.name;
        if (known.empty())
            known = fb::bot::crew::herd::litter_name(bot->id, oid, entry.position.x, entry.position.y, entry.look, entry.color);
        auto names = known.empty() ? alike(&killed) : std::vector<std::string>{known};
        if (names.empty())
            names = alike(&native);
        if (names.empty())
            names = alike(nullptr);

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
        for (auto i = size_t{0}; i < names.size(); i++)
        {
            lua->pushstring(names.at(i));
            lua_rawseti(L, -2, static_cast<lua_Integer>(i + 1));
        }
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_occupy(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::brain::post(bot->name(), bot->map(), bot->oid(), fb::lua::value::copy_data(L, 3));
    return 0;
}

int builtin::brain::builtin_roster(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto listed = lua_istable(L, 3);
    auto names  = std::vector<std::string>{};
    if (listed)
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TSTRING; i++)
        {
            names.push_back(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }

    lua->new_table();
    auto index = lua_Integer{1};
    for (auto& [name, entry] : listed ? fb::bot::brain::roster(names) : fb::bot::brain::roster(bot->name()))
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
        mover.start = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
        lua_pop(L, 2);
        lua_getfield(L, -1, "gx");
        lua_getfield(L, -2, "gy");
        if (lua_isinteger(L, -2) && lua_isinteger(L, -1))
            mover.goal = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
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
            blocked.insert((static_cast<uint32_t>(lua_tointeger(L, -1)) << 16) | static_cast<uint32_t>(lua_tointeger(L, -2)));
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
            moves.steps.emplace_back(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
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
        at.going = atlas::position(static_cast<uint16_t>(lua_tointeger(L, -2)), static_cast<uint16_t>(lua_tointeger(L, -1)));
    lua_pop(L, 2);
    fb::bot::brain::present(name, at);
    return 0;
}

int builtin::brain::builtin_seek(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto crew = std::vector<std::string>{};
    for (auto at = lua_Integer{1}; lua_istable(L, 3) && at <= static_cast<lua_Integer>(lua_rawlen(L, 3)); at++)
    {
        lua_rawgeti(L, 3, at);
        crew.push_back(lua->tostring(-1));
        lua_pop(L, 1);
    }

    if (lua_istable(L, 4) == false)
    {
        fb::bot::brain::seek(bot->name(), crew, std::nullopt);
        return 0;
    }

    auto  posted  = fb::bot::brain::advert{};
    auto& members = posted.members;
    auto  count   = static_cast<lua_Integer>(lua_rawlen(L, 4));
    posted.names  = crew;
    for (auto index = lua_Integer{1}; index <= count; index++)
    {
        lua_rawgeti(L, 4, index);
        lua_getfield(L, -1, "name");
        lua_getfield(L, -2, "class");
        lua_getfield(L, -3, "promotion");
        lua_getfield(L, -4, "level");
        lua_getfield(L, -5, "max_hp");
        lua_getfield(L, -6, "max_mp");
        auto& member = members.emplace_back(fb::bot::brain::seeker{lua->tostring(-6),
                                                                   lua->tostring(-5),
                                                                   static_cast<uint8_t>(lua_tointeger(L, -4)),
                                                                   static_cast<uint32_t>(lua_tointeger(L, -3)),
                                                                   static_cast<uint32_t>(lua_tointeger(L, -2)),
                                                                   static_cast<uint32_t>(lua_tointeger(L, -1))});
        lua_pop(L, 6);
        auto integer = [L](const char* key) {
            lua_getfield(L, -1, key);
            auto value = lua_tonumber(L, -1);
            lua_pop(L, 1);
            return value;
        };
        member.defense = static_cast<int32_t>(integer("defense"));
        member.hit     = static_cast<int32_t>(integer("hit"));
        member.dam     = static_cast<int32_t>(integer("dam"));
        member.wit     = static_cast<int32_t>(integer("int"));
        member.sip     = integer("sip");
        member.map     = static_cast<uint16_t>(integer("map"));
        member.x       = static_cast<uint16_t>(integer("x"));
        member.y       = static_cast<uint16_t>(integer("y"));
        lua_getfield(L, -1, "passes");
        member.passes = lua_toboolean(L, -1) != 0;
        lua_pop(L, 1);
        lua_getfield(L, -1, "armed");
        member.armed = lua_toboolean(L, -1) != 0;
        lua_pop(L, 1);
        lua_getfield(L, -1, "weapon");
        if (lua_isstring(L, -1))
            member.weapon = lua->tostring(-1);
        lua_pop(L, 1);
        lua_getfield(L, -1, "spells");
        for (auto at = lua_Integer{1}; lua_istable(L, -1) && at <= static_cast<lua_Integer>(lua_rawlen(L, -1)); at++)
        {
            lua_rawgeti(L, -1, at);
            lua_getfield(L, -1, "name");
            lua_getfield(L, -2, "slot");
            member.spells.emplace_back(lua->tostring(-2), static_cast<uint8_t>(lua_tointeger(L, -1)));
            lua_pop(L, 3);
        }
        lua_pop(L, 1);
        lua_getfield(L, -1, "buffs");
        for (auto at = lua_Integer{1}; lua_istable(L, -1) && at <= static_cast<lua_Integer>(lua_rawlen(L, -1)); at++)
        {
            lua_rawgeti(L, -1, at);
            member.buffs.push_back(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 2);
    }
    if (lua_istable(L, 5))
    {
        lua_getfield(L, 5, "ground");
        if (lua_isstring(L, -1))
            posted.ground = lua->tostring(-1);
        lua_pop(L, 1);
        lua_getfield(L, 5, "open");
        posted.open = static_cast<uint32_t>(lua_tointeger(L, -1));
        lua_pop(L, 1);
        lua_getfield(L, 5, "barred");
        for (auto at = lua_Integer{1}; lua_istable(L, -1) && at <= static_cast<lua_Integer>(lua_rawlen(L, -1)); at++)
        {
            lua_rawgeti(L, -1, at);
            posted.barred.push_back(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }
    fb::bot::brain::seek(bot->name(), crew, std::move(posted));
    return 0;
}

int builtin::brain::builtin_seekers(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    lua->new_table();
    auto index = lua_Integer{1};
    auto own   = std::optional<uint64_t>{};
    for (auto& [name, entry] : fb::bot::brain::seekers())
    {
        if (name == bot->name())
        {
            own = entry.since;
            continue;
        }

        lua->new_table();
        lua->pushstring("name");
        lua->pushstring(name);
        lua->settable(-3);
        lua->pushstring("ground");
        lua->pushstring(entry.ground);
        lua->settable(-3);
        lua_pushinteger(L, entry.open);
        lua_setfield(L, -2, "open");
        lua_pushnumber(L, static_cast<lua_Number>(entry.since));
        lua_setfield(L, -2, "since");
        lua->pushstring("barred");
        lua->new_table();
        auto mark = lua_Integer{1};
        for (auto& barred : entry.barred)
        {
            lua->pushstring(barred);
            lua_rawseti(L, -2, mark++);
        }
        lua->settable(-3);
        lua->pushstring("names");
        lua->new_table();
        auto order = lua_Integer{1};
        for (auto& member : entry.names)
        {
            lua->pushstring(member);
            lua_rawseti(L, -2, order++);
        }
        lua->settable(-3);
        lua->pushstring("members");
        lua->new_table();
        auto slot = lua_Integer{1};
        for (auto& member : entry.members)
        {
            lua->new_table();
            lua->pushstring("name");
            lua->pushstring(member.name);
            lua->settable(-3);
            lua->pushstring("class");
            lua->pushstring(member.cls);
            lua->settable(-3);
            lua->pushstring("promotion");
            lua->pushinteger(member.promotion);
            lua->settable(-3);
            lua->pushstring("level");
            lua->pushinteger(member.level);
            lua->settable(-3);
            lua->pushstring("max_hp");
            lua->pushinteger(member.max_hp);
            lua->settable(-3);
            lua->pushstring("max_mp");
            lua->pushinteger(member.max_mp);
            lua->settable(-3);
            lua_pushinteger(L, member.defense);
            lua_setfield(L, -2, "defense");
            lua_pushinteger(L, member.hit);
            lua_setfield(L, -2, "hit");
            lua_pushinteger(L, member.dam);
            lua_setfield(L, -2, "dam");
            lua_pushinteger(L, member.wit);
            lua_setfield(L, -2, "int");
            lua_pushnumber(L, member.sip);
            lua_setfield(L, -2, "sip");
            lua_pushboolean(L, member.passes);
            lua_setfield(L, -2, "passes");
            lua_pushinteger(L, member.map);
            lua_setfield(L, -2, "map");
            lua_pushinteger(L, member.x);
            lua_setfield(L, -2, "x");
            lua_pushinteger(L, member.y);
            lua_setfield(L, -2, "y");
            lua_pushboolean(L, member.armed);
            lua_setfield(L, -2, "armed");
            if (member.weapon.empty() == false)
            {
                lua->pushstring("weapon");
                lua->pushstring(member.weapon);
                lua->settable(-3);
            }
            lua->pushstring("spells");
            lua->new_table();
            auto at = lua_Integer{1};
            for (auto& [spell, learned] : member.spells)
            {
                lua->new_table();
                lua->pushstring("name");
                lua->pushstring(spell);
                lua->settable(-3);
                lua_pushinteger(L, learned);
                lua_setfield(L, -2, "slot");
                lua_rawseti(L, -2, at++);
            }
            lua->settable(-3);
            lua->pushstring("buffs");
            lua->new_table();
            at = 1;
            for (auto& buff : member.buffs)
            {
                lua->pushstring(buff);
                lua_rawseti(L, -2, at++);
            }
            lua->settable(-3);
            lua_rawseti(L, -2, slot++);
        }
        lua->settable(-3);
        lua_rawseti(L, -2, index++);
    }
    if (own.has_value())
    {
        lua_pushnumber(L, static_cast<lua_Number>(own.value()));
        return 2;
    }
    return 1;
}

int builtin::brain::builtin_join(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto seen = std::vector<std::string>{};
    if (lua_istable(L, 4))
    {
        for (auto i = lua_Integer{1}; lua_rawgeti(L, 4, i) == LUA_TSTRING; i++)
        {
            seen.push_back(lua->tostring(-1));
            lua_pop(L, 1);
        }
        lua_pop(L, 1);
    }
    lua->pushboolean(fb::bot::brain::join(bot->name(), lua->tostring(3), seen));
    return 1;
}

int builtin::brain::builtin_settle(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::brain::settle(bot->name());
    return 0;
}

int builtin::brain::builtin_forsake(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::brain::forsake(bot->name());
    return 0;
}

int builtin::brain::builtin_pact(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto found = fb::bot::brain::bound(bot->name());
    if (found.has_value() == false)
        return 0;

    lua->new_table();
    lua->pushstring("name");
    lua->pushstring(found->name);
    lua->settable(-3);
    lua->pushstring("held");
    lua->pushboolean(found->held);
    lua->settable(-3);
    lua->pushstring("age");
    lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - found->since).count());
    lua->settable(-3);
    return 1;
}

int builtin::brain::builtin_reserved(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    lua->new_table();
    auto index = lua_Integer{1};
    for (auto& name : fb::bot::brain::reserved(bot->name()))
    {
        lua->pushstring(name);
        lua_rawseti(L, -2, index++);
    }
    return 1;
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

int builtin::brain::builtin_demands(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot    = lua->tolocal<fb::bot::game_bot>(2);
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

int builtin::brain::builtin_recall(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto destination = builtin::brain::read_destination(L, 3);
    auto detour      = builtin::brain::read_detour(L, 4);
    auto result      = std::make_shared<fb::bot::brain::event>();

    auto builder  = lua->new_co_builder();
    builder.yield = [brain, bot = bot.shared(), destination, detour, result]() -> async::task<void> {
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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
        lua->pushstring(model != nullptr ? fb::model::text(model->name) : std::string{});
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
        if (entry.acted.has_value())
        {
            lua->pushstring("acted");
            lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(entry.acted.value().time_since_epoch()).count());
            lua->settable(-3);
        }
        if (model != nullptr)
            builtin::brain::push_mob(L, *model);
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

static std::vector<fb::bot::crew::herd::sighting> sightings(fb::bot::game_bot& bot)
{
    thread_local auto known  = std::unordered_map<uint64_t, const fb::model::mob*>{};
    auto&             atlas  = atlas::get();
    auto              mobs   = fb::model::table::mob;
    auto              map    = bot.map();
    auto              result = std::vector<fb::bot::crew::herd::sighting>{};
    for (auto& [oid, entry] : bot.sight.entries())
    {
        if (entry.look >= game_bot::sight::ITEM_LOOK || entry.name.empty() == false)
            continue;

        auto key   = (static_cast<uint64_t>(map) << 32) | (static_cast<uint64_t>(entry.look) << 8) | entry.color;
        auto found = known.find(key);
        if (found == known.end())
        {
            auto id = atlas.mob(map, entry.look, entry.color);
            found   = known.emplace(key, id.has_value() ? mobs->find(id.value()) : nullptr).first;
        }

        auto model = found->second;
        if (model == nullptr)
            continue;

        auto& sight  = result.emplace_back();
        sight.oid    = oid;
        sight.kind   = model->id;
        sight.model  = model;
        sight.x      = entry.position.x;
        sight.y      = entry.position.y;
        sight.max_hp = model->hp;
        sight.hp     = static_cast<int64_t>(std::floor(model->hp * (entry.percent / 100.0)));
        sight.damage = model->damage.max;
        sight.speed  = std::chrono::duration_cast<std::chrono::milliseconds>(static_cast<std::chrono::microseconds>(model->speed)).count();
        sight.shown  = std::chrono::duration_cast<std::chrono::milliseconds>(entry.shown.time_since_epoch()).count();
        if (entry.acted.has_value())
            sight.acted = std::chrono::duration_cast<std::chrono::milliseconds>(entry.acted.value().time_since_epoch()).count();
        if (entry.direction.has_value())
            sight.face = static_cast<int>(entry.direction.value()) + 1;
        for (const auto& [effect, at] : entry.effects)
            sight.effects.insert_or_assign(static_cast<int>(effect), std::chrono::duration_cast<std::chrono::milliseconds>(at.time_since_epoch()).count());
        for (const auto& [effect, at] : entry.chants)
            sight.chants.insert_or_assign(static_cast<int>(effect), std::chrono::duration_cast<std::chrono::milliseconds>(at.time_since_epoch()).count());
    }
    return result;
}

int builtin::brain::builtin_herd(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto crew = std::vector<std::string>{};
    for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TSTRING; i++)
    {
        auto size = size_t{0};
        auto text = lua_tolstring(L, -1, &size);
        crew.emplace_back(text, size);
        lua_pop(L, 1);
    }
    lua_pop(L, 1);

    auto found = fb::bot::crew::herd::attend(bot->id, std::move(crew), bot->map(), static_cast<int64_t>(lua_tointeger(L, 4)), static_cast<int64_t>(lua_tointeger(L, 5)), sightings(*bot));
    lua_createtable(L, 0, static_cast<int>(found.watched.size()));
    for (auto& mob : found.watched)
    {
        lua_createtable(L, 0, 15);
        lua_pushinteger(L, mob.seen.kind);
        lua_setfield(L, -2, "id");
        lua_pushinteger(L, mob.seen.x);
        lua_setfield(L, -2, "x");
        lua_pushinteger(L, mob.seen.y);
        lua_setfield(L, -2, "y");
        if (mob.seen.face.has_value())
        {
            lua_pushinteger(L, mob.seen.face.value());
            lua_setfield(L, -2, "face");
        }
        lua_pushinteger(L, mob.seen.hp);
        lua_setfield(L, -2, "hp");
        lua_pushinteger(L, mob.seen.max_hp);
        lua_setfield(L, -2, "max_hp");
        if (mob.seen.model != nullptr)
            push_mob(L, *mob.seen.model);
        lua_pushinteger(L, mob.seen.hp);
        lua_setfield(L, -2, "hp");
        lua_pushinteger(L, mob.acted);
        lua_setfield(L, -2, "acted");
        lua_pushinteger(L, mob.period);
        lua_setfield(L, -2, "period");
        lua_pushinteger(L, mob.lag);
        lua_setfield(L, -2, "lag");

        lua_createtable(L, 0, static_cast<int>(mob.seen.effects.size()));
        for (auto& [effect, at] : mob.seen.effects)
        {
            lua_pushinteger(L, at);
            lua_rawseti(L, -2, effect);
        }
        lua_setfield(L, -2, "effects");

        lua_createtable(L, 0, static_cast<int>(mob.chants.size()));
        for (auto& [effect, chant] : mob.chants)
        {
            lua_createtable(L, 0, 2);
            lua_pushinteger(L, chant.at);
            lua_setfield(L, -2, "at");
            if (chant.before.has_value())
            {
                lua_pushinteger(L, chant.before.value());
                lua_setfield(L, -2, "before");
            }
            lua_rawseti(L, -2, effect);
        }
        lua_setfield(L, -2, "chants");

        lua_createtable(L, 0, static_cast<int>(mob.hexes.size()));
        for (auto& [spell, hex] : mob.hexes)
        {
            lua_pushlstring(L, spell.data(), spell.size());
            lua_createtable(L, 0, 3);
            lua_pushboolean(L, hex.laid);
            lua_setfield(L, -2, "laid");
            lua_pushinteger(L, hex.at);
            lua_setfield(L, -2, "at");
            if (hex.laid)
            {
                lua_pushinteger(L, hex.ends);
                lua_setfield(L, -2, "ends");
            }
            lua_settable(L, -3);
        }
        lua_setfield(L, -2, "hexes");

        lua_createtable(L, 0, static_cast<int>(mob.dealt.size()));
        for (auto& [by, amount] : mob.dealt)
        {
            lua_pushinteger(L, amount);
            lua_rawseti(L, -2, by);
        }
        lua_setfield(L, -2, "dealt");
        lua_rawseti(L, -2, mob.seen.oid);
    }

    lua_createtable(L, 0, static_cast<int>(found.unseen.size()));
    for (auto oid : found.unseen)
    {
        lua_pushboolean(L, true);
        lua_rawseti(L, -2, oid);
    }

    lua_createtable(L, static_cast<int>(found.fallen.size()), 0);
    for (auto i = size_t{0}; i < found.fallen.size(); i++)
    {
        lua_createtable(L, 0, 3);
        lua_pushinteger(L, found.fallen[i].oid);
        lua_setfield(L, -2, "oid");
        lua_pushinteger(L, found.fallen[i].kind);
        lua_setfield(L, -2, "id");
        lua_pushinteger(L, found.fallen[i].at);
        lua_setfield(L, -2, "at");
        lua_rawseti(L, -2, static_cast<lua_Integer>(i) + 1);
    }
    return 3;
}

int builtin::brain::builtin_hoard(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr || lua_istable(L, 6) == 0)
        return 0;

    auto crew = std::vector<std::string>{};
    for (auto i = lua_Integer{1}; lua_rawgeti(L, 3, i) == LUA_TSTRING; i++)
    {
        auto size = size_t{0};
        auto text = lua_tolstring(L, -1, &size);
        crew.emplace_back(text, size);
        lua_pop(L, 1);
    }
    lua_pop(L, 1);

    auto number = [L](int index, const char* field) {
        lua_getfield(L, index, field);
        auto value = lua_tointeger(L, -1);
        lua_pop(L, 1);
        return value;
    };

    auto seen = fb::bot::crew::hoard::watch{};
    lua_getfield(L, 6, "name");
    auto size = size_t{0};
    auto text = lua_tolstring(L, -1, &size);
    if (text != nullptr)
        seen.name.assign(text, size);
    lua_pop(L, 1);
    seen.x       = static_cast<uint16_t>(number(6, "x"));
    seen.y       = static_cast<uint16_t>(number(6, "y"));
    seen.reach_x = static_cast<uint16_t>(number(6, "reach_x"));
    seen.reach_y = static_cast<uint16_t>(number(6, "reach_y"));

    lua_getfield(L, 6, "found");
    for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) == LUA_TTABLE; i++)
    {
        auto  entry  = lua_gettop(L);
        auto& report = seen.found.emplace_back();
        report.oid   = static_cast<uint32_t>(number(entry, "oid"));
        report.x     = static_cast<uint16_t>(number(entry, "x"));
        report.y     = static_cast<uint16_t>(number(entry, "y"));
        report.price = static_cast<int64_t>(number(entry, "price"));
        report.worth = static_cast<int64_t>(number(entry, "worth"));
        lua_getfield(L, entry, "oids");
        for (auto n = lua_Integer{1}; lua_rawgeti(L, -1, n) == LUA_TNUMBER; n++)
        {
            report.oids.push_back(static_cast<uint32_t>(lua_tointeger(L, -1)));
            lua_pop(L, 1);
        }
        lua_pop(L, 3);
    }
    lua_pop(L, 2);

    lua_getfield(L, 6, "tiles");
    for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) == LUA_TTABLE; i++)
    {
        auto entry = lua_gettop(L);
        seen.tiles.push_back(fb::bot::crew::hoard::tile(static_cast<uint16_t>(number(entry, "x")), static_cast<uint16_t>(number(entry, "y"))));
        lua_pop(L, 1);
    }
    lua_pop(L, 2);

    auto piles = fb::bot::crew::hoard::attend(bot->id, std::move(crew), bot->map(), static_cast<int64_t>(lua_tointeger(L, 4)), static_cast<int64_t>(lua_tointeger(L, 5)), seen);
    lua_createtable(L, static_cast<int>(piles.size()), 0);
    auto at = lua_Integer{0};
    for (auto& pile : piles)
    {
        lua_createtable(L, 0, 9);
        lua_pushinteger(L, pile.oid);
        lua_setfield(L, -2, "oid");
        lua_pushinteger(L, pile.x);
        lua_setfield(L, -2, "x");
        lua_pushinteger(L, pile.y);
        lua_setfield(L, -2, "y");
        lua_pushinteger(L, pile.price);
        lua_setfield(L, -2, "price");
        lua_pushinteger(L, pile.worth);
        lua_setfield(L, -2, "worth");
        lua_pushinteger(L, pile.since);
        lua_setfield(L, -2, "since");
        lua_createtable(L, static_cast<int>(pile.oids.size()), 0);
        auto n = lua_Integer{0};
        for (auto oid : pile.oids)
        {
            lua_pushinteger(L, oid);
            lua_rawseti(L, -2, ++n);
        }
        lua_setfield(L, -2, "oids");
        lua_rawseti(L, -2, ++at);
    }
    return 1;
}

int builtin::brain::builtin_picked(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    fb::bot::crew::hoard::picked(bot->id, static_cast<uint32_t>(lua_tointeger(L, 3)));
    return 0;
}

int builtin::brain::builtin_casting(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr || lua_isstring(L, 4) == 0)
        return 0;

    auto size = size_t{0};
    auto text = lua_tolstring(L, 4, &size);
    fb::bot::crew::herd::casting(bot->id, static_cast<uint32_t>(lua_tointeger(L, 3)), std::string(text, size), static_cast<int64_t>(lua_tointeger(L, 5)));
    return 0;
}

int builtin::brain::builtin_laid(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr || lua_isstring(L, 4) == 0)
        return 0;

    auto size = size_t{0};
    auto text = lua_tolstring(L, 4, &size);
    fb::bot::crew::herd::laid(bot->id, static_cast<uint32_t>(lua_tointeger(L, 3)), std::string(text, size), static_cast<int64_t>(lua_tointeger(L, 5)));
    return 0;
}

static std::unordered_map<uint32_t, int64_t> amounts(lua_State* L, int index)
{
    auto result = std::unordered_map<uint32_t, int64_t>{};
    if (lua_istable(L, index) == false)
        return result;

    lua_pushnil(L);
    while (lua_next(L, index) != 0)
    {
        if (lua_isinteger(L, -2) && lua_isnumber(L, -1))
            result.insert_or_assign(static_cast<uint32_t>(lua_tointeger(L, -2)), static_cast<int64_t>(lua_tonumber(L, -1)));
        lua_pop(L, 1);
    }
    return result;
}

int builtin::brain::builtin_dealt(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot != nullptr)
        fb::bot::crew::herd::dealt(bot->id, bot->oid(), amounts(L, 3));
    return 0;
}

int builtin::brain::builtin_prey(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    thread_local auto known = std::unordered_map<uint64_t, const fb::model::mob*>{};
    auto&             atlas = atlas::get();
    auto              mobs  = fb::model::table::mob;
    auto              map   = bot->map();
    auto              index = lua_Integer{1};
    lua_newtable(L);
    for (auto& [oid, entry] : bot->sight.entries())
    {
        if (entry.look >= game_bot::sight::ITEM_LOOK || entry.name.empty() == false)
            continue;

        auto key   = (static_cast<uint64_t>(map) << 32) | (static_cast<uint64_t>(entry.look) << 8) | entry.color;
        auto found = known.find(key);
        if (found == known.end())
        {
            auto id = atlas.mob(map, entry.look, entry.color);
            found   = known.emplace(key, id.has_value() ? mobs->find(id.value()) : nullptr).first;
        }

        auto model = found->second;
        if (model == nullptr)
            continue;

        lua_createtable(L, 0, 10);
        lua_pushinteger(L, oid);
        lua_setfield(L, -2, "oid");
        lua_pushinteger(L, model->id);
        lua_setfield(L, -2, "id");
        lua_pushinteger(L, entry.position.x);
        lua_setfield(L, -2, "x");
        lua_pushinteger(L, entry.position.y);
        lua_setfield(L, -2, "y");
        lua_pushnumber(L, entry.percent / 100.0);
        lua_setfield(L, -2, "ratio");
        if (entry.acted.has_value())
        {
            lua_pushinteger(L, std::chrono::duration_cast<std::chrono::milliseconds>(entry.acted.value().time_since_epoch()).count());
            lua_setfield(L, -2, "acted");
        }
        if (entry.effects.empty() == false)
        {
            lua_createtable(L, 0, static_cast<int>(entry.effects.size()));
            for (const auto& [effect, at] : entry.effects)
            {
                lua_pushinteger(L, std::chrono::duration_cast<std::chrono::milliseconds>(at.time_since_epoch()).count());
                lua_rawseti(L, -2, effect);
            }
            lua_setfield(L, -2, "effects");
        }
        if (entry.direction.has_value())
        {
            lua_pushinteger(L, static_cast<int>(entry.direction.value()) + 1);
            lua_setfield(L, -2, "face");
        }

        lua_pushinteger(L, model->hp);
        lua_setfield(L, -2, "hp");
        lua_pushinteger(L, model->damage.max);
        lua_setfield(L, -2, "damage");
        lua_pushinteger(L, std::chrono::duration_cast<std::chrono::milliseconds>(static_cast<std::chrono::microseconds>(model->speed)).count());
        lua_setfield(L, -2, "speed");
        lua_rawseti(L, -2, index++);
    }
    return 1;
}

int builtin::brain::builtin_occupied(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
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
    lua->pushinteger(model.defense);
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
    lua->pushstring("spell_resists");
    lua->new_table();
    for (auto& [id, value] : model.spell_resist)
    {
        auto spell = fb::model::table::spell->find(id);
        if (spell == nullptr)
            continue;

        lua->pushstring(fb::model::text(spell->name));
        lua_pushnumber(L, value);
        lua->settable(-3);
    }
    lua->settable(-3);
    lua->pushstring("attack");
    lua->pushstring(fb::model::enum_value::enum_tostring(model.attack_type));
    lua->settable(-3);
    lua->pushstring("speed");
    lua->pushinteger(std::chrono::duration_cast<std::chrono::milliseconds>(static_cast<std::chrono::microseconds>(model.speed)).count());
    lua->settable(-3);
}

int builtin::brain::builtin_links(lua_State* L)
{
    if (lua_isinteger(L, 2) == false)
        return 0;

    auto map = static_cast<uint16_t>(lua_tointeger(L, 2));
    auto hop = lua_Integer{1};
    lua_newtable(L);
    for (auto& warp : atlas::get().warps(map))
    {
        if (warp.world != atlas::NO_WORLD || warp.passage)
            continue;

        lua_pushinteger(L, warp.dest);
        lua_rawseti(L, -2, hop++);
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
        if (warp.world != atlas::NO_WORLD || warp.passage)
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
    lua->pushstring("hunting");
    lua->pushboolean(model != nullptr && ENUM_IN(model->option, fb::model::enum_value::MAP_OPTION::HUNTING_GROUND));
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
        goals.push_back(goal{static_cast<int32_t>(lua_tointeger(L, -3)), static_cast<int32_t>(lua_tointeger(L, -2)), static_cast<int32_t>(lua_tointeger(L, -1))});
        lua_pop(L, 4);
    }
    lua_pop(L, 1);

    auto found   = std::vector<int64_t>(goals.size(), -1);
    auto left    = goals.size();
    auto start   = atlas::position(static_cast<uint16_t>(lua_tointeger(L, 3)), static_cast<uint16_t>(lua_tointeger(L, 4)));
    auto size    = static_cast<size_t>(grid->width) * grid->height;
    auto steps   = std::vector<int32_t>(size, -1);
    auto avoided = std::vector<bool>(size, false);
    auto warped  = std::vector<bool>(size, false);
    auto queue   = std::vector<atlas::position>{};
    for (const auto& warp : atlas::get().warps(map))
    {
        if (warp.passage == false && warp.before.x < grid->width && warp.before.y < grid->height)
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
        for (auto direction : {atlas::DIRECTION::TOP, atlas::DIRECTION::RIGHT, atlas::DIRECTION::BOTTOM, atlas::DIRECTION::LEFT})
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

int builtin::brain::builtin_jump(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto name    = std::string(lua->tostring(3));
    auto item    = bot->get_item_slot_by_name(name);
    auto slot    = bot->get_spell_slot_by_name(name);
    auto held    = bot->has_item(item);
    auto learned = held ? std::nullopt : bot->get_spell(slot);
    if (held == false && learned.has_value() == false)
    {
        lua->pushboolean(false);
        return 1;
    }

    auto request = held ? bot->make<game_reqs::item_active>(item)
                        : bot->make<game_reqs::spell_cast>(static_cast<fb::model::enum_value::SPELL_TYPE>(learned->type), slot, std::string{}, bot->oid(), bot->position());
    brain->act(bot->id, held ? "potion" : "cast");
    auto landed   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder();
    builder.yield = [bot = bot.shared(), request, landed]() -> async::task<void> {
        constexpr auto POSITION = game_resp::position::opcode;
        constexpr auto MAP      = game_resp::map_config<fb::protocol::CLIENT_VERSION::v550>::opcode;
        try
        {
            auto found = co_await bot->first_of({MAP, POSITION}, *request, JUMP_TIMEOUT);
            *landed    = found.first != 0;
        }
        catch (const std::exception&)
        { }
    };
    builder.resume = [lua, landed]() -> async::task<int> {
        lua->pushboolean(*landed);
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

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto slot    = static_cast<uint8_t>(lua_tointeger(L, 3));
    auto target  = lua_isnoneornil(L, 4) ? bot->oid() : static_cast<uint32_t>(lua_tointeger(L, 4));
    auto at      = lua_isnoneornil(L, 5) ? bot->position() : fb::model::point<uint16_t>{static_cast<uint16_t>(lua_tointeger(L, 5)), static_cast<uint16_t>(lua_tointeger(L, 6))};
    auto learned = bot->get_spell(slot);
    auto cast    = learned.has_value();
    if (cast)
    {
        bot->send(*bot->make<game_reqs::spell_cast>(static_cast<fb::model::enum_value::SPELL_TYPE>(learned->type), slot, std::string{}, target, at));
        brain->act(bot->id, "cast");
        brain->casting(bot->id);
    }

    lua->pushboolean(cast);
    return 1;
}

int builtin::brain::builtin_face(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    using DIRECTION = fb::model::enum_value::DIRECTION;
    auto here       = bot->position();
    auto dx         = static_cast<int>(lua_tointeger(L, 3)) - static_cast<int>(here.x);
    auto dy         = static_cast<int>(lua_tointeger(L, 4)) - static_cast<int>(here.y);
    auto direction  = dx < 0 ? DIRECTION::LEFT : dx > 0 ? DIRECTION::RIGHT
                                             : dy < 0   ? DIRECTION::TOP
                                                        : DIRECTION::BOTTOM;
    if (bot->direction() != direction)
    {
        bot->send(*bot->make<game_reqs::direction>(direction));
        bot->set_direction(direction);
    }

    lua->pushboolean(true);
    return 1;
}

int builtin::brain::builtin_step(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    using DIRECTION = fb::model::enum_value::DIRECTION;
    auto direction  = static_cast<DIRECTION>(lua_tointeger(L, 3));
    auto from       = bot->position();
    auto next       = from;
    switch (direction)
    {
    case DIRECTION::TOP:
        next.y--;
        break;
    case DIRECTION::BOTTOM:
        next.y++;
        break;
    case DIRECTION::LEFT:
        next.x--;
        break;
    case DIRECTION::RIGHT:
        next.x++;
        break;
    }

    bot->send(*bot->make<game_reqs::move>(direction, 0, from));
    bot->set_direction(direction);
    bot->set_position(next);
    brain->act(bot->id, "walk");
    lua->pushboolean(true);
    return 1;
}

int builtin::brain::builtin_unlatch(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto direction = static_cast<fb::model::enum_value::DIRECTION>(lua_tointeger(L, 3));
    auto opened    = std::make_shared<bool>(false);
    auto builder   = lua->new_co_builder();
    builder.yield  = [brain, bot = bot.shared(), direction, opened]() -> async::task<void> {
        *opened = co_await brain->unlatch(bot, direction);
    };
    builder.resume = [lua, opened]() -> async::task<int> {
        lua->pushboolean(*opened);
        co_return 1;
    };
    return builder.run();
}

int builtin::brain::builtin_swing(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    bot->send(*bot->make<game_reqs::attack>());
    brain->act(bot->id, "attack");
    brain->swinging(bot->id);
    lua->pushboolean(true);
    return 1;
}

int builtin::brain::builtin_use(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto brain = lua->touserdata<fb::bot::brain>(1);
    if (brain == nullptr)
        return 0;

    auto bot = lua->tolocal<fb::bot::game_bot>(2);
    if (bot == nullptr)
        return 0;

    auto slot = bot->get_item_slot_by_name(lua->tostring(3));
    auto used = bot->has_item(slot);
    if (used)
    {
        bot->send(*bot->make<game_reqs::item_active>(slot));
        brain->act(bot->id, "potion");
    }

    lua->pushboolean(used);
    return 1;
}
