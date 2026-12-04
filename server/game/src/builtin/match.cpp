#include <fb/game/builtin/match.h>

#include <fb/actor/lua.h>
#include <fb/game/character.h>
#include <fb/game/match.h>
#include <fb/game/server.h>

#include <cstdint>

using namespace fb::game;

// clang-format off
IMPLEMENT_LUA_EXTENSION(match, "fb.game.match")
{"id",            builtin::match::builtin_id},
{"type",          builtin::match::builtin_type},
{"state",         builtin::match::builtin_state},
{"wait",          builtin::match::builtin_wait},
{"duration",      builtin::match::builtin_duration},
{"remaining",     builtin::match::builtin_remaining},
{"finish",        builtin::match::builtin_finish},
{"members",       builtin::match::builtin_members},
{"member_count",  builtin::match::builtin_member_count},
{"expected",      builtin::match::builtin_expected},
{"map",           builtin::match::builtin_map},
{"team",          builtin::match::builtin_team},
{"teams",         builtin::match::builtin_teams},
END_LUA_EXTENSION;

IMPLEMENT_LUA_EXTENSION(match::team, "fb.game.match.team")
{"id",            builtin::match_team::builtin_id},
{"leader",        builtin::match_team::builtin_leader},
{"members",       builtin::match_team::builtin_members},
END_LUA_EXTENSION;
// clang-format on

int builtin::match::builtin_id(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    lua->pushinteger(static_cast<lua_Integer>(session->id()));
    return 1;
}

int builtin::match::builtin_type(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    lua->pushinteger(session->type());
    return 1;
}

int builtin::match::builtin_state(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    switch (session->state())
    {
    case MATCH_STATE::waiting:
        lua->pushstring("waiting");
        break;
    case MATCH_STATE::playing:
        lua->pushstring("playing");
        break;
    case MATCH_STATE::ending:
        lua->pushstring("ending");
        break;
    case MATCH_STATE::closed:
        lua->pushstring("closed");
        break;
    default:
        lua->pushstring("waiting");
        break;
    }

    return 1;
}

int builtin::match::builtin_wait(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    auto seconds = static_cast<uint32_t>(lua->tointeger(2));
    session->wait(seconds);
    return 0;
}

int builtin::match::builtin_duration(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    auto seconds = static_cast<uint32_t>(lua->tointeger(2));
    auto grace   = uint32_t{0};
    if (lua->argc() >= 3)
        grace = static_cast<uint32_t>(lua->tointeger(3));

    session->duration(seconds, grace);
    return 0;
}

int builtin::match::builtin_remaining(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    lua->pushinteger(session->remaining());
    return 1;
}

int builtin::match::builtin_finish(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    auto grace = uint32_t{0};
    if (lua->argc() >= 2)
        grace = static_cast<uint32_t>(lua->tointeger(2));

    session->finish(grace);
    return 0;
}

int builtin::match::builtin_members(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
    {
        lua->new_table();
        return 1;
    }

    auto members  = session->members();
    auto handles  = std::make_shared<std::vector<std::shared_ptr<fb::game::character>>>();
    auto builder  = lua->new_co_builder();
    builder.yield = [=]() -> async::task<void> {
        for (auto& member : members)
        {
            std::ignore = co_await member.enter([handles](fb::game::character& ch) {
                handles->push_back(ch.shared_from_this_as<fb::game::character>());
            });
        }
    };

    builder.resume = [=]() -> async::task<int> {
        lua->new_table();
        for (auto i = 0; i < static_cast<int>(handles->size()); i++)
        {
            lua->pushobject(*handles->at(i));
            lua->rawseti(-2, i + 1);
        }

        co_return 1;
    };

    return builder.run();
}

int builtin::match::builtin_member_count(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    lua->pushinteger(session->member_count());
    return 1;
}

int builtin::match::builtin_expected(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    lua->pushinteger(session->expected());
    return 1;
}

int builtin::match::builtin_map(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    auto model_id = static_cast<uint32_t>(lua->tointeger(2));
    auto map      = session->map(model_id);
    if (map == nullptr)
        lua->pushnil();
    else
        lua->pushobject(*map);

    return 1;
}

int builtin::match::builtin_team(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(2);
    if (ch.expired())
        return 0;

    auto team     = std::make_shared<std::shared_ptr<fb::game::match::team>>();
    auto builder  = lua->new_co_builder(ch);
    builder.yield = [=](fb::game::character& ch) -> async::task<void> {
        *team = session->find(ch);
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (*team == nullptr)
            lua->pushnil();
        else
            lua->pushobject(**team);

        co_return 1;
    };

    return builder.run();
}

int builtin::match::builtin_teams(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto session = lua->touserdata<fb::game::match>(1);
    if (session == nullptr)
    {
        lua->new_table();
        return 1;
    }

    auto teams = session->teams();
    lua->new_table();
    for (auto i = 0; i < static_cast<int>(teams.size()); i++)
    {
        lua->pushobject(*teams[i]);
        lua->rawseti(-2, i + 1);
    }

    return 1;
}

int builtin::match_team::builtin_id(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto team = lua->touserdata<fb::game::match::team>(1);
    if (team == nullptr)
        return 0;

    lua->pushinteger(team->id());
    return 1;
}

int builtin::match_team::builtin_leader(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto team = lua->touserdata<fb::game::match::team>(1);
    if (team == nullptr)
        return 0;

    auto leader = team->leader();
    if (leader.expired())
    {
        lua->pushnil();
        return 1;
    }

    auto handle   = std::make_shared<std::shared_ptr<fb::game::character>>();
    auto builder  = lua->new_co_builder();
    builder.yield = [=]() -> async::task<void> {
        std::ignore = co_await leader.enter([handle](fb::game::character& ch) {
            *handle = ch.shared_from_this_as<fb::game::character>();
        });
    };

    builder.resume = [=]() -> async::task<int> {
        if (*handle == nullptr)
            lua->pushnil();
        else
            lua->pushobject(**handle);

        co_return 1;
    };

    return builder.run();
}

int builtin::match_team::builtin_members(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto team = lua->touserdata<fb::game::match::team>(1);
    if (team == nullptr)
    {
        lua->new_table();
        return 1;
    }

    auto members  = team->members();
    auto handles  = std::make_shared<std::vector<std::shared_ptr<fb::game::character>>>();
    auto builder  = lua->new_co_builder();
    builder.yield = [=]() -> async::task<void> {
        for (auto& member : members)
        {
            std::ignore = co_await member.enter([handles](fb::game::character& ch) {
                handles->push_back(ch.shared_from_this_as<fb::game::character>());
            });
        }
    };

    builder.resume = [=]() -> async::task<int> {
        lua->new_table();
        for (auto i = 0; i < static_cast<int>(handles->size()); i++)
        {
            lua->pushobject(*handles->at(i));
            lua->rawseti(-2, i + 1);
        }

        co_return 1;
    };

    return builder.run();
}
