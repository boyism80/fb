#include <fb/bot/builtin/model.h>
#include <fb/bot/integration/lua_integration_model.h>
#include <fb/model/model.h>

#include <cstdint>
#include <unordered_set>
#include <vector>

using table = fb::model::table;
using namespace fb::bot;

int builtin::model::builtin_name2map(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto name = lua->tostring(1);
    auto map  = table::map->name2map(name);

    if (map == nullptr)
        lua->pushnil();
    else
        lua->pushobject(map);

    return 1;
}

int builtin::model::builtin_text(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto argc = lua->argc();
    if (argc < 1)
        return 0;

    auto args = std::vector<fb::model::text_arg>{};
    args.reserve(static_cast<size_t>(argc - 1));
    for (auto i = 2; i <= argc; i++)
    {
        if (lua_isboolean(L, i))
            args.push_back(lua_toboolean(L, i) != 0);
        else if (lua_isinteger(L, i))
            args.push_back(static_cast<int64_t>(lua_tointeger(L, i)));
        else if (lua_isnumber(L, i))
            args.push_back(static_cast<double>(lua_tonumber(L, i)));
        else
            args.push_back(lua->tostring(i));
    }

    auto key = lua->tostring(1);
    lua->pushstring(fb::model::format_text(fb::model::text_template(key, fb::model::locale()), args));
    return 1;
}

int builtin::model::builtin_id2map(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto id  = static_cast<uint32_t>(lua->tointeger(1));
    auto map = const_cast<fb::model::map*>(table::map->find(id));

    if (map == nullptr)
        lua->pushnil();
    else
        lua->pushobject(map);

    return 1;
}

int builtin::model::builtin_map_id(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->touserdata<fb::model::map>(1);
    if (map == nullptr)
        return 0;

    lua->pushinteger(map->id);
    return 1;
}

int builtin::model::builtin_map_name(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->touserdata<fb::model::map>(1);
    if (map == nullptr)
        return 0;

    lua->pushstring(fb::model::text(map->name));
    return 1;
}

int builtin::model::builtin_map_root(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->touserdata<fb::model::map>(1);
    if (map == nullptr)
        return 0;

    if (table::map->contains(map->root) == false)
    {
        lua->pushnil();
        return 1;
    }

    auto  map_table = table::map;
    auto& root      = map_table[map->root];
    lua->pushobject(root);
    return 1;
}

int builtin::model::builtin_map_revive(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto map = lua->touserdata<fb::model::map>(1);
    if (map == nullptr)
        return 0;

    if (map->revive.size() == 0)
    {
        lua->pushnil();
        return 1;
    }

    lua->new_table();
    for (auto& [direction, target_id] : map->revive)
    {
        lua->pushinteger(static_cast<lua_Integer>(direction));
        lua->pushobject(table::map[target_id]);
        lua_settable(L, -3);
    }

    return 1;
}

int builtin::model::builtin_promotions(lua_State* L)
{
    auto context = fb::lua::get(L);
    if (context == nullptr)
        return luaL_error(L, "integration model requires active lua context");

    auto& lua = *context;

    lua.new_table();
    auto index           = 1;
    auto promotion_table = fb::model::table::promotion;
    for (auto& [cls, promotions] : promotion_table)
    {
        for (auto& [_, promotion] : promotions)
        {
            lua.pushinteger(index++);
            lua.new_table();
            lua.pushstring("name");
            lua.pushstring(promotion.name.has_value() ? fb::model::text(*promotion.name) : std::string{});
            lua.settable(-3);
            lua.pushstring("cls");
            lua.pushinteger(static_cast<lua_Integer>(static_cast<uint8_t>(cls)));
            lua.settable(-3);
            lua.pushstring("step");
            lua.pushinteger(promotion.step);
            lua.settable(-3);
            lua.settable(-3);
        }
    }

    return 1;
}

int builtin::model::builtin_world_destination(lua_State* L)
{
    auto context = fb::lua::get(L);
    if (context == nullptr)
        return luaL_error(L, "integration model requires active lua context");

    auto& lua         = *context;
    auto  parent      = static_cast<uint16_t>(lua.tointeger(1));
    auto  id          = static_cast<uint16_t>(lua.tointeger(2));
    auto  world_table = fb::model::table::world;
    auto& cell        = world_table[parent][id];

    lua.new_table();
    lua.pushstring("map");
    lua.pushinteger(cell.map);
    lua.settable(-3);

    lua.pushstring("position");
    lua.new_table();
    lua.pushinteger(1);
    lua.pushinteger(cell.position.x);
    lua.settable(-3);
    lua.pushinteger(2);
    lua.pushinteger(cell.position.y);
    lua.settable(-3);
    lua.settable(-3);
    return 1;
}

int builtin::model::builtin_equipment_items(lua_State* L)
{
    using namespace fb::model::enum_value;

    auto context = fb::lua::get(L);
    if (context == nullptr)
        return luaL_error(L, "integration model requires active lua context");

    auto& lua = *context;

    static const std::unordered_set<ITEM_TYPE> equipment_types = {ITEM_TYPE::WEAPON, ITEM_TYPE::ARMOR, ITEM_TYPE::HELMET, ITEM_TYPE::RING, ITEM_TYPE::SHIELD, ITEM_TYPE::AUXILIARY};

    lua.new_table();
    auto index      = 1;
    auto item_table = fb::model::table::item;
    for (auto& [_, item] : item_table)
    {
        if (equipment_types.contains(item.type) == false)
            continue;

        lua.pushinteger(index++);
        lua.new_table();
        lua.pushstring("name");
        lua.pushstring(fb::model::text(item.name));
        lua.settable(-3);
        lua.pushstring("type");
        lua.pushstring(enum_tostring(item.type));
        lua.settable(-3);
        lua.pushstring("has_condition");
        lua.pushboolean(item.condition.empty() == false);
        lua.settable(-3);
        lua.settable(-3);
    }

    return 1;
}

int builtin::model::builtin_recipes(lua_State* L)
{
    auto context = fb::lua::get(L);
    if (context == nullptr)
        return luaL_error(L, "integration model requires active lua context");

    auto& lua = *context;

    auto push_recipe_dsl_items = [&lua](const std::vector<fb::model::dsl>& dsls) {
        lua.new_table();
        auto index = 1;
        for (auto& dsl : dsls)
        {
            if (dsl.header != fb::model::enum_value::DSL::item)
                continue;

            auto  params      = fb::model::dsl::item(dsl.params);
            auto  item_table2 = fb::model::table::item;
            auto& item        = item_table2[params.id];

            lua.pushinteger(index++);
            lua.new_table();
            lua.pushstring("name");
            lua.pushstring(fb::model::text(item.name));
            lua.settable(-3);
            lua.pushstring("count");
            lua.pushinteger(params.count);
            lua.settable(-3);
            lua.pushstring("capacity");
            lua.pushinteger(item.capacity);
            lua.settable(-3);
            lua.settable(-3);
        }
    };

    lua.new_table();
    auto index        = 1;
    auto recipe_table = fb::model::table::recipe;
    for (auto& recipe : recipe_table)
    {
        lua.pushinteger(index++);
        lua.new_table();

        lua.pushstring("source");
        push_recipe_dsl_items(recipe.source);
        lua.settable(-3);

        lua.pushstring("success");
        push_recipe_dsl_items(recipe.success);
        lua.settable(-3);

        lua.pushstring("failed");
        push_recipe_dsl_items(recipe.failed);
        lua.settable(-3);

        lua.settable(-3);
    }

    return 1;
}

int builtin::model::builtin_open(lua_State* L)
{
    lua_newtable(L);

    lua_pushcfunction(L, builtin::model::builtin_promotions);
    lua_setfield(L, -2, "promotions");

    lua_pushcfunction(L, builtin::model::builtin_world_destination);
    lua_setfield(L, -2, "world_destination");

    lua_pushcfunction(L, builtin::model::builtin_equipment_items);
    lua_setfield(L, -2, "equipment_items");

    lua_pushcfunction(L, builtin::model::builtin_recipes);
    lua_setfield(L, -2, "recipes");

    return 1;
}

// clang-format off
IMPLEMENT_LUA_EXTENSION(fb::model::map, "fb.model.map")
{"id",     builtin::model::builtin_map_id},
{"name",   builtin::model::builtin_map_name},
{"root",   builtin::model::builtin_map_root},
{"revive", builtin::model::builtin_map_revive},
END_LUA_EXTENSION; // clang-format on

namespace fb::bot::integration {

void register_model_globals(fb::lua::root& lua)
{
    lua.build<fb::model::map, fb::lua::luable>();
    lua.build("name2map", builtin::model::builtin_name2map);
    lua.build("id2map", builtin::model::builtin_id2map);
    lua.build("text", builtin::model::builtin_text);

    using CARDINAL_DIRECTION = fb::model::enum_value::CARDINAL_DIRECTION;
    auto L                   = (lua_State*)lua;
    lua_newtable(L);
    lua_pushinteger(L, static_cast<lua_Integer>(CARDINAL_DIRECTION::EAST));
    lua_setfield(L, -2, "EAST");
    lua_pushinteger(L, static_cast<lua_Integer>(CARDINAL_DIRECTION::WEST));
    lua_setfield(L, -2, "WEST");
    lua_pushinteger(L, static_cast<lua_Integer>(CARDINAL_DIRECTION::SOUTH));
    lua_setfield(L, -2, "SOUTH");
    lua_pushinteger(L, static_cast<lua_Integer>(CARDINAL_DIRECTION::NORTH));
    lua_setfield(L, -2, "NORTH");
    lua_setglobal(L, "CARDINAL_DIRECTION");
}

} // namespace fb::bot::integration
