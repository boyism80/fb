#ifndef __FB_BOT_CREW_PERCH_H__
#define __FB_BOT_CREW_PERCH_H__

extern "C"
{
#include <lua/lauxlib.h>
#include <lua/lua.h>
#include <lua/lualib.h>
}

#include <array>
#include <string>
#include <unordered_map>
#include <vector>

namespace fb::bot::crew {

class perch
{
public:
    static int builtin_angles(lua_State* L);
};

} // namespace fb::bot::crew

#endif
