#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <fb/bot/crew/press.h>
#include <limits>
#include <new>

using namespace fb::bot::crew;

namespace {

constexpr double HUGE_TIME = std::numeric_limits<double>::infinity();

press::number read(lua_State* L, int index)
{
    return press::number{lua_tonumber(L, index), lua_isinteger(L, index) != 0};
}

press::number field(lua_State* L, int table, const char* name)
{
    lua_getfield(L, table, name);
    auto found = lua_isnil(L, -1) ? press::number{0, true} : read(L, -1);
    lua_pop(L, 1);
    return found;
}

void push(lua_State* L, const press::number& value)
{
    if (value.whole && std::isfinite(value.value))
        lua_pushinteger(L, static_cast<lua_Integer>(value.value));
    else
        lua_pushnumber(L, value.value);
}

press::number add(const press::number& left, const press::number& right)
{
    return press::number{left.value + right.value, left.whole && right.whole};
}

press::number sub(const press::number& left, const press::number& right)
{
    return press::number{left.value - right.value, left.whole && right.whole};
}

press::number mul(const press::number& left, const press::number& right)
{
    return press::number{left.value * right.value, left.whole && right.whole};
}

press::number larger(const press::number& left, const press::number& right)
{
    return right.value > left.value ? right : left;
}

press::number smaller(const press::number& left, const press::number& right)
{
    return right.value < left.value ? right : left;
}

} // namespace

bool press::nearest(const mob& mob, int slot, int gap) const
{
    for (auto index = size_t{0}; index < this->_others.size(); index++)
    {
        if (static_cast<int>(index) + 1 == slot)
            continue;

        auto& other = this->_others[index];
        if (std::abs(other.first - mob.x) + std::abs(other.second - mob.y) < gap)
            return false;
    }

    return true;
}

press::answer press::lasts(query& query) const
{
    auto due    = std::vector<number>{};
    auto every  = std::vector<number>{};
    auto ends   = std::vector<number>{};
    auto health = std::vector<number>{};
    auto rear   = std::vector<bool>{};
    auto force  = std::vector<number>{};
    auto soon   = std::vector<number>(QUEUE + 1);
    auto pace   = std::vector<number>(QUEUE + 1);
    auto coming = 0;
    auto free   = 0;
    for (auto step = 0; step < 4; step++)
    {
        if ((query.walks & (1 << step)) != 0)
            free++;
    }

    auto exposed = query.faced == false;
    for (auto& mob : this->_mobs)
    {
        auto gap = std::abs(mob.x - query.x) + std::abs(mob.y - query.y);
        if (gap == 1)
        {
            auto toward = mob.x > query.x ? 1 : mob.x < query.x ? 3
                                            : mob.y > query.y   ? 2
                                                                : 0;
            if ((query.walks & (1 << toward)) != 0)
                free--;

            auto at = due.size();
            due.emplace_back();
            every.emplace_back();
            health.emplace_back();
            rear.push_back(false);
            force.emplace_back();
            while (at > 0 && health[at - 1].value > mob.hp.value)
            {
                due[at]    = due[at - 1];
                every[at]  = every[at - 1];
                rear[at]   = rear[at - 1];
                health[at] = health[at - 1];
                force[at]  = force[at - 1];
                at--;
            }

            due[at]    = larger(larger(add(mob.acted, mob.period), query.now), mob.still);
            every[at]  = mob.period;
            rear[at]   = query.faced && mob.y * query.width + mob.x == query.back;
            health[at] = mob.hp;
            force[at]  = mob.share;
        }
        else if (mob.aimed == false || mob.aims == query.name)
        {
            auto acts  = larger(add(mob.acted, mob.period), mob.still);
            auto first = add(acts.value < query.now.value ? query.now : acts, mul(number{static_cast<double>(gap - 1), true}, mob.period));
            if (first.value < query.ahead.value && (coming < QUEUE || first.value < soon[coming].value) &&
                (mob.aimed || query.apart == false || this->nearest(mob, query.slot, gap)))
            {
                auto at = coming < QUEUE ? coming + 1 : coming;
                coming  = at;
                while (at > 1 && soon[at - 1].value > first.value)
                {
                    soon[at] = soon[at - 1];
                    pace[at] = pace[at - 1];
                    at--;
                }

                soon[at] = first;
                pace[at] = mob.period;
            }
        }
    }

    auto result = answer{};
    if (coming > 0)
    {
        result.contact = soon[1];
        result.met     = true;
    }

    auto count  = static_cast<int>(due.size());
    auto left   = query.left;
    auto lowest = query.left;
    auto spent  = number{0, true};
    ends.resize(count);
    for (auto index = 0; index < count; index++)
    {
        spent       = add(spent, health[index]);
        ends[index] = query.rate.value > 0 ? number{query.now.value + spent.value / query.rate.value, false} : number{HUGE_TIME, false};
    }

    if (exposed && count > 0)
    {
        rear[0] = true;
        exposed = false;
    }

    auto next  = 1;
    auto slots = count + free;
    while (count < slots && next <= coming)
    {
        due.push_back(soon[next]);
        every.push_back(pace[next]);
        rear.push_back(exposed);
        force.push_back(number{1, true});
        ends.push_back(number{HUGE_TIME, false});
        exposed = false;
        count++;
        next++;
    }

    while (true)
    {
        auto pick = -1;
        for (auto index = 0; index < count; index++)
        {
            if (due[index].value < query.till.value && (pick < 0 || due[index].value < due[pick].value))
                pick = index;
        }

        if (pick < 0)
        {
            result.lasting = number{HUGE_TIME, false};
            result.left    = lowest;
            return result;
        }

        if (due[pick].value >= ends[pick].value)
        {
            if (next <= coming)
            {
                due[pick]   = larger(ends[pick], soon[next]);
                every[pick] = pace[next];
                force[pick] = number{1, true};
                ends[pick]  = number{HUGE_TIME, false};
                next++;
            }
            else
            {
                due[pick] = number{HUGE_TIME, false};
            }

            continue;
        }

        for (auto& flow : query.mend)
        {
            while (flow.at.value <= due[pick].value)
            {
                left = smaller(query.most, add(left, flow.hp));
                if (flow.counted)
                    flow.left = sub(flow.left, number{1, true});

                flow.at = flow.counted && flow.left.value == 0 ? number{HUGE_TIME, false} : add(flow.at, flow.every);
            }
        }

        if (due[pick].value >= query.from.value)
        {
            auto blow = due[pick].value < query.first.value ? query.critical : query.hit;
            left      = sub(left, mul(mul(blow, force[pick]), rear[pick] ? query.behind : number{1, true}));
            lowest    = smaller(lowest, left);
        }

        if (left.value <= 0)
        {
            result.lasting = sub(due[pick], query.now);
            result.left    = left;
            return result;
        }

        due[pick] = add(due[pick], every[pick]);
    }
}

int press::builtin_press(lua_State* L)
{
    luaL_checktype(L, 1, LUA_TTABLE);
    luaL_checktype(L, 2, LUA_TTABLE);

    auto created = new (lua_newuserdata(L, sizeof(press))) press();
    auto view    = lua_gettop(L);
    luaL_setmetatable(L, press::METATABLE);

    lua_pushnil(L);
    while (lua_next(L, 1) != 0)
    {
        auto entry   = lua_gettop(L);
        auto found   = mob{};
        found.x      = static_cast<int>(field(L, entry, "x").value);
        found.y      = static_cast<int>(field(L, entry, "y").value);
        found.hp     = field(L, entry, "hp");
        found.acted  = field(L, entry, "acted");
        found.period = field(L, entry, "period");
        found.still  = field(L, entry, "still");
        found.id     = read(L, entry - 1);
        found.damage = field(L, entry, "damage");
        lua_getfield(L, entry, "aims");
        if (lua_isnil(L, -1) == false)
        {
            auto size   = size_t{0};
            auto text   = lua_tolstring(L, -1, &size);
            found.aimed = true;
            found.aims  = text != nullptr ? std::string(text, size) : std::string{};
        }

        created->_mobs.push_back(std::move(found));
        lua_settop(L, entry - 1);
    }

    auto worst = 0.0;
    for (auto& mob : created->_mobs)
    {
        worst = std::max(worst, mob.damage.value);
    }

    for (auto& mob : created->_mobs)
    {
        if (mob.damage.value > 0 && mob.damage.value < worst)
            mob.share = number{mob.damage.value / worst, false};
    }

    auto count = static_cast<int>(lua_rawlen(L, 2));
    for (auto index = 1; index + 1 <= count; index += 2)
    {
        lua_rawgeti(L, 2, index);
        lua_rawgeti(L, 2, index + 1);
        created->_others.emplace_back(static_cast<int>(lua_tointeger(L, -2)), static_cast<int>(lua_tointeger(L, -1)));
        lua_pop(L, 2);
    }

    lua_settop(L, view);
    return 1;
}

int press::builtin_press_gc(lua_State* L)
{
    static_cast<press*>(luaL_checkudata(L, 1, press::METATABLE))->~press();
    return 0;
}

int press::builtin_beside(lua_State* L)
{
    auto view    = static_cast<press*>(lua_touserdata(L, 1));
    auto x       = static_cast<int>(lua_tointeger(L, 2));
    auto y       = static_cast<int>(lua_tointeger(L, 3));
    auto now     = lua_tonumber(L, 4);
    auto pressed = 0;
    auto awake   = 0;
    auto period  = static_cast<const number*>(nullptr);
    for (auto& mob : view->_mobs)
    {
        if (std::abs(mob.x - x) + std::abs(mob.y - y) != 1)
            continue;

        pressed++;
        if (mob.still.value <= now)
            awake++;
        if (period == nullptr || mob.period.value < period->value)
            period = &mob.period;
    }

    if (pressed == 0)
    {
        for (auto& mob : view->_mobs)
        {
            if (period == nullptr || mob.period.value < period->value)
                period = &mob.period;
        }
    }

    lua_pushinteger(L, pressed);
    lua_pushinteger(L, awake);
    if (period != nullptr)
        push(L, *period);
    else
        lua_pushnil(L);
    return 3;
}

int press::builtin_nearing(lua_State* L)
{
    auto view = static_cast<press*>(lua_touserdata(L, 1));
    auto size = size_t{0};
    auto text = lua_tolstring(L, 2, &size);
    auto name = text != nullptr ? std::string(text, size) : std::string{};
    auto x    = static_cast<int>(lua_tointeger(L, 3));
    auto y    = static_cast<int>(lua_tointeger(L, 4));
    auto slot = static_cast<int>(lua_tointeger(L, 5));

    lua_newtable(L);
    auto count = lua_Integer{0};
    for (auto& mob : view->_mobs)
    {
        auto gap = std::abs(mob.x - x) + std::abs(mob.y - y);
        if (mob.aimed ? mob.aims != name : view->nearest(mob, slot, gap) == false)
            continue;

        push(L, mob.id);
        lua_rawseti(L, -2, ++count);
    }

    return 1;
}

int press::builtin_lasts(lua_State* L)
{
    auto view      = static_cast<press*>(lua_touserdata(L, 1));
    auto asked     = query{};
    auto size      = size_t{0};
    auto text      = lua_tolstring(L, 2, &size);
    asked.name     = text != nullptr ? std::string(text, size) : std::string{};
    asked.x        = static_cast<int>(lua_tointeger(L, 3));
    asked.y        = static_cast<int>(lua_tointeger(L, 4));
    asked.slot     = static_cast<int>(lua_tointeger(L, 5));
    asked.now      = read(L, 6);
    asked.ahead    = read(L, 7);
    asked.till     = read(L, 8);
    asked.from     = read(L, 9);
    asked.faced    = lua_isnil(L, 10) == false;
    asked.back     = static_cast<int>(lua_tointeger(L, 10));
    asked.width    = static_cast<int>(lua_tointeger(L, 11));
    asked.walks    = static_cast<int>(lua_tointeger(L, 12));
    asked.first    = read(L, 13);
    asked.left     = read(L, 14);
    asked.most     = read(L, 15);
    asked.rate     = read(L, 16);
    asked.hit      = read(L, 17);
    asked.critical = read(L, 18);
    asked.behind   = read(L, 19);
    asked.apart    = lua_toboolean(L, 20) != 0;
    if (lua_istable(L, 21))
    {
        auto count = static_cast<int>(lua_rawlen(L, 21));
        for (auto index = 1; index <= count; index++)
        {
            lua_rawgeti(L, 21, index);
            auto entry  = lua_gettop(L);
            auto found  = flow{};
            found.at    = field(L, entry, "at");
            found.every = field(L, entry, "every");
            found.hp    = field(L, entry, "hp");
            lua_getfield(L, entry, "left");
            found.counted = lua_isnil(L, -1) == false;
            if (found.counted)
                found.left = read(L, -1);

            asked.mend.push_back(found);
            lua_settop(L, entry - 1);
        }
    }

    auto found = view->lasts(asked);
    if (lua_istable(L, 21))
    {
        for (auto index = size_t{0}; index < asked.mend.size(); index++)
        {
            lua_rawgeti(L, 21, static_cast<lua_Integer>(index + 1));
            push(L, asked.mend[index].at);
            lua_setfield(L, -2, "at");
            if (asked.mend[index].counted)
            {
                push(L, asked.mend[index].left);
                lua_setfield(L, -2, "left");
            }

            lua_pop(L, 1);
        }
    }

    push(L, found.lasting);
    push(L, found.left);
    if (found.met)
        push(L, found.contact);
    else
        lua_pushnil(L);

    return 3;
}
