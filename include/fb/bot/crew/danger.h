#ifndef __FB_BOT_CREW_DANGER_H__
#define __FB_BOT_CREW_DANGER_H__

extern "C"
{
#include <lua/lauxlib.h>
#include <lua/lua.h>
#include <lua/lualib.h>
}

#include <cstdint>
#include <vector>

namespace fb::bot::crew {

class terrain
{
public:
    static constexpr const char* METATABLE = "fb.bot.crew.terrain";
    static constexpr uint8_t     UP        = 0x02;
    static constexpr uint8_t     RIGHT     = 0x04;
    static constexpr uint8_t     DOWN      = 0x08;
    static constexpr uint8_t     LEFT      = 0x10;

public:
    int                  width  = 0;
    int                  height = 0;
    double               most   = 0;
    std::vector<uint8_t> sides;
    std::vector<uint8_t> faces;
    std::vector<double>  space;

public:
    terrain(int width, int height);
    ~terrain() = default;
};

class danger
{
public:
    static constexpr const char* METATABLE = "fb.bot.crew.danger";
    static constexpr uint8_t     UNREACHED = 0xFF;

    struct mob
    {
        int    x      = 0;
        int    y      = 0;
        int    reach  = 0;
        size_t window = 0;
        double next   = 0;
        double period = 0;
        bool   aimed  = false;
        bool   beside = true;
    };

private:
    std::vector<mob>     _mobs;
    std::vector<uint8_t> _steps;
    std::vector<double>  _soonest;
    int                  _left   = 0;
    int                  _top    = 0;
    int                  _width  = 0;
    int                  _height = 0;

public:
    bool   whole  = true;
    int    count  = 0;
    double period = 0;

public:
    danger()  = default;
    ~danger() = default;

private:
    int steps(const mob& mob, int x, int y) const;

public:
    void   add(int x, int y, double next, double period, int reach, bool aimed, bool beside);
    void   spread(const terrain& terrain);
    double at(int x, int y) const;
    int    blows(int x, int y, double from, double to) const;
    int    threat(int x, int y, int within) const;

public:
    static int builtin_terrain(lua_State* L);
    static int builtin_terrain_gc(lua_State* L);
    static int builtin_view(lua_State* L);
    static int builtin_view_gc(lua_State* L);
    static int builtin_at(lua_State* L);
    static int builtin_blows(lua_State* L);
    static int builtin_threat(lua_State* L);
    static int builtin_steps(lua_State* L);
};

} // namespace fb::bot::crew

#endif
