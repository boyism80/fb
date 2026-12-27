#ifndef __FB_BOT_CREW_DANGER_H__
#define __FB_BOT_CREW_DANGER_H__

extern "C"
{
#include <lua/lauxlib.h>
#include <lua/lua.h>
#include <lua/lualib.h>
}

#include <array>
#include <cstddef>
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

private:
    std::vector<int> _spaces;

public:
    std::vector<uint32_t> marks;
    std::vector<int>      depths;
    uint32_t              round = 0;

public:
    int                  width  = 0;
    int                  height = 0;
    int                  radius = 0;
    double               most   = 0;
    std::vector<uint8_t> open;
    std::vector<uint8_t> walls;
    std::vector<uint8_t> sides;
    std::vector<uint8_t> faces;

public:
    terrain(int width, int height, const char* blocked, const char* collisions, int radius);
    ~terrain() = default;

public:
    int space(size_t key);
};

class danger
{
public:
    static constexpr const char* METATABLE = "fb.bot.crew.danger";
    static constexpr uint8_t     UNREACHED = 0xFF;
    static constexpr uint8_t     AROUND    = terrain::UP | terrain::RIGHT | terrain::DOWN | terrain::LEFT;

    struct mob
    {
        int     x      = 0;
        int     y      = 0;
        int     reach  = 0;
        size_t  window = 0;
        double  next   = 0;
        double  period = 0;
        bool    aimed  = false;
        uint8_t struck = danger::AROUND;
        uint8_t ways   = 0;

        std::array<double, 4> odds{};

        bool strikes(int tx, int ty) const;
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
    void   add(int x, int y, double next, double period, int reach, bool aimed, uint8_t struck, uint8_t ways);
    void   guess();
    void   spread(const terrain& terrain);
    double at(int x, int y) const;
    double due(const mob& mob, int x, int y, double from) const;
    double due(int x, int y, double from) const;
    int    blows(int x, int y, double from, double to) const;
    int    threat(int x, int y, int within) const;
    double rest(int x, int y, double spare, double arrive, double cap, int faces) const;

public:
    static int builtin_terrain(lua_State* L);
    static int builtin_terrain_gc(lua_State* L);
    static int builtin_space(lua_State* L);
    static int builtin_paths(lua_State* L);
    static int builtin_roomy(lua_State* L);
    static int builtin_flow(lua_State* L);
    static int builtin_pocket(lua_State* L);
    static int builtin_airy(lua_State* L);
    static int builtin_sealing(lua_State* L);
    static int builtin_angles(lua_State* L);
    static int builtin_view(lua_State* L);
    static int builtin_view_gc(lua_State* L);
    static int builtin_at(lua_State* L);
    static int builtin_blows(lua_State* L);
    static int builtin_threat(lua_State* L);
    static int builtin_steps(lua_State* L);
};

} // namespace fb::bot::crew

#endif
