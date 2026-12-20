#include <algorithm>
#include <array>
#include <cmath>
#include <cstdlib>
#include <fb/bot/crew/perch.h>
#include <limits>

using namespace fb::bot::crew;

namespace {

constexpr int DX[] = {0, 1, 0, -1};
constexpr int DY[] = {-1, 0, 1, 0};

double number(lua_State* L, int table, const char* name)
{
    lua_getfield(L, table, name);
    auto found = lua_tonumber(L, -1);
    lua_pop(L, 1);
    return found;
}

} // namespace

int perch::builtin_angles(lua_State* L)
{
    constexpr int MOBS = 1, OPEN = 2, TAKEN = 3, CONE = 6, LAND = 7;

    auto width  = static_cast<int>(lua_tointeger(L, 4));
    auto height = static_cast<int>(lua_tointeger(L, 5));
    auto leaps  = lua_isnil(L, LAND) == false;
    auto land   = static_cast<int>(lua_tointeger(L, LAND));

    auto cone = std::vector<std::pair<int, int>>{};
    for (auto index = lua_Integer{1};; index++)
    {
        if (lua_rawgeti(L, CONE, index) == LUA_TNIL)
        {
            lua_pop(L, 1);
            break;
        }

        lua_rawgeti(L, -1, 1);
        lua_rawgeti(L, -2, 2);
        cone.emplace_back(static_cast<int>(lua_tointeger(L, -2)), static_cast<int>(lua_tointeger(L, -1)));
        lua_pop(L, 3);
    }

    auto hits = std::unordered_map<int, std::array<int, 4>>{};
    lua_pushnil(L);
    while (lua_next(L, MOBS) != 0)
    {
        auto entry = lua_gettop(L);
        auto mx    = static_cast<int>(number(L, entry, "x"));
        auto my    = static_cast<int>(number(L, entry, "y"));
        for (auto face = 0; face < 4; face++)
        {
            auto dx = DX[face], dy = DY[face];
            for (auto& [ahead, aside] : cone)
            {
                auto x = mx - dx * ahead + dy * aside, y = my - dy * ahead - dx * aside;
                if (x < 0 || y < 0 || x >= width || y >= height)
                    continue;

                if (leaps)
                {
                    auto lx = x + dx * land, ly = y + dy * land;
                    if (lx < 0 || ly < 0 || lx >= width || ly >= height)
                        continue;

                    lua_rawgeti(L, OPEN, ly * width + lx);
                    lua_rawgeti(L, TAKEN, ly * width + lx);
                    auto free = lua_isboolean(L, -2) && lua_toboolean(L, -2) != 0 && lua_isnil(L, -1);
                    lua_pop(L, 2);
                    if (free == false)
                        continue;
                }

                hits[y * width + x][face]++;
            }
        }
        lua_pop(L, 1);
    }

    lua_createtable(L, 0, static_cast<int>(hits.size()));
    for (auto& [tile, counts] : hits)
    {
        auto face = 0;
        for (auto next = 1; next < 4; next++)
        {
            if (counts[next] > counts[face])
                face = next;
        }

        lua_createtable(L, 0, 2);
        lua_pushinteger(L, counts[face]);
        lua_setfield(L, -2, "hits");
        lua_pushinteger(L, face + 1);
        lua_setfield(L, -2, "face");
        lua_rawseti(L, -2, tile);
    }

    return 1;
}
