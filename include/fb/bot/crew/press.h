#ifndef __FB_BOT_CREW_PRESS_H__
#define __FB_BOT_CREW_PRESS_H__

extern "C"
{
#include <lua/lauxlib.h>
#include <lua/lua.h>
#include <lua/lualib.h>
}

#include <string>
#include <utility>
#include <vector>

namespace fb::bot::crew {

class press
{
public:
    static constexpr const char* METATABLE = "fb.bot.crew.press";
    static constexpr int         QUEUE     = 8;

    struct number
    {
        double value = 0;
        bool   whole = true;
    };

    struct mob
    {
        int         x = 0;
        int         y = 0;
        number      hp;
        number      acted;
        number      period;
        number      still;
        number      id;
        number      damage;
        number      share{1, true};
        bool        aimed = false;
        std::string aims;
    };

    struct flow
    {
        number at;
        number every;
        number hp;
        number left;
        bool   counted = false;
    };

    struct query
    {
        std::string       name;
        int               x     = 0;
        int               y     = 0;
        int               slot  = 0;
        int               back  = 0;
        bool              faced = false;
        int               width = 0;
        int               walks = 0;
        bool              apart = false;
        number            now;
        number            ahead;
        number            till;
        number            from;
        number            first;
        number            left;
        number            most;
        number            rate;
        number            hit;
        number            critical;
        number            behind;
        std::vector<flow> mend;
    };

    struct answer
    {
        number lasting;
        number left;
        number contact;
        bool   met = false;
    };

private:
    std::vector<mob>                 _mobs;
    std::vector<std::pair<int, int>> _others;

public:
    press()  = default;
    ~press() = default;

private:
    bool nearest(const mob& mob, int slot, int gap) const;

public:
    answer lasts(query& query) const;

public:
    static int builtin_press(lua_State* L);
    static int builtin_press_gc(lua_State* L);
    static int builtin_lasts(lua_State* L);
    static int builtin_beside(lua_State* L);
    static int builtin_nearing(lua_State* L);
};

} // namespace fb::bot::crew

#endif
