#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <fb/bot/crew/danger.h>
#include <functional>
#include <limits>
#include <new>
#include <queue>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>

using namespace fb::bot::crew;

namespace {

constexpr int     DX[4]    = {0, 1, 0, -1};
constexpr int     DY[4]    = {-1, 0, 1, 0};
constexpr uint8_t LEAVE[4] = {0x02, 0x08, 0x01, 0x04};
constexpr uint8_t ENTER[4] = {0x01, 0x04, 0x02, 0x08};
constexpr uint8_t SIDES[4] = {terrain::UP, terrain::RIGHT, terrain::DOWN, terrain::LEFT};

} // namespace

terrain::terrain(int width, int height, const char* blocked, const char* collisions, int radius) :
    _spaces(static_cast<size_t>(width) * static_cast<size_t>(height), -1),
    width(width),
    height(height),
    radius(radius),
    most(2.0 * radius * (radius + 1) + 1),
    open(static_cast<size_t>(width) * static_cast<size_t>(height), 0),
    walls(static_cast<size_t>(width) * static_cast<size_t>(height), 0),
    sides(static_cast<size_t>(width) * static_cast<size_t>(height), 0),
    faces(static_cast<size_t>(width) * static_cast<size_t>(height), 0),
    marks(static_cast<size_t>(width) * static_cast<size_t>(height), 0),
    depths(static_cast<size_t>(width) * static_cast<size_t>(height), 0)
{
    for (size_t key = 0; key < this->open.size(); key++)
    {
        this->open[key]  = blocked[key] == 0 ? 1 : 0;
        this->walls[key] = static_cast<uint8_t>(collisions[key]);
    }

    for (auto y = 0; y < height; y++)
    {
        for (auto x = 0; x < width; x++)
        {
            auto key = static_cast<size_t>(y) * width + x;
            for (auto direction = 0; direction < 4; direction++)
            {
                auto tx = x + DX[direction];
                auto ty = y + DY[direction];
                if (tx < 0 || ty < 0 || tx >= width || ty >= height)
                    continue;

                auto to = static_cast<size_t>(ty) * width + tx;
                if (this->open[to] == 0)
                    continue;

                if (this->open[key] != 0)
                    this->faces[key]++;

                if ((this->walls[key] & LEAVE[direction]) == 0 && (this->walls[to] & ENTER[direction]) == 0)
                    this->sides[key] |= SIDES[direction];
            }
        }
    }
}

int terrain::space(size_t key)
{
    if (key >= this->_spaces.size())
        return 0;

    auto& kept = this->_spaces[key];
    if (kept >= 0)
        return kept;

    if (this->open[key] == 0)
        return kept = 0;

    auto side  = this->radius * 2 + 1;
    auto left  = static_cast<int>(key % this->width) - this->radius;
    auto top   = static_cast<int>(key / this->width) - this->radius;
    auto seen  = std::vector<uint8_t>(static_cast<size_t>(side) * side, 0);
    auto queue = std::vector<std::pair<size_t, int>>{
        {key, 0}
    };
    auto origin  = static_cast<size_t>(this->radius) * side + this->radius;
    seen[origin] = 1;
    for (size_t head = 0; head < queue.size(); head++)
    {
        auto [at, level] = queue[head];
        if (level >= this->radius)
            continue;

        auto x = static_cast<int>(at % this->width);
        auto y = static_cast<int>(at / this->width);
        for (auto direction = 0; direction < 4; direction++)
        {
            if ((this->sides[at] & SIDES[direction]) == 0)
                continue;

            auto tx     = x + DX[direction];
            auto ty     = y + DY[direction];
            auto window = static_cast<size_t>(ty - top) * side + (tx - left);
            if (seen[window] != 0)
                continue;

            seen[window] = 1;
            queue.emplace_back(static_cast<size_t>(ty) * this->width + tx, level + 1);
        }
    }

    return kept = static_cast<int>(queue.size());
}

bool danger::mob::strikes(int tx, int ty) const
{
    for (auto direction = 0; direction < 4; direction++)
    {
        if (tx == this->x + DX[direction] && ty == this->y + DY[direction])
            return (this->struck & SIDES[direction]) != 0;
    }

    return false;
}

void danger::add(int x, int y, double next, double period, int reach, bool aimed, uint8_t struck, uint8_t ways)
{
    auto added   = mob{};
    added.x      = x;
    added.y      = y;
    added.next   = next;
    added.period = period;
    added.reach  = aimed ? reach : 0;
    added.aimed  = aimed;
    added.struck = struck;
    added.ways   = ways;
    this->_mobs.push_back(added);
}

void danger::guess()
{
    for (auto& mob : this->_mobs)
    {
        if (mob.aimed || mob.ways == 0)
            continue;

        auto fill = std::array<double, 4>{};
        for (auto way = 0; way < 4; way++)
        {
            if ((mob.ways & SIDES[way]) == 0)
                continue;

            auto wx   = mob.x + DX[way];
            auto wy   = mob.y + DY[way];
            auto free = 1.0;
            for (const auto& other : this->_mobs)
            {
                if (&other == &mob || other.ways == 0 || other.next > mob.next)
                    continue;

                auto count = 0;
                auto leads = false;
                for (auto step = 0; step < 4; step++)
                {
                    if ((other.ways & SIDES[step]) == 0)
                        continue;

                    count++;
                    leads = leads || (other.x + DX[step] == wx && other.y + DY[step] == wy);
                }

                if (leads)
                    free *= 1.0 - 1.0 / count;
            }

            fill[way] = 1.0 - free;
        }

        for (auto side = 0; side < 4; side++)
        {
            auto chance = 1.0;
            for (auto way = 0; way < 4; way++)
            {
                if (way != side && (mob.ways & SIDES[way]) != 0)
                    chance *= fill[way];
            }

            mob.odds[side] = (mob.struck & SIDES[side]) != 0 ? 0.0 : chance;
        }
    }
}

double danger::rest(int x, int y, double spare, double arrive, double cap, int faces) const
{
    auto cost = [&](double safe) {
        return safe < cap ? faces * (cap - (safe > 0 ? safe : 0)) / this->period : 0.0;
    };

    auto risks = std::vector<std::pair<double, double>>{};
    for (const auto& mob : this->_mobs)
    {
        for (auto side = 0; side < 4; side++)
        {
            if (mob.odds[side] > 0 && mob.x + DX[side] == x && mob.y + DY[side] == y)
                risks.emplace_back(mob.next - arrive, mob.odds[side]);
        }
    }

    std::sort(risks.begin(), risks.end());
    auto left  = 1.0;
    auto total = 0.0;
    for (const auto& [when, odds] : risks)
    {
        if (when >= spare)
            break;

        total += left * odds * cost(when);
        left  *= 1.0 - odds;
    }

    return total + left * cost(spare);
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
        for (auto direction = 0; direction < 4; direction++)
        {
            if ((mob.struck & SIDES[direction]) != 0)
                mark(mob.x + DX[direction], mob.y + DY[direction], mob.next);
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
        if ((gap == 0 || (gap == 1 && mob.strikes(x, y))) && mob.next < soonest)
            soonest = mob.next;
    }

    return soonest;
}

double danger::due(const mob& mob, int x, int y, double from) const
{
    auto gap = std::abs(mob.x - x) + std::abs(mob.y - y);
    if (gap == 1 && mob.strikes(x, y) == false)
        return std::numeric_limits<double>::infinity();

    if (gap > 1)
    {
        gap = this->steps(mob, x, y);
        if (gap == danger::UNREACHED)
            return std::numeric_limits<double>::infinity();
    }

    auto first = mob.next + (gap > 1 ? gap - 1 : 0) * mob.period;
    if (first < from)
        first += std::floor((from - first + mob.period - 1) / mob.period) * mob.period;

    return first;
}

double danger::due(int x, int y, double from) const
{
    auto soonest = std::numeric_limits<double>::infinity();
    for (const auto& mob : this->_mobs)
    {
        soonest = std::min(soonest, this->due(mob, x, y, from));
    }

    return soonest;
}

int danger::blows(int x, int y, double from, double to) const
{
    auto count = 0;
    for (const auto& mob : this->_mobs)
    {
        if (this->due(mob, x, y, from) < to)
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
    auto width      = static_cast<int>(luaL_checkinteger(L, 1));
    auto height     = static_cast<int>(luaL_checkinteger(L, 2));
    auto blocked    = size_t{0};
    auto collisions = size_t{0};
    auto shut       = luaL_checklstring(L, 3, &blocked);
    auto walls      = luaL_checklstring(L, 4, &collisions);
    auto radius     = static_cast<int>(luaL_checkinteger(L, 5));
    auto size       = static_cast<size_t>(width) * static_cast<size_t>(height);
    luaL_argcheck(L, blocked >= size, 3, "short grid");
    luaL_argcheck(L, collisions >= size, 4, "short grid");

    auto closed = std::string(shut, size);
    if (lua_isstring(L, 6) != 0)
    {
        auto warps  = size_t{0};
        auto warped = lua_tolstring(L, 6, &warps);
        luaL_argcheck(L, warps >= size, 6, "short grid");
        for (size_t key = 0; key < size; key++)
            closed[key] = static_cast<char>(closed[key] != 0 || warped[key] != 0 ? 1 : 0);
    }

    auto created = new (lua_newuserdata(L, sizeof(terrain))) terrain(width, height, closed.data(), walls, radius);
    luaL_setmetatable(L, terrain::METATABLE);

    auto clear = std::vector<int>(size, -1);
    auto rim   = std::vector<size_t>{};
    for (size_t key = 0; key < size; key++)
    {
        if (created->sides[key] != (terrain::UP | terrain::RIGHT | terrain::DOWN | terrain::LEFT))
        {
            clear[key] = 0;
            rim.push_back(key);
        }
    }
    for (size_t head = 0; head < rim.size(); head++)
    {
        auto key = rim[head];
        auto x   = static_cast<int>(key % width);
        auto y   = static_cast<int>(key / width);
        for (auto direction = 0; direction < 4; direction++)
        {
            auto tx = x + DX[direction];
            auto ty = y + DY[direction];
            if (tx < 0 || ty < 0 || tx >= width || ty >= height)
                continue;

            auto to = static_cast<size_t>(ty) * width + tx;
            if (clear[to] >= 0)
                continue;

            clear[to] = clear[key] + 1;
            rim.push_back(to);
        }
    }

    auto land  = std::vector<int>(size, 0);
    auto lands = 0;
    auto queue = std::vector<size_t>{};
    for (size_t key = 0; key < size; key++)
    {
        if (created->open[key] == 0 || land[key] != 0)
            continue;

        land[key] = ++lands;
        queue.assign(1, key);
        for (size_t head = 0; head < queue.size(); head++)
        {
            auto at = queue[head];
            auto x  = static_cast<int>(at % width);
            auto y  = static_cast<int>(at / width);
            for (auto direction = 0; direction < 4; direction++)
            {
                if ((created->sides[at] & SIDES[direction]) == 0)
                    continue;

                auto to = static_cast<size_t>(y + DY[direction]) * width + (x + DX[direction]);
                if (land[to] != 0)
                    continue;

                land[to] = lands;
                queue.push_back(to);
            }
        }
    }

    auto tables = lua_gettop(L) + 1;
    for (auto index = 0; index < 7; index++)
        lua_createtable(L, 0, static_cast<int>(size));

    for (size_t key = 0; key < size; key++)
    {
        auto at   = static_cast<lua_Integer>(key);
        auto open = created->open[key] != 0;
        auto ways = 0;
        for (auto direction = 0; direction < 4; direction++)
            ways += (created->sides[key] & SIDES[direction]) != 0 ? 1 : 0;

        lua_pushboolean(L, open);
        lua_rawseti(L, tables, at);
        lua_pushinteger(L, created->walls[key]);
        lua_rawseti(L, tables + 1, at);
        lua_pushinteger(L, open ? ways : 0);
        lua_rawseti(L, tables + 2, at);
        lua_pushinteger(L, created->faces[key]);
        lua_rawseti(L, tables + 3, at);
        lua_pushinteger(L, created->sides[key]);
        lua_rawseti(L, tables + 4, at);
        lua_pushinteger(L, clear[key]);
        lua_rawseti(L, tables + 5, at);
        if (land[key] != 0)
        {
            lua_pushinteger(L, land[key]);
            lua_rawseti(L, tables + 6, at);
        }
    }

    return 8;
}

int danger::builtin_space(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    auto key    = luaL_checkinteger(L, 2);
    if (key < 0 || static_cast<size_t>(key) >= ground->open.size())
    {
        lua_pushnil(L);
        return 1;
    }

    lua_pushinteger(L, ground->space(static_cast<size_t>(key)));
    return 1;
}

int danger::builtin_terrain_gc(lua_State* L)
{
    static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE))->~terrain();
    return 0;
}

int danger::builtin_pocket(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    auto x      = static_cast<int>(luaL_checknumber(L, 2));
    auto y      = static_cast<int>(luaL_checknumber(L, 3));
    auto limit  = static_cast<int>(luaL_checkinteger(L, 4));
    luaL_checktype(L, 5, LUA_TTABLE);
    luaL_checktype(L, 6, LUA_TTABLE);
    luaL_checktype(L, 7, LUA_TTABLE);
    auto width = ground->width;
    if (x < 0 || y < 0 || x >= width || y >= ground->height)
        return 0;

    const int offsets[4] = {-width, 1, width, -1};
    auto      near       = std::unordered_set<size_t>{};
    lua_pushnil(L);
    while (lua_next(L, 5) != 0)
    {
        lua_getfield(L, -1, "x");
        lua_getfield(L, -2, "y");
        auto mx = static_cast<int>(lua_tonumber(L, -2));
        auto my = static_cast<int>(lua_tonumber(L, -1));
        lua_pop(L, 3);
        if (mx < 0 || my < 0 || mx >= width || my >= ground->height || std::abs(mx - x) + std::abs(my - y) > limit + 1)
            continue;

        auto at = static_cast<size_t>(my) * width + mx;
        for (auto direction = 0; direction < 4; direction++)
        {
            if ((ground->sides[at] & SIDES[direction]) != 0)
                near.insert(static_cast<size_t>(static_cast<long long>(at) + offsets[direction]));
        }
    }

    auto start = static_cast<size_t>(y) * width + x;
    if (near.contains(start))
        return 0;

    auto held = [&](size_t key) {
        auto found = lua_rawgeti(L, 6, static_cast<lua_Integer>(key)) != LUA_TNIL;
        lua_pop(L, 1);
        return found;
    };
    auto crewed = [&](size_t key) {
        lua_rawgeti(L, 6, static_cast<lua_Integer>(key));
        lua_getfield(L, -1, "name");
        lua_gettable(L, 7);
        auto same = lua_rawequal(L, -1, -2) != 0;
        lua_pop(L, 2);
        return same;
    };
    auto touched = false;
    auto wide    = false;
    auto spread  = [&](bool through) {
        auto queue = std::vector<std::pair<size_t, int>>{
            {start, 0}
        };
        auto past = std::unordered_set<size_t>{start};
        for (size_t head = 0; head < queue.size() && touched == false; head++)
        {
            auto [at, level] = queue[head];
            wide             = wide || level >= limit;
            for (auto direction = 0; direction < 4 && level < limit; direction++)
            {
                if ((ground->sides[at] & SIDES[direction]) == 0)
                    continue;

                auto to = static_cast<size_t>(static_cast<long long>(at) + offsets[direction]);
                if (past.contains(to))
                    continue;

                auto occupied = held(to);
                if (occupied && (through == false || crewed(to) == false))
                    continue;

                touched = touched || (occupied == false && near.contains(to));
                past.insert(to);
                queue.emplace_back(to, level + 1);
            }
        }
        return queue;
    };
    auto inside = spread(false);
    if (touched)
        return 0;

    if (wide)
    {
        spread(true);
        if (touched == false)
            return 0;
    }

    lua_createtable(L, 0, static_cast<int>(inside.size()));
    for (auto& [key, level] : inside)
    {
        lua_pushboolean(L, 1);
        lua_rawseti(L, -2, static_cast<lua_Integer>(key));
    }
    return 1;
}

int danger::builtin_airy(lua_State* L)
{
    using step = std::pair<double, size_t>;

    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    luaL_checktype(L, 2, LUA_TTABLE);
    auto size  = ground->open.size();
    auto costs = std::vector<double>(size, std::numeric_limits<double>::infinity());
    auto queue = std::priority_queue<step, std::vector<step>, std::greater<step>>{};
    auto shut  = std::vector<uint8_t>(size, 0);
    auto edge  = std::vector<size_t>{};
    if (lua_istable(L, 3))
    {
        lua_pushnil(L);
        while (lua_next(L, 3) != 0)
        {
            auto key = lua_tointeger(L, -2);
            if (key >= 0 && static_cast<size_t>(key) < size)
                shut[key] = 1;
            lua_pop(L, 1);
        }
    }
    auto count = static_cast<lua_Integer>(lua_rawlen(L, 2));
    for (auto index = lua_Integer{1}; index <= count; index++)
    {
        lua_rawgeti(L, 2, index);
        auto key = lua_tointeger(L, -1);
        lua_pop(L, 1);
        if (key < 0 || static_cast<size_t>(key) >= size)
            continue;

        costs[key] = 0;
        queue.emplace(0.0, static_cast<size_t>(key));
    }

    const int offsets[4] = {-ground->width, 1, ground->width, -1};
    auto      done       = std::vector<uint8_t>(size, 0);
    auto      expand     = [&](size_t at) {
        for (auto direction = 0; direction < 4; direction++)
        {
            if ((ground->sides[at] & SIDES[direction]) == 0)
                continue;

            auto to    = static_cast<size_t>(static_cast<long long>(at) + offsets[direction]);
            auto whole = costs[at] + ground->most / std::max(1, ground->space(to));
            if (done[to] != 0 || whole >= costs[to])
                continue;

            costs[to] = whole;
            queue.emplace(whole, to);
        }
    };
    auto drain = [&](bool through) {
        while (queue.empty() == false)
        {
            auto [cost, at] = queue.top();
            queue.pop();
            if (done[at] != 0)
                continue;

            done[at] = 1;
            if (through || shut[at] == 0 || cost == 0)
                expand(at);
            else
                edge.push_back(at);
        }
    };
    drain(false);
    for (auto at : edge)
    {
        auto beyond = 0.0;
        for (auto direction = 0; direction < 4; direction++)
        {
            if ((ground->sides[at] & SIDES[direction]) == 0)
                continue;

            auto to = static_cast<size_t>(static_cast<long long>(at) + offsets[direction]);
            if (done[to] != 0 && shut[to] == 0)
                beyond = std::max(beyond, costs[to]);
        }
        costs[at] = std::max(costs[at], beyond + ground->most / std::max(1, ground->space(at)));
    }
    for (auto at : edge)
    {
        expand(at);
    }
    drain(true);

    lua_createtable(L, 0, static_cast<int>(size));
    for (size_t key = 0; key < size; key++)
    {
        if (costs[key] == std::numeric_limits<double>::infinity())
            continue;

        lua_pushnumber(L, costs[key]);
        lua_rawseti(L, -2, static_cast<lua_Integer>(key));
    }
    return 1;
}

int danger::builtin_sealing(lua_State* L)
{
    using step = std::pair<double, size_t>;

    constexpr auto NEVER = std::numeric_limits<double>::infinity();

    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    luaL_checktype(L, 2, LUA_TTABLE);
    luaL_checktype(L, 3, LUA_TTABLE);
    auto pace  = luaL_checknumber(L, 4);
    auto limit = luaL_checknumber(L, 5);
    auto size  = ground->open.size();

    const int offsets[4] = {-ground->width, 1, ground->width, -1};
    auto      each       = [&](size_t at, auto&& visit) {
        for (auto direction = 0; direction < 4; direction++)
        {
            if ((ground->sides[at] & SIDES[direction]) != 0)
                visit(static_cast<size_t>(static_cast<long long>(at) + offsets[direction]));
        }
    };

    struct front
    {
        double due;
        size_t at;
        double period;

        bool operator> (const front& other) const
        {
            return this->due > other.due;
        }
    };
    auto shut   = std::vector<double>(size, NEVER);
    auto fronts = std::priority_queue<front, std::vector<front>, std::greater<front>>{};
    auto count  = static_cast<lua_Integer>(lua_rawlen(L, 3));
    for (auto index = lua_Integer{1}; index <= count; index++)
    {
        lua_rawgeti(L, 3, index);
        lua_getfield(L, -1, "key");
        lua_getfield(L, -2, "due");
        lua_getfield(L, -3, "period");
        auto key    = lua_tointeger(L, -3);
        auto due    = lua_tonumber(L, -2);
        auto period = lua_tonumber(L, -1);
        lua_pop(L, 4);
        if (key < 0 || static_cast<size_t>(key) >= size)
            continue;

        shut[key] = 0;
        each(static_cast<size_t>(key), [&](size_t to) {
            fronts.push({due, to, period});
        });
    }
    while (fronts.empty() == false)
    {
        auto [due, at, period] = fronts.top();
        fronts.pop();
        if (due >= shut[at])
            continue;

        shut[at] = due;
        each(at, [&](size_t to) {
            if (due + period < shut[to])
                fronts.push({due + period, to, period});
        });
    }

    auto last  = std::vector<double>(size, -NEVER);
    auto until = std::vector<double>(size, -NEVER);
    auto done  = std::vector<uint8_t>(size, 0);
    auto queue = std::priority_queue<step>{};
    count      = static_cast<lua_Integer>(lua_rawlen(L, 2));
    for (auto index = lua_Integer{1}; index <= count; index++)
    {
        lua_rawgeti(L, 2, index);
        auto key = lua_tointeger(L, -1);
        lua_pop(L, 1);
        if (key < 0 || static_cast<size_t>(key) >= size)
            continue;

        last[key]  = NEVER;
        until[key] = shut[key];
        queue.emplace(until[key], static_cast<size_t>(key));
    }
    while (queue.empty() == false)
    {
        auto [due, at] = queue.top();
        queue.pop();
        if (done[at] != 0)
            continue;

        done[at] = 1;
        each(at, [&](size_t to) {
            last[to]  = std::max(last[to], due - pace);
            auto open = std::min(shut[to], last[to]);
            if (done[to] == 0 && open > until[to])
            {
                until[to] = open;
                queue.emplace(open, to);
            }
        });
    }

    lua_newtable(L);
    for (size_t key = 0; key < size; key++)
    {
        if (ground->open[key] == 0 || last[key] >= limit)
            continue;

        lua_pushnumber(L, std::max(0.0, last[key]));
        lua_rawseti(L, -2, static_cast<lua_Integer>(key));
    }
    return 1;
}

int danger::builtin_angles(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    luaL_checktype(L, 2, LUA_TTABLE);
    luaL_checktype(L, 3, LUA_TTABLE);
    luaL_checktype(L, 5, LUA_TTABLE);
    auto land   = lua_isnoneornil(L, 4) ? 0 : static_cast<int>(luaL_checkinteger(L, 4));
    auto need   = luaL_checknumber(L, 6);
    auto width  = ground->width;
    auto height = ground->height;
    auto inside = [&](int x, int y) {
        return x >= 0 && y >= 0 && x < width && y < height;
    };
    auto spots = std::vector<std::pair<int, int>>{};
    lua_pushnil(L);
    while (lua_next(L, 2) != 0)
    {
        lua_getfield(L, -1, "x");
        lua_getfield(L, -2, "y");
        auto x = static_cast<int>(lua_tonumber(L, -2));
        auto y = static_cast<int>(lua_tonumber(L, -1));
        lua_pop(L, 3);
        if (inside(x, y))
            spots.emplace_back(x, y);
    }

    lua_newtable(L);
    auto found = lua_gettop(L);
    if (spots.size() < need)
        return 1;

    const int offsets[4][2] = {
        {0,  -1},
        {1,  0 },
        {0,  1 },
        {-1, 0 }
    };
    auto best    = std::vector<int>(ground->open.size(), 0);
    auto hits    = std::vector<int>(ground->open.size(), 0);
    auto touched = std::vector<size_t>{};
    for (auto face = 0; face < 4; face++)
    {
        lua_rawgeti(L, 3, face + 1);
        luaL_checktype(L, -1, LUA_TTABLE);
        auto size = static_cast<int>(lua_rawlen(L, -1));
        touched.clear();
        for (auto index = 1; index < size; index += 2)
        {
            lua_rawgeti(L, -1, index);
            lua_rawgeti(L, -2, index + 1);
            auto dx = static_cast<int>(lua_tonumber(L, -2));
            auto dy = static_cast<int>(lua_tonumber(L, -1));
            lua_pop(L, 2);
            for (auto& [mx, my] : spots)
            {
                if (inside(mx - dx, my - dy) == false)
                    continue;

                auto key = static_cast<size_t>(my - dy) * width + (mx - dx);
                if (hits[key]++ == 0)
                    touched.push_back(key);
            }
        }
        lua_pop(L, 1);

        for (auto key : touched)
        {
            auto count = std::exchange(hits[key], 0);
            if (count < need || count <= best[key])
                continue;

            if (land > 0)
            {
                auto lx    = static_cast<int>(key % width);
                auto ly    = static_cast<int>(key / width);
                auto clear = true;
                for (auto step = 0; step < land && clear; step++)
                {
                    lx    += offsets[face][0];
                    ly    += offsets[face][1];
                    clear  = inside(lx, ly) && ground->open[static_cast<size_t>(ly) * width + lx] != 0;
                }
                if (clear == false)
                    continue;

                auto held = lua_rawgeti(L, 5, static_cast<lua_Integer>(ly) * width + lx) != LUA_TNIL;
                lua_pop(L, 1);
                if (held)
                    continue;
            }
            best[key] = count;
            lua_pushinteger(L, count);
            lua_rawseti(L, found, static_cast<lua_Integer>(key));
        }
    }
    return 1;
}

int danger::builtin_view(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    luaL_checktype(L, 2, LUA_TTABLE);
    auto name = lua_tostring(L, 3);
    auto now  = luaL_checknumber(L, 4);
    auto span = luaL_checknumber(L, 5);
    luaL_checktype(L, 6, LUA_TTABLE);
    luaL_checktype(L, 7, LUA_TTABLE);

    auto here = lua_Integer{-1};
    if (name != nullptr && lua_getfield(L, 7, name) == LUA_TTABLE)
    {
        lua_getfield(L, -1, "x");
        lua_getfield(L, -2, "y");
        here = static_cast<lua_Integer>(lua_tonumber(L, -1)) * ground->width + static_cast<lua_Integer>(lua_tonumber(L, -2));
    }

    lua_settop(L, 7);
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
        auto x         = static_cast<int>(lua_tointeger(L, entry + 1));
        auto y         = static_cast<int>(lua_tointeger(L, entry + 2));
        auto acted     = lua_tonumber(L, entry + 3);
        auto period    = lua_tonumber(L, entry + 4);
        auto aimed     = lua_isnil(L, entry + 5) || (name != nullptr && lua_isstring(L, entry + 5) && lua_rawequal(L, entry + 5, 3));
        auto next      = std::max({acted + period, now, lua_tonumber(L, entry + 6)});
        auto reach     = static_cast<int>(std::min(std::floor(span / period) + 2, double{danger::UNREACHED - 1}));
        created->whole = created->whole && lua_isinteger(L, entry + 3) != 0 && lua_isinteger(L, entry + 4) != 0;
        auto struck    = danger::AROUND;
        auto taken     = uint8_t{0};
        if (aimed == false && lua_isstring(L, entry + 5) == 0)
            struck = 0;
        else if (lua_isstring(L, entry + 5) != 0 && lua_getfield(L, 7, lua_tostring(L, entry + 5)) == LUA_TTABLE)
        {
            lua_getfield(L, -1, "x");
            lua_getfield(L, -2, "y");
            auto wide = static_cast<int>(lua_tonumber(L, -2)) - x;
            auto tall = static_cast<int>(lua_tonumber(L, -1)) - y;
            auto free = uint8_t{0};
            auto all  = uint8_t{0};
            auto ways = 0;
            for (auto direction = 0; direction < 4; direction++)
            {
                auto key  = static_cast<lua_Integer>(y + DY[direction]) * ground->width + x + DX[direction];
                auto open = x >= 0 && y >= 0 && x < ground->width && y < ground->height && (ground->sides[static_cast<size_t>(y) * ground->width + x] & SIDES[direction]) != 0;
                if (open == false || wide * DX[direction] + tall * DY[direction] <= 0 || (key != here && lua_rawgeti(L, 6, key) != LUA_TNIL))
                    continue;

                free  = SIDES[direction];
                all  |= free;
                ways++;
            }

            if (std::abs(wide) + std::abs(tall) > 1)
                taken = all;

            if (aimed)
                struck = danger::AROUND;
            else if (std::abs(wide) + std::abs(tall) <= 1 || ways > 1)
                struck = 0;
            else if (ways == 1)
                struck = free;
        }

        created->add(x, y, next, period, reach, aimed, struck, taken);
        shortest = std::min(shortest, period);
        count++;
        lua_settop(L, entry - 1);
    }

    created->count  = static_cast<int>(count);
    created->period = shortest;
    created->guess();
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

int danger::builtin_paths(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    luaL_checktype(L, 2, LUA_TTABLE);
    luaL_checktype(L, 3, LUA_TTABLE);

    auto width = ground->width;
    auto size  = ground->open.size();
    auto steps = std::vector<int>(size, -1);
    auto near  = std::vector<int>(size, 0);
    auto doors = std::vector<uint8_t>(size, 0);
    auto hops  = std::vector<uint8_t>(size, 0);
    auto found = std::vector<size_t>{};
    auto any   = false;

    auto field = [L](int index, const char* name) {
        lua_getfield(L, index, name);
        auto value = static_cast<int>(lua_tointeger(L, -1));
        lua_pop(L, 1);
        return value;
    };

    auto landings = std::unordered_map<size_t, std::vector<std::pair<int, int>>>{};
    auto count    = static_cast<lua_Integer>(lua_rawlen(L, 3));
    for (lua_Integer index = 1; index <= count; index++)
    {
        lua_rawgeti(L, 3, index);
        auto top = lua_gettop(L);
        auto key = static_cast<size_t>(field(top, "ly")) * width + static_cast<size_t>(field(top, "lx"));
        landings[key].emplace_back(field(top, "x"), field(top, "y"));
        lua_pop(L, 1);
    }

    auto walked = std::vector<int>(size, -1);
    auto close  = std::vector<int>(size, 0);
    auto door   = std::vector<uint8_t>(size, 0);
    auto hopped = std::vector<uint8_t>(size, 0);
    auto queue  = std::vector<size_t>{};
    auto enter  = [&](int x, int y, int cost, bool hop) {
        for (auto direction = 0; direction < 4; direction++)
        {
            auto tx = x - DX[direction];
            auto ty = y - DY[direction];
            if (tx < 0 || ty < 0 || tx >= width || ty >= ground->height)
                continue;

            auto key = static_cast<size_t>(ty) * width + tx;
            if (ground->open[key] == 0 || (ground->walls[key] & LEAVE[direction]) != 0 || walked[key] >= 0)
                continue;

            door[key]   = static_cast<uint8_t>(direction + 1);
            walked[key] = cost;
            hopped[key] = hop ? 1 : 0;
            close[key]  = 0;
            queue.push_back(key);
        }
    };

    auto groups = static_cast<lua_Integer>(lua_rawlen(L, 2));
    for (lua_Integer group = 1; group <= groups; group++)
    {
        for (auto key : queue)
        {
            walked[key] = -1;
            door[key]   = 0;
            hopped[key] = 0;
            close[key]  = 0;
        }
        queue.clear();

        lua_rawgeti(L, 2, group);
        auto seeds = lua_gettop(L);
        count      = static_cast<lua_Integer>(lua_rawlen(L, seeds));
        for (lua_Integer index = 1; index <= count; index++)
        {
            lua_rawgeti(L, seeds, index);
            auto top = lua_gettop(L);
            enter(field(top, "x"), field(top, "y"), 0, false);
            lua_pop(L, 1);
        }
        lua_pop(L, 1);

        for (size_t head = 0; head < queue.size(); head++)
        {
            auto at   = queue[head];
            auto land = landings.find(at);
            if (land != landings.end())
            {
                for (auto& [x, y] : land->second)
                    enter(x, y, walked[at] + 1, true);
            }

            auto x = static_cast<int>(at % width);
            auto y = static_cast<int>(at / width);
            for (auto direction = 0; direction < 4; direction++)
            {
                if ((ground->sides[at] & SIDES[direction]) == 0)
                    continue;

                auto to = static_cast<size_t>(y + DY[direction]) * width + (x + DX[direction]);
                if (walked[to] >= 0)
                    continue;

                walked[to] = walked[at] + 1;
                close[to]  = close[at] + 1;
                queue.push_back(to);
            }
        }

        any = any || queue.empty() == false;
        for (auto key : queue)
        {
            if (steps[key] >= 0)
                continue;

            steps[key] = walked[key];
            near[key]  = close[key];
            doors[key] = door[key];
            hops[key]  = hopped[key];
            found.push_back(key);
        }
    }

    auto tables = lua_gettop(L) + 1;
    lua_createtable(L, 0, static_cast<int>(found.size()));
    lua_createtable(L, 0, 0);
    lua_createtable(L, 0, 0);
    lua_createtable(L, 0, static_cast<int>(found.size()));
    for (auto key : found)
    {
        auto at = static_cast<lua_Integer>(key);
        lua_pushinteger(L, steps[key]);
        lua_rawseti(L, tables, at);
        lua_pushinteger(L, near[key]);
        lua_rawseti(L, tables + 3, at);
        if (doors[key] != 0)
        {
            lua_pushinteger(L, doors[key]);
            lua_rawseti(L, tables + 1, at);
        }
        if (hops[key] != 0)
        {
            lua_pushboolean(L, 1);
            lua_rawseti(L, tables + 2, at);
        }
    }
    lua_pushboolean(L, any);
    return 5;
}

int danger::builtin_roomy(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    auto rx     = static_cast<int>(luaL_checkinteger(L, 2));
    auto ry     = static_cast<int>(luaL_checkinteger(L, 3));
    auto width  = ground->width;
    auto height = ground->height;
    auto sums   = std::vector<int>(ground->open.size(), 0);
    for (auto y = 0; y < height; y++)
    {
        auto row = 0;
        for (auto x = 0; x < width; x++)
        {
            auto key   = static_cast<size_t>(y) * width + x;
            row       += ground->open[key] != 0 ? 1 : 0;
            sums[key]  = row + (y > 0 ? sums[key - width] : 0);
        }
    }

    auto upto = [&](int x, int y) {
        if (x < 0 || y < 0)
            return 0;
        return sums[static_cast<size_t>(std::min(y, height - 1)) * width + std::min(x, width - 1)];
    };

    lua_createtable(L, 0, static_cast<int>(ground->open.size()));
    for (auto y = 0; y < height; y++)
    {
        for (auto x = 0; x < width; x++)
        {
            auto key = static_cast<size_t>(y) * width + x;
            if (ground->open[key] == 0)
                continue;

            auto left  = x - rx - 1;
            auto top   = y - ry - 1;
            auto right = x + rx;
            auto under = y + ry;
            lua_pushinteger(L, upto(right, under) - upto(left, under) - upto(right, top) + upto(left, top));
            lua_rawseti(L, -2, static_cast<lua_Integer>(key));
        }
    }
    return 1;
}

int danger::builtin_flow(lua_State* L)
{
    auto ground = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    auto x      = static_cast<int>(luaL_checkinteger(L, 2));
    auto y      = static_cast<int>(luaL_checkinteger(L, 3));
    auto limit  = lua_isnoneornil(L, 4) ? std::numeric_limits<double>::infinity() : luaL_checknumber(L, 4);
    auto till   = lua_isnoneornil(L, 5) ? lua_Integer{-1} : luaL_checkinteger(L, 5);
    auto shut   = lua_istable(L, 6) ? 6 : 0;
    auto width  = ground->width;
    auto goal   = static_cast<lua_Integer>(y) * width + x;

    lua_createtable(L, 0, 1);
    auto steps = lua_gettop(L);
    lua_pushinteger(L, 0);
    lua_rawseti(L, steps, goal);
    if (x < 0 || y < 0 || x >= width || y >= ground->height)
        return 1;

    if (++ground->round == 0)
    {
        std::fill(ground->marks.begin(), ground->marks.end(), 0);
        ground->round = 1;
    }
    auto  round  = ground->round;
    auto& marks  = ground->marks;
    auto& depths = ground->depths;
    auto  queue  = std::vector<size_t>{static_cast<size_t>(goal)};
    marks[goal]  = round;
    depths[goal] = 0;

    const int offsets[4] = {-width, 1, width, -1};
    for (size_t head = 0; head < queue.size(); head++)
    {
        auto at    = queue[head];
        auto level = depths[at];
        if (till >= 0 && static_cast<size_t>(till) < marks.size() && marks[till] == round && level > depths[till])
            break;

        if (level >= limit)
            continue;

        auto open = ground->sides[at];
        for (auto direction = 0; direction < 4; direction++)
        {
            if ((open & SIDES[direction]) == 0)
                continue;

            auto to = static_cast<size_t>(static_cast<long long>(at) + offsets[direction]);
            if (marks[to] == round)
                continue;

            if (shut != 0)
            {
                auto closed = lua_rawgeti(L, shut, static_cast<lua_Integer>(to)) != LUA_TNIL;
                lua_pop(L, 1);
                if (closed)
                    continue;
            }

            marks[to]  = round;
            depths[to] = level + 1;
            queue.push_back(to);
            lua_pushinteger(L, level + 1);
            lua_rawseti(L, steps, static_cast<lua_Integer>(to));
        }
    }
    return 1;
}
