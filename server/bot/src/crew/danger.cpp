#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <fb/bot/crew/danger.h>
#include <limits>
#include <new>

using namespace fb::bot::crew;

terrain::terrain(int width, int height) :
    width(width),
    height(height),
    sides(static_cast<size_t>(width) * static_cast<size_t>(height), 0),
    faces(static_cast<size_t>(width) * static_cast<size_t>(height), 0),
    space(static_cast<size_t>(width) * static_cast<size_t>(height), 0)
{ }

void danger::add(int x, int y, double next, double period, int reach, bool aimed, bool beside)
{
    auto added   = mob{};
    added.x      = x;
    added.y      = y;
    added.next   = next;
    added.period = period;
    added.reach  = aimed ? reach : 0;
    added.aimed  = aimed;
    added.beside = beside;
    this->_mobs.push_back(added);
}

void danger::spread(const terrain& terrain)
{
    if (this->_mobs.empty())
        return;

    auto left   = std::numeric_limits<int>::max();
    auto top    = std::numeric_limits<int>::max();
    auto right  = std::numeric_limits<int>::min();
    auto bottom = std::numeric_limits<int>::min();
    auto total  = size_t{0};
    for (auto& mob : this->_mobs)
    {
        auto margin = std::max(mob.reach, 1);
        left        = std::min(left, mob.x - margin);
        top         = std::min(top, mob.y - margin);
        right       = std::max(right, mob.x + margin);
        bottom      = std::max(bottom, mob.y + margin);
        mob.window  = total;
        if (mob.reach > 0)
        {
            auto side  = static_cast<size_t>(mob.reach) * 2 + 1;
            total     += side * side;
        }
    }

    this->_left   = std::max(left, 0);
    this->_top    = std::max(top, 0);
    this->_width  = std::max(std::min(right, terrain.width - 1) - this->_left + 1, 0);
    this->_height = std::max(std::min(bottom, terrain.height - 1) - this->_top + 1, 0);
    this->_soonest.assign(static_cast<size_t>(this->_width) * static_cast<size_t>(this->_height), std::numeric_limits<double>::infinity());
    this->_steps.assign(total, danger::UNREACHED);

    auto mark = [this](int x, int y, double when) {
        auto column = x - this->_left;
        auto row    = y - this->_top;
        if (column < 0 || row < 0 || column >= this->_width || row >= this->_height)
            return;

        auto& soonest = this->_soonest[static_cast<size_t>(row) * this->_width + column];
        if (when < soonest)
            soonest = when;
    };

    auto queue = std::vector<int>{};
    for (const auto& mob : this->_mobs)
    {
        mark(mob.x, mob.y, mob.next);
        if (mob.beside)
        {
            mark(mob.x, mob.y - 1, mob.next);
            mark(mob.x + 1, mob.y, mob.next);
            mark(mob.x, mob.y + 1, mob.next);
            mark(mob.x - 1, mob.y, mob.next);
        }

        if (mob.reach <= 0 || mob.x < 0 || mob.y < 0 || mob.x >= terrain.width || mob.y >= terrain.height)
            continue;

        auto side   = mob.reach * 2 + 1;
        auto window = this->_steps.data() + mob.window;
        auto origin = mob.reach * side + mob.reach;
        auto head   = size_t{0};
        queue.clear();
        queue.push_back(origin);
        window[origin] = 0;
        while (head < queue.size())
        {
            auto at    = queue[head++];
            auto level = window[at];
            auto x     = mob.x + at % side - mob.reach;
            auto y     = mob.y + at / side - mob.reach;
            if (level >= 2 && std::abs(x - mob.x) + std::abs(y - mob.y) >= 2)
                mark(x, y, mob.next + (level - 1) * mob.period);

            if (level >= mob.reach)
                continue;

            auto open = terrain.sides[static_cast<size_t>(y) * terrain.width + x];
            if ((open & terrain::UP) != 0 && window[at - side] == danger::UNREACHED)
            {
                window[at - side] = static_cast<uint8_t>(level + 1);
                queue.push_back(at - side);
            }

            if ((open & terrain::RIGHT) != 0 && window[at + 1] == danger::UNREACHED)
            {
                window[at + 1] = static_cast<uint8_t>(level + 1);
                queue.push_back(at + 1);
            }

            if ((open & terrain::DOWN) != 0 && window[at + side] == danger::UNREACHED)
            {
                window[at + side] = static_cast<uint8_t>(level + 1);
                queue.push_back(at + side);
            }

            if ((open & terrain::LEFT) != 0 && window[at - 1] == danger::UNREACHED)
            {
                window[at - 1] = static_cast<uint8_t>(level + 1);
                queue.push_back(at - 1);
            }
        }
    }
}

int danger::steps(const mob& mob, int x, int y) const
{
    auto dx = x - mob.x;
    auto dy = y - mob.y;
    if (std::abs(dx) + std::abs(dy) > mob.reach)
        return danger::UNREACHED;

    auto side = mob.reach * 2 + 1;
    return this->_steps[mob.window + static_cast<size_t>(dy + mob.reach) * side + (dx + mob.reach)];
}

double danger::at(int x, int y) const
{
    auto column = x - this->_left;
    auto row    = y - this->_top;
    if (column >= 0 && row >= 0 && column < this->_width && row < this->_height)
        return this->_soonest[static_cast<size_t>(row) * this->_width + column];

    auto soonest = std::numeric_limits<double>::infinity();
    for (const auto& mob : this->_mobs)
    {
        auto gap = std::abs(mob.x - x) + std::abs(mob.y - y);
        if ((gap == 0 || (gap == 1 && mob.beside)) && mob.next < soonest)
            soonest = mob.next;
    }

    return soonest;
}

int danger::blows(int x, int y, double from, double to) const
{
    auto count = 0;
    for (const auto& mob : this->_mobs)
    {
        auto gap = std::abs(mob.x - x) + std::abs(mob.y - y);
        if (gap == 1 && mob.beside == false)
            continue;

        if (gap > 1)
        {
            gap = this->steps(mob, x, y);
            if (gap == danger::UNREACHED)
                continue;
        }

        auto first = mob.next + (gap > 1 ? gap - 1 : 0) * mob.period;
        if (first >= to)
            continue;

        if (first < from)
            first += std::floor((from - first + mob.period - 1) / mob.period) * mob.period;

        if (first < to)
            count++;
    }

    return count;
}

int danger::threat(int x, int y, int within) const
{
    auto count = 0;
    for (const auto& mob : this->_mobs)
    {
        if (mob.aimed == false)
            continue;

        auto gap = std::abs(mob.x - x) + std::abs(mob.y - y);
        if (gap <= 1 || (gap <= within && this->steps(mob, x, y) <= within))
            count++;
    }

    return count;
}

int danger::builtin_terrain(lua_State* L)
{
    auto width  = static_cast<int>(luaL_checkinteger(L, 1));
    auto height = static_cast<int>(luaL_checkinteger(L, 2));
    luaL_checktype(L, 3, LUA_TTABLE);
    luaL_checktype(L, 4, LUA_TTABLE);
    luaL_checktype(L, 5, LUA_TTABLE);
    auto most = luaL_checknumber(L, 6);

    auto created  = new (lua_newuserdata(L, sizeof(terrain))) terrain(width, height);
    created->most = most;
    luaL_setmetatable(L, terrain::METATABLE);
    for (auto key = 0; key < width * height; key++)
    {
        lua_rawgeti(L, 3, key);
        lua_rawgeti(L, 4, key);
        lua_rawgeti(L, 5, key);
        created->sides[key] = static_cast<uint8_t>(lua_tointeger(L, -3));
        created->faces[key] = static_cast<uint8_t>(lua_tointeger(L, -2));
        created->space[key] = lua_tonumber(L, -1);
        lua_pop(L, 3);
    }

    return 1;
}

int danger::builtin_terrain_gc(lua_State* L)
{
    static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE))->~terrain();
    return 0;
}

int danger::builtin_view(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    luaL_checktype(L, 2, LUA_TTABLE);
    auto name = lua_tostring(L, 3);
    auto now  = luaL_checknumber(L, 4);
    auto span = luaL_checknumber(L, 5);

    auto created   = new (lua_newuserdata(L, sizeof(danger))) danger();
    auto view      = lua_gettop(L);
    auto shortest  = std::numeric_limits<double>::infinity();
    auto count     = lua_Integer{0};
    created->whole = lua_isinteger(L, 4) != 0;
    luaL_setmetatable(L, danger::METATABLE);

    lua_pushnil(L);
    while (lua_next(L, 2) != 0)
    {
        auto entry = lua_gettop(L);
        lua_getfield(L, entry, "x");
        lua_getfield(L, entry, "y");
        lua_getfield(L, entry, "acted");
        lua_getfield(L, entry, "period");
        lua_getfield(L, entry, "aims");
        lua_getfield(L, entry, "still");
        lua_getfield(L, entry, "blocked");
        auto x         = static_cast<int>(lua_tointeger(L, entry + 1));
        auto y         = static_cast<int>(lua_tointeger(L, entry + 2));
        auto acted     = lua_tonumber(L, entry + 3);
        auto period    = lua_tonumber(L, entry + 4);
        auto aimed     = lua_isnil(L, entry + 5) || (name != nullptr && lua_isstring(L, entry + 5) && lua_rawequal(L, entry + 5, 3));
        auto next      = std::max({acted + period, now, lua_tonumber(L, entry + 6)});
        auto reach     = static_cast<int>(std::min(std::floor(span / period) + 2, double{danger::UNREACHED - 1}));
        created->whole = created->whole && lua_isinteger(L, entry + 3) != 0 && lua_isinteger(L, entry + 4) != 0;
        created->add(x, y, next, period, reach, aimed, aimed || lua_isnil(L, entry + 7) || lua_toboolean(L, entry + 7) != 0);
        shortest = std::min(shortest, period);
        count++;
        lua_settop(L, entry - 1);
    }

    created->count  = static_cast<int>(count);
    created->period = shortest;
    created->spread(*ground);
    lua_settop(L, view);
    lua_pushinteger(L, count);
    lua_pushnumber(L, shortest);
    return 3;
}

int danger::builtin_view_gc(lua_State* L)
{
    static_cast<danger*>(luaL_checkudata(L, 1, danger::METATABLE))->~danger();
    return 0;
}

int danger::builtin_at(lua_State* L)
{
    auto view = static_cast<danger*>(lua_touserdata(L, 1));
    auto when = view->at(static_cast<int>(lua_tointeger(L, 2)), static_cast<int>(lua_tointeger(L, 3)));
    if (view->whole && std::isfinite(when))
        lua_pushinteger(L, static_cast<lua_Integer>(when));
    else
        lua_pushnumber(L, when);

    return 1;
}

int danger::builtin_blows(lua_State* L)
{
    auto view = static_cast<danger*>(lua_touserdata(L, 1));
    lua_pushinteger(L, view->blows(static_cast<int>(lua_tointeger(L, 2)), static_cast<int>(lua_tointeger(L, 3)), lua_tonumber(L, 4), lua_tonumber(L, 5)));
    return 1;
}

int danger::builtin_threat(lua_State* L)
{
    auto view = static_cast<danger*>(lua_touserdata(L, 1));
    lua_pushinteger(L, view->threat(static_cast<int>(lua_tointeger(L, 2)), static_cast<int>(lua_tointeger(L, 3)), static_cast<int>(lua_tointeger(L, 4))));
    return 1;
}

int danger::builtin_steps(lua_State* L)
{
    auto view = static_cast<danger*>(lua_touserdata(L, 1));
    auto mx   = static_cast<int>(lua_tointeger(L, 2));
    auto my   = static_cast<int>(lua_tointeger(L, 3));
    auto x    = static_cast<int>(lua_tointeger(L, 4));
    auto y    = static_cast<int>(lua_tointeger(L, 5));
    for (const auto& mob : view->_mobs)
    {
        if (mob.x != mx || mob.y != my || mob.reach <= 0)
            continue;

        auto steps = view->steps(mob, x, y);
        if (steps == danger::UNREACHED)
            lua_pushboolean(L, 0);
        else
            lua_pushinteger(L, steps);

        return 1;
    }

    lua_pushnil(L);
    return 1;
}
