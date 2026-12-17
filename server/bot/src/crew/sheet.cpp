#include <fb/bot/crew/sheet.h>
#include <fstream>
#include <stdexcept>

namespace fb::bot::crew {

const Json::Value& sheet::load(const std::string& name)
{
    auto found = _sheets.find(name);
    if (found != _sheets.end())
        return found->second;

    auto path   = "json/" + name + ".json";
    auto stream = std::ifstream(path, std::ios::binary);
    auto root   = Json::Value{};
    auto errors = std::string{};
    if (stream.is_open() == false || Json::parseFromStream(Json::CharReaderBuilder{}, stream, &root, &errors) == false)
        throw std::runtime_error("cannot read " + path + " " + errors);

    if (name != "string")
        root = sheet::named(root, sheet::load("string"));
    return _sheets.emplace(name, std::move(root)).first->second;
}

Json::Value sheet::named(const Json::Value& value, const Json::Value& strings)
{
    if (value.isArray())
    {
        auto result = Json::Value{Json::arrayValue};
        for (auto& entry : value)
            result.append(sheet::named(entry, strings));
        return result;
    }

    if (value.isObject() == false)
        return value;

    auto result = Json::Value{Json::objectValue};
    for (auto it = value.begin(); it != value.end(); ++it)
    {
        auto key = it.name();
        if (key == "name" && it->isString() && strings.isMember(it->asString()))
            result[key] = strings[it->asString()]["ko"];
        else
            result[key] = sheet::named(*it, strings);
    }
    return result;
}

void sheet::push(lua_State* L, const Json::Value& value)
{
    switch (value.type())
    {
    case Json::intValue:
        lua_pushinteger(L, static_cast<lua_Integer>(value.asInt64()));
        break;
    case Json::uintValue:
        lua_pushinteger(L, static_cast<lua_Integer>(value.asUInt64()));
        break;
    case Json::realValue:
        lua_pushnumber(L, value.asDouble());
        break;
    case Json::stringValue:
        lua_pushstring(L, value.asCString());
        break;
    case Json::booleanValue:
        lua_pushboolean(L, value.asBool());
        break;
    case Json::arrayValue:
        lua_createtable(L, static_cast<int>(value.size()), 0);
        for (auto i = Json::ArrayIndex{0}; i < value.size(); i++)
        {
            if (value[i].isNull())
                continue;
            sheet::push(L, value[i]);
            lua_rawseti(L, -2, static_cast<lua_Integer>(i + 1));
        }
        break;
    case Json::objectValue:
        lua_createtable(L, 0, static_cast<int>(value.size()));
        for (auto it = value.begin(); it != value.end(); ++it)
        {
            if (it->isNull())
                continue;
            sheet::push(L, *it);
            lua_setfield(L, -2, it.name().c_str());
        }
        break;
    default:
        lua_pushnil(L);
        break;
    }
}

int sheet::builtin_read(lua_State* L)
{
    auto name  = std::string(luaL_checkstring(L, 1));
    auto error = std::string{};
    {
        auto lock = std::lock_guard(_mutex);
        try
        {
            sheet::push(L, sheet::load(name));
            return 1;
        }
        catch (std::exception& e)
        {
            error = e.what();
        }
    }
    return luaL_error(L, "%s", error.c_str());
}

int sheet::builtin_open(lua_State* L)
{
    lua_newtable(L);
    lua_pushcfunction(L, sheet::builtin_read);
    lua_setfield(L, -2, "read");
    return 1;
}

} // namespace fb::bot::crew
