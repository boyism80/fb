#ifndef __FB_BOT_CREW_LEGS_H__
#define __FB_BOT_CREW_LEGS_H__

#include <fb/bot/crew/danger.h>

namespace fb::bot::crew {

class legs
{
public:
    static constexpr int     DX[4]    = {0, 1, 0, -1};
    static constexpr int     DY[4]    = {-1, 0, 1, 0};
    static constexpr uint8_t SIDES[4] = {terrain::UP, terrain::RIGHT, terrain::DOWN, terrain::LEFT};

public:
    static int builtin_holds(lua_State* L);
    static int builtin_plan(lua_State* L);
};

class engine
{
public:
    static int builtin_open(lua_State* L);
};

} // namespace fb::bot::crew

#endif
