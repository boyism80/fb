#include <fb/game/builtin/map.h>

#include <fb/actor/lua.h>
#include <fb/game/item.h>
#include <fb/game/mob.h>
#include <fb/game/server.h>

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <vector>

using namespace fb::game;
using table = fb::model::table;

// clang-format off
IMPLEMENT_LUA_EXTENSION(map, "fb.game.map")
{"__eq",                builtin::map::builtin_eq},
{"model",               builtin::map::builtin_model},
{"id",                  builtin::map::builtin_id},
{"active",              builtin::map::builtin_active},
{"width",               builtin::map::builtin_width},
{"height",              builtin::map::builtin_height},
{"area",                builtin::map::builtin_area},
{"objects",             builtin::map::builtin_objects},
{"nears",               builtin::map::builtin_nears},
{"movable",             builtin::map::builtin_movable},
{"door",                builtin::map::builtin_door},
{"doors",               builtin::map::builtin_doors},
{"contains",            builtin::map::builtin_contains},
{"belows",              builtin::map::builtin_belows},
{"tile",                builtin::map::builtin_tile},
{"at",                  builtin::map::builtin_at},
{"block",               builtin::map::builtin_block},
{"bulk_update",         builtin::map::builtin_bulk_update},
{"instance",            builtin::map::builtin_instance},
{"slot",                builtin::map::builtin_slot},
{"clone",               builtin::map::builtin_clone},
{"destroy",             builtin::map::builtin_destroy},
{"kick",                builtin::map::builtin_kick},
{"set_timer",           builtin::map::builtin_set_timer},
{"cancel_timer",        builtin::map::builtin_cancel_timer},
{"timer",               builtin::map::builtin_timer},
{"spawn_mob",           builtin::map::builtin_spawn_mob},
{"spawnable_summon",    builtin::map::builtin_spawnable_summon},
{"mkitem",              builtin::map::builtin_mkitem},
{"config",              builtin::map::builtin_config},
END_LUA_EXTENSION; // clang-format on

int builtin::map::builtin_spawnable_summon(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto value    = std::make_shared<bool>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *value = map.spawnable_summon();
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*value);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_model(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto model_ptr = std::make_shared<const fb::model::map*>();
    auto builder   = lua->new_co_builder(map);
    builder.yield  = [=](fb::game::map& map) -> async::task<void> {
        *model_ptr = &map.model();
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushobject(**model_ptr);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_id(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto value    = std::make_shared<uint32_t>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *value = map.id;
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushinteger(*value);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_active(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto value    = std::make_shared<bool>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *value = map.active;
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*value);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_width(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto width    = std::make_shared<uint16_t>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *width = map.width();
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushinteger(*width);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_height(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto height   = std::make_shared<uint16_t>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *height = map.height();
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushinteger(*height);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_area(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto width    = std::make_shared<uint16_t>();
    auto height   = std::make_shared<uint16_t>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *width  = map.width();
        *height = map.height();
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushinteger(*width);
        lua->pushinteger(*height);
        co_return 2;
    };

    return builder.run();
}

int builtin::map::builtin_objects(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto type     = lua->toenum(2, OBJECT_TYPE::OBJECT);
    auto objects  = std::make_shared<std::vector<std::shared_ptr<object>>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        for (const auto& [_, obj] : map.objects)
        {
            if (obj->is(type))
                objects->push_back(obj.shared());
        }

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->new_table();
        for (size_t i = 0; i < objects->size(); i++)
        {
            lua->pushobject((*objects)[i]);
            lua_rawseti(L, -2, static_cast<int>(i + 1));
        }

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_nears(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    if (!lua->is_table(2))
        return 0;

    lua->rawgeti(2, 1);
    auto x = (uint16_t)lua->tointeger(-1);
    lua->remove(-1);
    lua->rawgeti(2, 2);
    auto y = (uint16_t)lua->tointeger(-1);
    lua->remove(-1);

    auto type     = lua->toenum(3, OBJECT_TYPE::OBJECT);
    auto nears    = std::make_shared<std::vector<std::shared_ptr<object>>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        for (auto& obj : map.nears(fb::model::point16_t{x, y}, type))
        {
            nears->push_back(obj.shared());
        }

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->new_table();
        for (size_t i = 0; i < nears->size(); i++)
        {
            lua->pushobject((*nears)[i]);
            lua_rawseti(L, -2, static_cast<int>(i + 1));
        }

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_movable(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto obj = lua->toref<fb::game::object>(2);
    if (obj.expired())
        return 0;

    auto position = fb::model::point16_t();
    auto is_front = false;
    auto step     = 0;
    if (lua->is_table(3))
    {
        lua->rawgeti(3, 1);
        position.x = (uint16_t)lua->tointeger(-1);
        lua->remove(-1);

        lua->rawgeti(3, 2);
        position.y = (uint16_t)lua->tointeger(-1);
        lua->remove(-1);
    }
    else if (lua->is_number(3) && lua->is_number(4))
    {
        position.x = (uint16_t)lua->tointeger(3);
        position.y = (uint16_t)lua->tointeger(4);
    }
    else if (lua->is_number(3))
    {
        step     = lua->tointeger(3);
        is_front = true;
    }
    else
    {
        lua->pushboolean(false);
        return 1;
    }

    auto result   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder(obj);
    builder.yield = [=](fb::game::object& obj) -> async::task<void> {
        auto role = ROLE::USER;
        if (obj.is(OBJECT_TYPE::CHARACTER))
            role = static_cast<character&>(obj).role();

        auto pos  = position;
        auto path = std::vector<fb::model::point16_t>();
        if (is_front)
        {
            pos = obj.position();
            for (auto i = 1; i <= step; i++)
            {
                path.push_back(obj.front_position(i));
            }
        }

        std::ignore = co_await map.call([&](fb::game::map& target) {
            auto ignore_objects = [](const fb::game::object&) {
                return false;
            };

            for (auto& cell : path)
            {
                if (target.movable(cell, ignore_objects) == false)
                    return;

                pos = cell;
            }

            *result = target.movable(pos, [=](const auto& near_obj) -> bool {
                return near_obj.hidden(role) == false;
            });
        });
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*result);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_door(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto ch = lua->toref<character>(2);
    if (ch.expired())
        return 0;

    auto door_ptr = std::make_shared<std::shared_ptr<fb::game::door>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        auto viewer = ch.here();
        if (viewer != nullptr)
            *door_ptr = map.doors.find(*viewer);

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (*door_ptr == nullptr)
            lua->pushnil();
        else
            lua->pushobject(*door_ptr);

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_doors(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto doors    = std::make_shared<std::vector<std::shared_ptr<fb::game::door>>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        // The container holds one entry per door tile, so a wide door appears several times.
        for (auto it = map.doors.cbegin(); it != map.doors.cend(); ++it)
        {
            if (std::find(doors->begin(), doors->end(), it->second) == doors->end())
                doors->push_back(it->second);
        }

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->new_table();
        for (size_t i = 0; i < doors->size(); i++)
        {
            lua->pushobject(*(*doors)[i]);
            lua_rawseti(L, -2, static_cast<int>(i + 1));
        }

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_contains(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto you = lua->toref<object>(2);
    if (you.expired())
        return 0;

    auto result   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        for (const auto& [fd, obj] : map.objects)
        {
            if (you == *obj)
            {
                *result = true;
                break;
            }
        }

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*result);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_belows(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto x        = lua->tointeger(2);
    auto y        = lua->tointeger(3);
    auto type     = lua->toenum(4, OBJECT_TYPE::OBJECT);
    auto belows   = std::make_shared<std::vector<std::shared_ptr<object>>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        for (const auto& below : map.belows(fb::model::point16_t(x, y), type))
        {
            belows->push_back(below);
        }

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->new_table();
        for (size_t i = 0; i < belows->size(); i++)
        {
            lua->pushinteger(static_cast<int>(i + 1));
            lua->pushobject((*belows)[i]);
            lua_settable(L, -3);
        }

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_tile(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto map  = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto x = (uint16_t)lua->tointeger(2);
    auto y = (uint16_t)lua->tointeger(3);

    if (argc >= 4)
    {
        auto value    = lua->tointeger(4);
        auto builder  = lua->new_co_builder(map);
        builder.yield = [=](fb::game::map& map) -> async::task<void> {
            auto& server = static_cast<fb::game::server&>(lua->executor);
            auto  tile   = (map)(x, y);
            if (tile != nullptr)
            {
                tile->object    = value;
                const auto area = fb::model::area<uint16_t>(x, y, x + 1, y + 1);
                server.maps.update_map_cache(map.id, area);
            }

            co_return;
        };

        builder.resume = []() -> async::task<int> {
            co_return 0;
        };

        return builder.run();
    }
    else
    {
        struct tile_snapshot
        {
            bool     found   = false;
            uint16_t id      = 0;
            uint16_t object  = 0;
            bool     blocked = false;
        };

        auto snapshot = std::make_shared<tile_snapshot>();
        auto builder  = lua->new_co_builder(map);
        builder.yield = [=](fb::game::map& map) -> async::task<void> {
            auto tile = (map)(x, y);
            if (tile != nullptr)
            {
                snapshot->found   = true;
                snapshot->id      = tile->id;
                snapshot->object  = tile->object;
                snapshot->blocked = tile->blocked;
            }

            co_return;
        };

        builder.resume = [=]() -> async::task<int> {
            if (snapshot->found == false)
                co_return 0;

            lua->pushinteger(snapshot->id);
            lua->pushinteger(snapshot->object);
            lua->pushboolean(snapshot->blocked);
            co_return 3;
        };

        return builder.run();
    }
}

int builtin::map::builtin_at(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto map  = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto x        = (uint16_t)lua->tointeger(2);
    auto y        = (uint16_t)lua->tointeger(3);
    auto type     = lua->toenum(4, OBJECT_TYPE::OBJECT);
    auto position = fb::model::point16_t{x, y};

    auto result_holder = std::make_shared<std::shared_ptr<object>>(nullptr);
    auto builder       = lua->new_co_builder(map);
    builder.yield      = [=](fb::game::map& map) -> async::task<void> {
        auto nears = map.nears(fb::model::point16_t{x, y}, type);
        for (const auto& obj : nears)
        {
            if (obj->position() == position && obj->hidden() == false)
            {
                *result_holder = obj.shared();
                break;
            }
        }

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (*result_holder == nullptr)
            lua->pushnil();
        else
            lua->pushobject(*result_holder);

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_block(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    auto map  = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto x         = (uint16_t)lua->tointeger(2);
    auto y         = (uint16_t)lua->tointeger(3);
    auto set_block = argc >= 4;
    auto block_opt = set_block ? lua->toboolean(4) : false;
    auto result    = std::make_shared<bool>();
    auto builder   = lua->new_co_builder(map);
    builder.yield  = [=](fb::game::map& map) -> async::task<void> {
        if (set_block)
            *result = map.block(x, y, block_opt);
        else
            *result = map.blocked(x, y);

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*result);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_bulk_update(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    if (lua->is_table(2) == false)
        return 0;

    auto oids = std::vector<uint32_t>();
    auto size = lua->rawlen(2);
    for (auto i = 1; i <= size; i++)
    {
        lua->rawgeti(2, i);
        if (lua->is_number(-1))
            oids.push_back((uint32_t)lua->tointeger(-1));

        lua->pop(1);
    }

    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        map.bulk_update(oids);
        co_return;
    };

    builder.resume = []() -> async::task<int> {
        co_return 0;
    };

    return builder.run();
}

int builtin::map::builtin_instance(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    if (lua->argc() < 2 || lua->is_number(2) == false)
    {
        auto instance = std::make_shared<bool>(false);
        auto builder  = lua->new_co_builder(map);
        builder.yield = [=](fb::game::map& map) -> async::task<void> {
            *instance = map.is_instance();
            co_return;
        };

        builder.resume = [=]() -> async::task<int> {
            lua->pushboolean(*instance);
            co_return 1;
        };

        return builder.run();
    }

    auto slot     = static_cast<uint32_t>(lua->tointeger(2));
    auto server   = &static_cast<fb::game::server&>(lua->executor);
    auto holder   = std::make_shared<std::shared_ptr<fb::game::map>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        auto source = map.is_instance() ? map.source() : map.weak_from_this_as<fb::game::map>().lock();
        if (source == nullptr)
            co_return;

        auto inst = server->maps.find(source, slot);
        if (inst == nullptr)
            inst = server->maps.create_instance(source, slot);

        *holder = inst;
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (*holder == nullptr)
            lua->pushnil();
        else
            lua->pushobject(*holder);

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_eq(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto left  = lua->toref<fb::game::map>(1);
    auto right = lua->toref<fb::game::map>(2);
    lua->pushboolean(left.expired() == false && right.expired() == false && left == right);
    return 1;
}

int builtin::map::builtin_slot(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto value    = std::make_shared<uint32_t>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *value = map.slot();
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushinteger(*value);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_clone(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto server   = &static_cast<fb::game::server&>(lua->executor);
    auto holder   = std::make_shared<std::shared_ptr<fb::game::map>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        auto source = map.is_instance() ? map.source() : map.weak_from_this_as<fb::game::map>().lock();
        if (source == nullptr)
            co_return;

        *holder = server->maps.clone(source);
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (*holder == nullptr)
            lua->pushnil();
        else
            lua->pushobject(*holder);

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_destroy(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto server   = &static_cast<fb::game::server&>(lua->executor);
    auto result   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        if (map.is_instance())
        {
            co_await server->maps.destroy(map.shared_from_this_as<fb::game::map>());
            *result = true;
        }

        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*result);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_kick(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto ch = lua->toref<fb::game::character>(2);
    if (ch.expired())
    {
        lua->pushboolean(false);
        return 1;
    }

    auto result   = std::make_shared<bool>(false);
    auto builder  = lua->new_co_builder(ch);
    builder.yield = [=](fb::game::character& ch) -> async::task<void> {
        auto source = ch.map();
        if (source == nullptr || (map == *source) == false)
            co_return;

        *result = co_await source->kick(ch);
    };

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*result);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_set_timer(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto interval_ms = static_cast<uint32_t>(lua->tointeger(2));
    auto path        = lua->tostring(3);
    auto func        = lua->tostring(4);
    auto name        = std::string{};
    auto repeat      = true;

    if (lua->argc() >= 5 && lua->is_table(5))
    {
        ::lua_getfield(*lua, 5, "name");
        if (lua->is_string(-1))
            name = lua->tostring(-1);

        lua->remove(-1);

        ::lua_getfield(*lua, 5, "repeat");
        if (lua->is_nil(-1) == false)
            repeat = lua->toboolean(-1);

        lua->remove(-1);

        ::lua_getfield(*lua, 5, "once");
        if (lua->is_nil(-1) == false && lua->toboolean(-1))
            repeat = false;

        lua->remove(-1);
    }

    auto server   = &static_cast<fb::game::server&>(lua->executor);
    auto result   = std::make_shared<std::optional<uint64_t>>();
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        *result = co_await server->script_timers.start(map, name, interval_ms, path, func, repeat);
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (result->has_value())
            lua->pushinteger(static_cast<lua_Integer>(result->value()));
        else
            lua->pushnil();

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_cancel_timer(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto server  = &static_cast<fb::game::server&>(lua->executor);
    auto success = std::make_shared<bool>(false);
    auto builder = lua->new_co_builder(map);

    if (lua->is_number(2))
    {
        auto id       = static_cast<uint64_t>(lua->touint64(2));
        builder.yield = [=](fb::game::map& map) -> async::task<void> {
            *success = server->script_timers.cancel(map.id, id);
            co_return;
        };
    }
    else if (lua->is_string(2))
    {
        auto name     = lua->tostring(2);
        builder.yield = [=](fb::game::map& map) -> async::task<void> {
            *success = server->script_timers.cancel(map.id, name);
            co_return;
        };
    }
    else
    {
        builder.yield = [=](fb::game::map&) -> async::task<void> {
            *success = false;
            co_return;
        };
    }

    builder.resume = [=]() -> async::task<int> {
        lua->pushboolean(*success);
        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_timer(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    if (lua->argc() < 3)
        return 0;

    auto value    = static_cast<uint32_t>(lua->tointeger(2));
    auto type     = static_cast<TIMER_TYPE>(lua->tointeger(3));
    auto builder  = lua->new_co_builder(map);
    builder.yield = [=](fb::game::map& map) -> async::task<void> {
        auto& server = static_cast<fb::game::server&>(lua->executor);
        auto  map_id = map.id;
        // Filter on each character's thread: snapshot predicates must not call
        // ch->map() (assert_thread) from the caller's thread.
        server.characters.foreach_enqueue([value, type, map_id](auto& ch) -> async::task<void> {
            auto ch_map = ch->map();
            if (ch_map == nullptr || ch_map->id != map_id)
                co_return;

            ch->timer(value, type);
            co_return;
        });

        co_return;
    };

    builder.resume = []() -> async::task<int> {
        co_return 0;
    };

    return builder.run();
}

int builtin::map::builtin_spawn_mob(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto option = lua->is_table(3) ? 4 : 5;
    auto model  = static_cast<const fb::model::mob*>(nullptr);
    if (lua->is_string(2))
    {
        model = table::mob->name2mob(lua->tostring(2), lua->tostring(option, "locale", "ko"));
    }
    else if (lua->is_number(2))
    {
        model = table::mob->find(static_cast<uint32_t>(lua->tointeger(2)));
    }
    else if (lua->is_userdata<fb::model::mob>(2))
    {
        model = lua->touserdata<fb::model::mob>(2).get();
    }

    if (model == nullptr)
    {
        lua->pushnil();
        return 1;
    }

    auto x = uint16_t{0};
    auto y = uint16_t{0};
    if (lua->is_table(3))
    {
        lua->rawgeti(3, 1);
        x = static_cast<uint16_t>(lua->tointeger(-1));
        lua->remove(-1);

        lua->rawgeti(3, 2);
        y = static_cast<uint16_t>(lua->tointeger(-1));
        lua->remove(-1);
    }
    else if (lua->is_number(3) && lua->is_number(4))
    {
        x = static_cast<uint16_t>(lua->tointeger(3));
        y = static_cast<uint16_t>(lua->tointeger(4));
    }
    else
    {
        lua->pushnil();
        return 1;
    }

    auto direction = lua->toenum(option, "direction", DIRECTION::BOTTOM);
    auto notify    = lua->toboolean(option, "notify", true);

    auto server   = &static_cast<fb::game::server&>(lua->executor);
    auto mob_ptr  = std::make_shared<std::shared_ptr<fb::game::mob>>();
    auto model_id = model->id;
    auto builder  = lua->new_co_builder(map);
    builder.yield = [server, mob_ptr, model_id, x, y, direction, notify](fb::game::map& map) -> async::task<void> {
        auto  map_ptr   = map.shared_from_this_as<fb::game::map>();
        auto* mob_model = table::mob->find(model_id);
        if (mob_model == nullptr)
        {
            fb::logger::warn("map:spawn_mob model not found id={}", model_id);
            co_return;
        }

        auto mob = server->make<fb::game::mob>(*mob_model, mob::initial_params{.alive = true});
        if (co_await mob->map(map_ptr, fb::model::point16_t{x, y}, {.notify = notify}) == false)
        {
            fb::logger::warn("map:spawn_mob failed to place mob id={} at ({},{}) map={}", model_id, x, y, map_ptr->model().id);
            co_return;
        }

        mob->direction(direction);
        *mob_ptr = mob;
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (*mob_ptr == nullptr)
            lua->pushnil();
        else
            lua->pushobject(*mob_ptr);

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_mkitem(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired())
        return 0;

    auto option = lua->is_table(3) ? 4 : 5;
    auto name   = lua->tostring(2);
    auto model  = table::item->name2item(name, lua->tostring(option, "locale", "ko"));
    if (model == nullptr)
    {
        lua->pushnil();
        return 1;
    }

    auto x = uint16_t{0};
    auto y = uint16_t{0};
    if (lua->is_table(3))
    {
        lua->rawgeti(3, 1);
        x = static_cast<uint16_t>(lua->tointeger(-1));
        lua->remove(-1);
        lua->rawgeti(3, 2);
        y = static_cast<uint16_t>(lua->tointeger(-1));
        lua->remove(-1);
    }
    else if (lua->is_number(3) && lua->is_number(4))
    {
        x = static_cast<uint16_t>(lua->tointeger(3));
        y = static_cast<uint16_t>(lua->tointeger(4));
    }
    else
    {
        lua->pushnil();
        return 1;
    }

    auto lifetime = lua->toboolean(option, "lifetime", true);
    auto count    = static_cast<uint16_t>(lua->tointeger(option, "count", 1));

    auto item_holder = std::make_shared<std::shared_ptr<fb::game::item>>();
    auto builder     = lua->new_co_builder(map);
    builder.yield    = [=](fb::game::map& map) -> async::task<void> {
        auto& server  = static_cast<fb::game::server&>(lua->executor);
        auto  map_ptr = map.shared_from_this_as<fb::game::map>();
        auto  item    = model->make(server, count);
        if (co_await item->map(map_ptr, fb::model::point16_t{x, y}, {.ground_lifetime = lifetime}) == false)
            co_return;

        *item_holder = item;
        co_return;
    };

    builder.resume = [=]() -> async::task<int> {
        if (*item_holder == nullptr)
            lua->pushnil();
        else
            lua->pushobject(*item_holder);

        co_return 1;
    };

    return builder.run();
}

int builtin::map::builtin_config(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->toref<fb::game::map>(1);
    if (map.expired() || lua->is_table(2) == false)
        return 0;

    auto read = [L](const char* key) -> std::optional<bool> {
        lua_getfield(L, 2, key);
        auto value = std::optional<bool>{};
        if (lua_isboolean(L, -1))
            value = lua_toboolean(L, -1) != 0;

        lua_pop(L, 1);
        return value;
    };

    auto fast_move   = read("fast_move");
    auto see_through = read("see_through");
    auto builder     = lua->new_co_builder(map);
    builder.yield    = [=](fb::game::map& map) -> async::task<void> {
        auto flag  = map.config_flag();
        auto apply = [&flag](std::optional<bool> allowed, MAP_CONFIG_FLAG bit) {
            if (allowed.has_value() == false)
                return;

            if (*allowed)
                flag = flag & ~bit;
            else
                flag = flag | bit;
        };

        apply(fast_move, MAP_CONFIG_FLAG::NO_SELF_CONFIRM);
        apply(see_through, MAP_CONFIG_FLAG::NO_SEE_THROUGH);
        map.config_flag(flag);
        co_return;
    };

    builder.resume = []() -> async::task<int> {
        co_return 0;
    };

    return builder.run();
}
