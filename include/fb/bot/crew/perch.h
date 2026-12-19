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
    struct mob
    {
        int                 x      = 0;
        int                 y      = 0;
        double              wake   = 0;
        bool                hunted = false;
        std::vector<double> harms;
    };

    struct cell
    {
        int                 x    = 0;
        int                 y    = 0;
        double              hits = 0;
        double              wake = 0;
        std::vector<double> rivals;
    };

public:
    static int builtin_perch(lua_State* L);
    static int builtin_angles(lua_State* L);
};

} // namespace fb::bot::crew

#endif
