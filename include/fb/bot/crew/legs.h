#ifndef __FB_BOT_CREW_LEGS_H__
#define __FB_BOT_CREW_LEGS_H__

#include <fb/bot/crew/danger.h>
#include <unordered_map>
#include <vector>

namespace fb::bot::crew {

struct stroke
{
    int    kind  = 0;
    double at    = 0.0;
    double every = 0.0;
    double worth = 0.0;
    double spare = 0.0;
};

class legs
{
public:
    static constexpr int     KINDS    = 3;
    static constexpr int     DX[4]    = {0, 1, 0, -1};
    static constexpr int     DY[4]    = {-1, 0, 1, 0};
    static constexpr uint8_t SIDES[4] = {terrain::UP, terrain::RIGHT, terrain::DOWN, terrain::LEFT};

private:
    static std::vector<stroke> strokes(lua_State* L, int index);

public:
    static int builtin_holds(lua_State* L);
    static int builtin_plan(lua_State* L);
};

class pack
{
public:
    static constexpr const char* METATABLE = "fb.bot.crew.pack";

    struct offset
    {
        int dx = 0;
        int dy = 0;
    };

    struct mob
    {
        int    x      = 0;
        int    y      = 0;
        int    steps  = 0;
        double hp     = 0.0;
        double period = 0.0;
        double wakes  = 0.0;
        int    left   = 1;
        int    right  = 0;
        int    top    = 1;
        int    bottom = 0;
        bool   bound  = false;
        bool   comes  = false;
        bool   still  = false;
    };

    struct due
    {
        double at   = 0.0;
        double gain = 0.0;
    };

private:
    int                                                       _width  = 0;
    int                                                       _height = 0;
    int                                                       _here   = 0;
    int                                                       _turn   = 0;
    offset                                                    _reach;
    double                                                    _cost  = 0.0;
    double                                                    _ahead = 0.0;
    std::vector<uint8_t>                                      _shut;
    std::vector<uint8_t>                                      _taken;
    std::vector<int>                                          _held;
    std::vector<int>                                          _left;
    std::vector<mob>                                          _mobs;
    std::vector<offset>                                       _rings;
    std::vector<double>                                       _amounts;
    std::vector<due>                                          _dues;
    std::unordered_map<int, std::vector<std::vector<offset>>> _slots;

public:
    pack(const terrain& ground, const offset& reach, int here, double cost, double ahead);
    ~pack() = default;

private:
    const std::vector<offset>& slots(int dx, int dy, int steps);
    offset                     settle(const mob& mob, int x, int y);
    double                     amount(lua_State* L, int dx, int dy);

public:
    static int builtin_pack(lua_State* L);
    static int builtin_pack_gc(lua_State* L);
    static int builtin_weigh(lua_State* L);
};

class engine
{
public:
    static int builtin_open(lua_State* L);
};

} // namespace fb::bot::crew

#endif
