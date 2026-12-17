#ifndef __FB_BOT_CREW_SHEET_H__
#define __FB_BOT_CREW_SHEET_H__

extern "C"
{
#include <lua/lauxlib.h>
#include <lua/lua.h>
#include <lua/lualib.h>
}

#include <json/json.h>
#include <map>
#include <mutex>
#include <string>

namespace fb::bot::crew {

class sheet
{
private:
    inline static std::mutex                         _mutex;
    inline static std::map<std::string, Json::Value> _sheets;

private:
    static const Json::Value& load(const std::string& name);
    static Json::Value        named(const Json::Value& value, const Json::Value& strings);
    static void               push(lua_State* L, const Json::Value& value);

public:
    static int builtin_read(lua_State* L);
    static int builtin_open(lua_State* L);
};

} // namespace fb::bot::crew

#endif
