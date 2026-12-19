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

int perch::builtin_perch(lua_State* L)
{
    constexpr int MOBS = 1, TAKEN = 2, OPEN = 3, HARMS = 4, MEMBER = 5, SPEC = 6;

    auto width  = static_cast<int>(number(L, SPEC, "width"));
    auto height = static_cast<int>(number(L, SPEC, "height"));
    auto now    = number(L, SPEC, "now");
    auto reach  = std::pair<int, int>{static_cast<int>(number(L, SPEC, "sight_x")), static_cast<int>(number(L, SPEC, "sight_y"))};

    lua_getfield(L, SPEC, "lead_x");
    auto led = lua_isnil(L, -1) == false;
    lua_pop(L, 1);
    auto lead = std::pair<int, int>{static_cast<int>(number(L, SPEC, "lead_x")), static_cast<int>(number(L, SPEC, "lead_y"))};

    auto plain = std::vector<bool>{};
    lua_getfield(L, SPEC, "plain");
    for (auto index = lua_Integer{1};; index++)
    {
        auto kind = lua_rawgeti(L, -1, index);
        if (kind == LUA_TNIL)
        {
            lua_pop(L, 1);
            break;
        }

        plain.push_back(lua_toboolean(L, -1) != 0);
        lua_pop(L, 1);
    }
    lua_pop(L, 1);

    auto mobs  = std::vector<mob>{};
    auto spots = std::unordered_map<int, size_t>{};
    lua_pushnil(L);
    while (lua_next(L, MOBS) != 0)
    {
        auto entry = lua_gettop(L);
        auto found = mob{};
        found.x    = static_cast<int>(number(L, entry, "x"));
        found.y    = static_cast<int>(number(L, entry, "y"));
        auto key   = found.y * width + found.x;

        lua_rawgeti(L, TAKEN, key);
        auto standing = lua_rawequal(L, -1, entry) != 0;
        lua_pop(L, 1);
        if (standing == false)
        {
            lua_pop(L, 1);
            continue;
        }

        found.wake = std::max({number(L, entry, "acted") + number(L, entry, "period"), now, number(L, entry, "still")});

        lua_pushvalue(L, entry - 1);
        lua_rawget(L, HARMS);
        found.hunted = lua_istable(L, -1);
        if (found.hunted)
        {
            auto listed = lua_gettop(L);
            for (auto at = size_t{0}; at <= plain.size(); at++)
            {
                lua_rawgeti(L, listed, static_cast<lua_Integer>(at) + 1);
                found.harms.push_back(lua_tonumber(L, -1));
                lua_pop(L, 1);
            }
        }
        lua_pop(L, 1);

        spots[key] = mobs.size();
        mobs.push_back(std::move(found));
        lua_pop(L, 1);
    }

    lua_newtable(L);
    auto result = lua_gettop(L);
    auto seen   = std::unordered_map<int, bool>{};
    for (auto& origin : mobs)
    {
        if (origin.hunted == false)
            continue;

        for (auto step = 0; step < 4; step++)
        {
            auto x = origin.x + DX[step], y = origin.y + DY[step];
            if (x < 0 || y < 0 || x >= width || y >= height)
                continue;

            auto key = y * width + x;
            if (seen.emplace(key, true).second == false)
                continue;

            lua_rawgeti(L, OPEN, key);
            auto open = lua_isboolean(L, -1) && lua_toboolean(L, -1) != 0;
            lua_pop(L, 1);
            lua_rawgeti(L, TAKEN, key);
            auto held = lua_isnil(L, -1) == false && lua_rawequal(L, -1, MEMBER) == 0;
            lua_pop(L, 1);
            if (open == false || held)
                continue;

            if (led && (std::abs(lead.first - x) > reach.first || std::abs(lead.second - y) > reach.second))
                continue;

            auto found   = cell{};
            found.x      = x;
            found.y      = y;
            found.wake   = std::numeric_limits<double>::infinity();
            found.rivals = std::vector<double>(plain.size() + 1, 0);
            auto least   = 0.0;
            for (auto side = 0; side < 4; side++)
            {
                auto beside = spots.find((y + DY[side]) * width + x + DX[side]);
                if (beside == spots.end())
                    continue;

                auto& near = mobs[beside->second];
                if (std::abs(near.x - x) + std::abs(near.y - y) != 1)
                    continue;

                found.wake = std::min(found.wake, near.wake);
                if (near.hunted == false)
                    continue;

                found.hits += near.harms[0];
                for (auto at = size_t{1}; at <= plain.size(); at++)
                {
                    found.rivals[at] = std::max(found.rivals[at], near.harms[at]);
                    if (plain[at - 1])
                        least = std::max(least, found.rivals[at]);
                }
            }

            if (found.hits <= least)
                continue;

            lua_createtable(L, static_cast<int>(plain.size()), 5);
            lua_pushinteger(L, key);
            lua_setfield(L, -2, "key");
            lua_pushinteger(L, x);
            lua_setfield(L, -2, "x");
            lua_pushinteger(L, y);
            lua_setfield(L, -2, "y");
            lua_pushnumber(L, found.hits);
            lua_setfield(L, -2, "hits");
            lua_pushnumber(L, found.wake);
            lua_setfield(L, -2, "wake");
            for (auto at = size_t{1}; at <= plain.size(); at++)
            {
                lua_pushnumber(L, found.rivals[at]);
                lua_rawseti(L, -2, static_cast<lua_Integer>(at));
            }
            lua_rawseti(L, result, key);
        }
    }

    return 1;
}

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
