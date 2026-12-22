#include <fb/game/builtin/clan.h>

#include <fb/actor/lua.h>
#include <fb/game/clan.h>
#include <fb/game/server.h>
#include <fb/http_client.h>
#include <fb/logger.h>
#include <macro.h>

#include <cstdint>
#include <exception>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <vector>

using namespace fb::game;

// clang-format off
IMPLEMENT_LUA_EXTENSION(clan, "fb.game.clan")
{"id",                  builtin::clan::builtin_id},
{"name",                builtin::clan::builtin_name},
{"members",             builtin::clan::builtin_members},
{"role",                builtin::clan::builtin_role},
{"nears",               builtin::clan::builtin_nears},
{"title",               builtin::clan::builtin_title},
{"join",                builtin::clan::builtin_join},
{"leave",               builtin::clan::builtin_leave},
{"kick",                builtin::clan::builtin_kick},
{"change_role",         builtin::clan::builtin_change_role},
{"message",             builtin::clan::builtin_message},
{"allied_clan_id",      builtin::clan::builtin_allied_clan_id},
{"enemy_clan_ids",      builtin::clan::builtin_enemy_clan_ids},
{"is_allied",           builtin::clan::builtin_is_allied},
{"is_hostile",          builtin::clan::builtin_is_hostile},
{"request_ally",        builtin::clan::builtin_request_ally},
{"break_ally",          builtin::clan::builtin_break_ally},
{"declare_enemy",       builtin::clan::builtin_declare_enemy},
{"end_enemy",           builtin::clan::builtin_end_enemy},
{"money",               builtin::clan::builtin_money},
END_LUA_EXTENSION; // clang-format on

int builtin::clan::builtin_id(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    lua->pushinteger(clan->id());
    return 1;
}

int builtin::clan::builtin_name(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto& srv  = static_cast<fb::game::server&>(lua->executor);
    auto  clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto guard = srv.clans.try_enter_read(clan->id());
    if (guard.has_value() && guard->value() != nullptr)
        lua->pushstring(guard->value()->name());
    else
        lua->pushnil();

    return 1;
}

int builtin::clan::builtin_members(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto& srv  = static_cast<fb::game::server&>(lua->executor);
    auto  clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    lua->new_table();
    auto guard = srv.clans.try_enter_read(clan->id());
    if (guard.has_value() && guard->value() != nullptr)
    {
        auto i = 0;
        for (auto& [name, member] : guard->value()->members())
        {
            lua->new_table();
            lua->pushstring(member.name);
            lua_setfield(L, -2, "name");
            lua->pushinteger(member.role);
            lua_setfield(L, -2, "role");
            lua_rawseti(L, -2, ++i);
        }
    }

    return 1;
}

int builtin::clan::builtin_role(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto& srv  = static_cast<fb::game::server&>(lua->executor);
    auto  clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto name  = lua->tostring(2);
    auto guard = srv.clans.try_enter_read(clan->id());
    if (guard.has_value() == false || guard->value() == nullptr)
    {
        lua->pushnil();
        return 1;
    }

    auto member = guard->value()->member(name);
    if (member == nullptr)
        lua->pushnil();
    else
        lua->pushinteger(member->role);

    return 1;
}

int builtin::clan::builtin_nears(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto& srv  = static_cast<fb::game::server&>(lua->executor);
    auto  clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto map = lua->touserdata<fb::game::map>(2);
    if (map == nullptr)
        return 0;

    auto x = uint16_t{0};
    auto y = uint16_t{0};
    if (!lua->is_table(3))
        return 0;

    lua->rawgeti(3, 1);
    x = (uint16_t)lua->tointeger(-1);
    lua->remove(-1);
    lua->rawgeti(3, 2);
    y = (uint16_t)lua->tointeger(-1);
    lua->remove(-1);

    auto nears = std::vector<std::shared_ptr<fb::game::character>>{};
    {
        auto guard = srv.clans.try_enter_read(clan->id());
        if (guard.has_value() && guard->value() != nullptr)
            nears = guard->value()->nears(*map, fb::model::point16_t{x, y});
    }

    lua->new_table();
    for (int i = 0; i < nears.size(); i++)
    {
        lua->pushobject(nears[i]);
        lua_rawseti(L, -2, i + 1);
    }

    return 1;
}

int builtin::clan::builtin_title(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    if (argc == 1)
    {
        auto& srv   = static_cast<fb::game::server&>(lua->executor);
        auto  guard = srv.clans.try_enter_read(clan->id());
        if (guard.has_value() && guard->value() != nullptr && guard->value()->title().has_value())
            lua->pushstring(guard->value()->title().value());
        else
            lua->pushnil();

        return 1;
    }
    else if (argc == 3)
    {
        auto changer = lua->toref<fb::game::character>(2);
        if (changer.expired())
            return 0;

        auto title    = lua->tostring(3);
        auto error    = std::make_shared<std::optional<std::string>>();
        auto builder  = lua->new_co_builder(changer);
        builder.yield = [=](fb::game::character& changer) -> async::task<void> {
            auto& server = static_cast<fb::game::server&>(lua->executor);
            try
            {
                co_await server.clans.set_title(changer, title);
            }
            catch (fb::http_error& e)
            {
                fb::logger::warn("clan request failed: {}", e.what());
                *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
            }
            catch (std::exception& e)
            {
                *error = e.what();
            }
        };

        builder.resume = [=]() -> async::task<int> {
            if (error->has_value())
                lua->pushstring(error->value().c_str());
            else
                lua->pushnil();

            co_return 1;
        };

        return builder.run();
    }
    else
    {
        return 0;
    }
}

int builtin::clan::builtin_join(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto inviter = lua->toref<fb::game::character>(2);
    if (inviter.expired())
        return 0;

    auto target_name = lua->tostring(3);
    if (target_name.empty())
        return 0;

    auto clan_id  = clan->id();
    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(inviter);
    builder.yield = [=](fb::game::character& inviter) -> async::task<void> {
        auto& server    = static_cast<fb::game::server&>(lua->executor);
        auto  is_member = false;
        {
            auto guard = server.clans.try_enter_read(clan_id);
            is_member  = guard.has_value() && guard->value() != nullptr && guard->value()->member(inviter.name()) != nullptr;
        }

        if (is_member == false)
        {
            *error = "inviter is not a member of the clan";
            co_return;
        }

        try
        {
            co_await server.clans.join_member(inviter, target_name);
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_leave(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto leaver = lua->toref<fb::game::character>(2);
    if (leaver.expired())
        return 0;

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(leaver);
    builder.yield = [=](fb::game::character& leaver) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            co_await server.clans.leave_member(leaver);
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_kick(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto kicker = lua->toref<fb::game::character>(2);
    if (kicker.expired())
        return 0;

    auto target = lua->tostring(3);

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(kicker);
    builder.yield = [=](fb::game::character& kicker) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            co_await server.clans.kick_member(kicker, target);
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_change_role(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
    {
        lua->pushstring("clan is not found");
        return 1;
    }

    auto changer = lua->toref<fb::game::character>(2);
    if (changer.expired())
    {
        lua->pushstring("changer is not found");
        return 1;
    }

    if (lua->is_number(4) == false)
    {
        lua->pushstring(_TEXT(MESSAGE_CLAN_INVALID_ROLE));
        return 1;
    }

    auto target = lua->tostring(3);
    auto role   = lua->toenum(4, CLAN_ROLE::MATE);

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(changer);
    builder.yield = [=](fb::game::character& changer) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            co_await server.clans.change_role(changer, target, role);
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_message(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto& srv     = static_cast<fb::game::server&>(lua->executor);
    auto  message = lua->tostring(2);
    auto  type    = lua->toenum(3, MESSAGE_TYPE::NOTIFY);
    auto  clan_id = clan->id();
    auto  world   = uint32_t{0};
    {
        auto guard = srv.clans.try_enter_read(clan_id);
        if (guard.has_value() && guard->value() != nullptr)
        {
            for (auto& [name, member] : guard->value()->members())
            {
                auto found = srv.characters.world(name);
                if (found.has_value())
                {
                    world = found.value();
                    break;
                }
            }
        }
    }

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder();
    builder.yield = [=]() -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            if (world == 0)
                throw std::runtime_error("no online clan member");

            co_await server.clans.broadcast(world, clan_id, message, type);
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_allied_clan_id(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto& srv  = static_cast<fb::game::server&>(lua->executor);
    auto  clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto guard = srv.clans.try_enter_read(clan->id());
    if (guard.has_value() && guard->value() != nullptr && guard->value()->allied_clan_id().has_value())
        lua->pushinteger(guard->value()->allied_clan_id().value());
    else
        lua->pushnil();

    return 1;
}

int builtin::clan::builtin_enemy_clan_ids(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto& srv  = static_cast<fb::game::server&>(lua->executor);
    auto  clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    lua->new_table();
    auto guard = srv.clans.try_enter_read(clan->id());
    if (guard.has_value() && guard->value() != nullptr)
    {
        auto i = 0;
        for (auto enemy_id : guard->value()->enemy_clan_ids())
        {
            lua->pushinteger(enemy_id);
            lua_rawseti(L, -2, ++i);
        }
    }

    return 1;
}

int builtin::clan::builtin_is_allied(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto other_id = std::optional<uint32_t>{};
    if (lua->is_number(2))
        other_id = static_cast<uint32_t>(lua->tointeger(2));
    else if (auto other = lua->touserdata<fb::game::clan>(2); other != nullptr)
        other_id = other->id();

    if (other_id.has_value() == false)
        return 0;

    auto& srv   = static_cast<fb::game::server&>(lua->executor);
    auto  guard = srv.clans.try_enter_read(clan->id());
    lua->pushboolean(guard.has_value() && guard->value() != nullptr && guard->value()->is_allied(other_id.value()));
    return 1;
}

int builtin::clan::builtin_is_hostile(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto other_id = std::optional<uint32_t>{};
    if (lua->is_number(2))
        other_id = static_cast<uint32_t>(lua->tointeger(2));
    else if (auto other = lua->touserdata<fb::game::clan>(2); other != nullptr)
        other_id = other->id();

    if (other_id.has_value() == false)
        return 0;

    auto& srv   = static_cast<fb::game::server&>(lua->executor);
    auto  guard = srv.clans.try_enter_read(clan->id());
    lua->pushboolean(guard.has_value() && guard->value() != nullptr && guard->value()->is_hostile(other_id.value()));
    return 1;
}

int builtin::clan::builtin_request_ally(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto requester = lua->toref<fb::game::character>(2);
    if (requester.expired())
        return 0;

    auto target_clan_id = std::optional<uint32_t>{};
    if (lua->is_number(3))
        target_clan_id = static_cast<uint32_t>(lua->tointeger(3));
    else if (auto other = lua->touserdata<fb::game::clan>(3); other != nullptr)
        target_clan_id = other->id();

    if (target_clan_id.has_value() == false)
    {
        lua->pushstring(_TEXT(MESSAGE_CLAN_TARGET_NOT_FOUND));
        return 1;
    }

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(requester);
    builder.yield = [=](fb::game::character& requester) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            co_await server.clans.request_ally(requester, target_clan_id.value());
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_break_ally(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto requester = lua->toref<fb::game::character>(2);
    if (requester.expired())
        return 0;

    auto target_clan_id = std::optional<uint32_t>{};
    if (lua->is_number(3))
        target_clan_id = static_cast<uint32_t>(lua->tointeger(3));
    else if (auto other = lua->touserdata<fb::game::clan>(3); other != nullptr)
        target_clan_id = other->id();

    if (target_clan_id.has_value() == false)
    {
        lua->pushstring(_TEXT(MESSAGE_CLAN_TARGET_NOT_FOUND));
        return 1;
    }

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(requester);
    builder.yield = [=](fb::game::character& requester) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            co_await server.clans.break_ally(requester, target_clan_id.value());
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_declare_enemy(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto requester = lua->toref<fb::game::character>(2);
    if (requester.expired())
        return 0;

    auto target_clan_id = std::optional<uint32_t>{};
    if (lua->is_number(3))
        target_clan_id = static_cast<uint32_t>(lua->tointeger(3));
    else if (auto other = lua->touserdata<fb::game::clan>(3); other != nullptr)
        target_clan_id = other->id();

    if (target_clan_id.has_value() == false)
    {
        lua->pushstring(_TEXT(MESSAGE_CLAN_TARGET_NOT_FOUND));
        return 1;
    }

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(requester);
    builder.yield = [=](fb::game::character& requester) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            co_await server.clans.declare_enemy(requester, target_clan_id.value());
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_end_enemy(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto requester = lua->toref<fb::game::character>(2);
    if (requester.expired())
        return 0;

    auto target_clan_id = std::optional<uint32_t>{};
    if (lua->is_number(3))
        target_clan_id = static_cast<uint32_t>(lua->tointeger(3));
    else if (auto other = lua->touserdata<fb::game::clan>(3); other != nullptr)
        target_clan_id = other->id();

    if (target_clan_id.has_value() == false)
    {
        lua->pushstring(_TEXT(MESSAGE_CLAN_TARGET_NOT_FOUND));
        return 1;
    }

    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(requester);
    builder.yield = [=](fb::game::character& requester) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        try
        {
            co_await server.clans.end_enemy(requester, target_clan_id.value());
        }
        catch (fb::http_error& e)
        {
            fb::logger::warn("clan request failed: {}", e.what());
            *error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }
        catch (std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
            lua->pushstring(error->value().c_str());
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::clan::builtin_money(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto& srv  = static_cast<fb::game::server&>(lua->executor);
    auto  clan = lua->touserdata<fb::game::clan>(1);
    if (clan == nullptr)
        return 0;

    auto guard = srv.clans.try_enter_read(clan->id());
    if (guard.has_value() && guard->value() != nullptr)
        lua->pushinteger(guard->value()->money());
    else
        lua->pushnil();

    return 1;
}
