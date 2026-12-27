#include <algorithm>
#include <array>
#include <cmath>
#include <fb/bot/crew/activity.h>
#include <fb/bot/crew/legs.h>
#include <fb/bot/crew/press.h>
#include <limits>
#include <vector>

using namespace fb::bot::crew;

int legs::builtin_holds(lua_State* L)
{
    auto view   = static_cast<danger*>(lua_touserdata(L, 1));
    auto ground = static_cast<terrain*>(lua_touserdata(L, 2));
    auto x      = static_cast<int>(lua_tointeger(L, 5));
    auto y      = static_cast<int>(lua_tointeger(L, 6));
    auto from   = lua_tonumber(L, 7);
    auto pace   = lua_tonumber(L, 8);
    auto margin = lua_tonumber(L, 9);
    auto depth  = static_cast<int>(lua_tointeger(L, 10));
    auto whole  = view->whole && lua_isinteger(L, 8) != 0 && lua_isinteger(L, 9) != 0;
    auto vacant = [L](int key) {
        lua_rawgeti(L, 3, key);
        auto free = lua_isnil(L, -1) || lua_rawequal(L, -1, 4) != 0;
        lua_pop(L, 1);
        return free;
    };

    auto here  = view->at(x, y);
    auto leave = -std::numeric_limits<double>::infinity();
    auto sides = ground->sides[static_cast<size_t>(y) * ground->width + x];
    for (auto direction = 0; direction < 4; direction++)
    {
        auto tx = x + legs::DX[direction];
        auto ty = y + legs::DY[direction];
        if ((sides & legs::SIDES[direction]) != 0 && vacant(ty * ground->width + tx))
            leave = std::max(leave, view->at(tx, ty) - pace);
    }

    auto limit = (here < leave ? here : leave) - margin;
    auto fine  = false;
    if (limit >= from)
    {
        auto side                                               = (depth + 1) * 2 + 1;
        auto seen                                               = std::vector<uint8_t>(static_cast<size_t>(side) * side, 0);
        auto xs                                                 = std::vector<int>{x};
        auto ys                                                 = std::vector<int>{y};
        auto levels                                             = std::vector<int>{0};
        auto head                                               = size_t{0};
        seen[static_cast<size_t>(depth + 1) * side + depth + 1] = 1;
        while (head < xs.size() && fine == false)
        {
            auto cx    = xs[head];
            auto cy    = ys[head];
            auto level = levels[head];
            auto due   = limit + (level + 2) * pace + margin;
            auto open  = ground->sides[static_cast<size_t>(cy) * ground->width + cx];
            head++;
            for (auto direction = 0; direction < 4 && fine == false; direction++)
            {
                auto tx   = cx + legs::DX[direction];
                auto ty   = cy + legs::DY[direction];
                auto cell = static_cast<size_t>(ty - y + depth + 1) * side + (tx - x + depth + 1);
                if ((open & legs::SIDES[direction]) == 0 || seen[cell] != 0 || vacant(ty * ground->width + tx) == false)
                    continue;

                seen[cell] = 1;
                if (view->at(tx, ty) < due - (level == 0 ? pace : 0))
                    continue;

                if (level + 1 == depth)
                {
                    fine = true;
                }
                else
                {
                    xs.push_back(tx);
                    ys.push_back(ty);
                    levels.push_back(level + 1);
                }
            }
        }
    }

    lua_pushboolean(L, fine);
    if (whole && std::isfinite(limit))
        lua_pushinteger(L, static_cast<lua_Integer>(limit));
    else
        lua_pushnumber(L, limit);

    return 2;
}

std::vector<stroke> legs::strokes(lua_State* L, int index)
{
    auto found = std::vector<stroke>{};
    auto count = static_cast<int>(lua_rawlen(L, index));
    for (auto order = 1; order <= count; order++)
    {
        lua_rawgeti(L, index, order);
        auto one = stroke{};
        lua_getfield(L, -1, "kind");
        one.kind = static_cast<int>(lua_tointeger(L, -1)) - 1;
        lua_getfield(L, -2, "at");
        one.at = lua_tonumber(L, -1);
        lua_getfield(L, -3, "every");
        one.every = lua_tonumber(L, -1);
        lua_getfield(L, -4, "worth");
        one.worth = lua_tonumber(L, -1);
        lua_getfield(L, -5, "spare");
        one.spare = lua_tonumber(L, -1);
        lua_pop(L, 6);
        if (one.kind >= 0 && one.kind < legs::KINDS && one.every > 0)
            found.push_back(one);
    }

    return found;
}

int legs::builtin_plan(lua_State* L)
{
    auto view    = static_cast<danger*>(lua_touserdata(L, 1));
    auto ground  = static_cast<terrain*>(lua_touserdata(L, 2));
    auto x       = static_cast<int>(lua_tointeger(L, 4));
    auto y       = static_cast<int>(lua_tointeger(L, 5));
    auto now     = lua_tonumber(L, 6);
    auto pace    = lua_tonumber(L, 7);
    auto slack   = lua_tonumber(L, 8);
    auto limit   = static_cast<int>(lua_tointeger(L, 9));
    auto brave   = lua_tonumber(L, 10);
    auto exposed = lua_tonumber(L, 11);
    auto land    = lua_isfunction(L, 13) != 0;
    auto most    = static_cast<int>(std::floor(brave / exposed));
    if (lua_isinteger(L, 14) != 0)
        most = std::min(most, static_cast<int>(lua_tointeger(L, 14)));

    auto cap     = pace * limit;
    auto fine    = cap * ground->most;
    auto whole   = lua_isinteger(L, 7) != 0;
    auto side    = limit * 2 + 1;
    auto origin  = limit * side + limit;
    auto cost    = std::vector<int>(static_cast<size_t>(side) * side, -1);
    auto levels  = std::vector<int>(static_cast<size_t>(side) * side, 0);
    auto first   = std::vector<int>(static_cast<size_t>(side) * side, 0);
    auto leaped  = std::vector<uint8_t>(static_cast<size_t>(side) * side, 0);
    auto vaulted = std::vector<uint8_t>(static_cast<size_t>(side) * side, 0);
    auto laden   = std::vector<int>(static_cast<size_t>(side) * side, 0);
    auto lying   = lua_istable(L, 15) != 0;
    auto buckets = std::vector<std::vector<int>>(static_cast<size_t>(std::max(most, 0)) + 1);
    auto best    = -1;
    auto top     = 0.0;
    auto fight   = lua_istable(L, 16) != 0;
    auto toll    = fight ? lua_tonumber(L, 17) : 0.0;
    auto strokes = fight ? legs::strokes(L, 16) : std::vector<stroke>{};
    auto scores  = std::vector<double>(static_cast<size_t>(side) * side, 0.0);
    auto ties    = std::vector<double>(static_cast<size_t>(side) * side, 0.0);
    auto aim     = -1;
    auto peak    = 0.0;
    auto bond    = 0.0;
    auto yields  = std::array<double, legs::KINDS>{};
    auto paid    = 0.0;
    auto flow    = 0;
    auto dodge   = false;
    auto edge    = 0.0;
    auto near    = std::vector<int>(static_cast<size_t>(side) * side, -1);
    auto dues    = std::vector<int>(static_cast<size_t>(side) * side, 0);
    auto heads   = std::vector<int>(static_cast<size_t>(side) * side, 0);
    auto prior   = std::vector<int>(static_cast<size_t>(side) * side, -1);
    auto behind  = std::vector<int>(static_cast<size_t>(side) * side, -1);
    auto pause   = 0.0;
    auto direct  = false;
    if (fight)
    {
        auto queue   = std::vector<int>{origin};
        near[origin] = 0;
        for (auto head = size_t{0}; head < queue.size(); head++)
        {
            auto cell  = queue[head];
            auto level = near[cell];
            if (level >= limit)
                continue;

            auto cx     = x + cell % side - limit;
            auto cy     = y + cell / side - limit;
            auto key    = static_cast<size_t>(cy) * ground->width + cx;
            auto arrive = now + level * pace;
            auto leave  = arrive + pace + slack;
            for (auto direction = 0; direction < 4; direction++)
            {
                if ((ground->sides[key] & legs::SIDES[direction]) == 0)
                    continue;

                auto tx = cx + legs::DX[direction];
                auto ty = cy + legs::DY[direction];
                if (std::abs(tx - x) > limit || std::abs(ty - y) > limit)
                    continue;

                lua_rawgeti(L, 3, ty * ground->width + tx);
                auto taken = lua_isnil(L, -1) == false;
                lua_pop(L, 1);
                if (taken)
                    continue;

                auto to    = (ty - y + limit) * side + (tx - x + limit);
                auto total = dues[cell] + (view->at(tx, ty) < leave ? view->blows(tx, ty, arrive, leave) : 0);
                if (near[to] >= 0 && (near[to] != level + 1 || dues[to] <= total))
                    continue;

                if (near[to] < 0)
                    queue.push_back(to);

                near[to]  = level + 1;
                dues[to]  = total;
                heads[to] = cell == origin ? direction + 1 : heads[cell];
                prior[to] = cell;
            }
        }
    }

    auto roomy = [&](int fx, int fy, int bx, int by) {
        auto seen = std::vector<int>{fy * ground->width + fx};
        for (auto head = size_t{0}; head < seen.size() && static_cast<int>(seen.size()) < limit; head++)
        {
            auto sx = seen[head] % ground->width;
            auto sy = seen[head] / ground->width;
            for (auto direction = 0; direction < 4; direction++)
            {
                if ((ground->sides[seen[head]] & legs::SIDES[direction]) == 0)
                    continue;

                auto nx  = sx + legs::DX[direction];
                auto ny  = sy + legs::DY[direction];
                auto key = ny * ground->width + nx;
                if ((nx == bx && ny == by) || std::find(seen.begin(), seen.end(), key) != seen.end())
                    continue;

                lua_rawgeti(L, 3, key);
                auto vacant = lua_isnil(L, -1) || (nx == x && ny == y);
                lua_pop(L, 1);
                if (vacant)
                    seen.push_back(key);
            }
        }

        return static_cast<int>(seen.size()) >= limit;
    };

    auto sides  = std::array<int, 5>{};
    auto facing = 0.0;
    auto shut   = fight && lua_toboolean(L, 19) != 0;
    auto penned = [&](int direction) {
        if (sides[direction] == 0)
            sides[direction] = roomy(x + legs::DX[direction - 1], y + legs::DY[direction - 1], x, y) ? 1 : 2;

        return sides[direction] == 2;
    };

    cost[origin] = 0;
    buckets[0].push_back(origin);
    for (auto blows = 0; blows <= most; blows++)
    {
        for (auto head = size_t{0}; head < buckets[blows].size(); head++)
        {
            auto cell  = buckets[blows][head];
            auto level = levels[cell];
            if (cost[cell] != blows || level >= limit)
                continue;

            auto cx     = x + cell % side - limit;
            auto cy     = y + cell / side - limit;
            auto key    = static_cast<size_t>(cy) * ground->width + cx;
            auto sealed = now + level * pace;
            for (auto direction = 0; direction < 4; direction++)
            {
                if ((ground->sides[key] & legs::SIDES[direction]) == 0)
                    continue;

                auto nx = cx + legs::DX[direction];
                auto ny = cy + legs::DY[direction];
                lua_rawgeti(L, 3, ny * ground->width + nx);
                auto vacant = lua_isnil(L, -1) || (nx == x && ny == y);
                lua_pop(L, 1);
                if (vacant)
                    sealed = std::max(sealed, view->at(nx, ny));
            }

            auto spare = std::min(view->at(cx, cy), sealed) - (now + level * pace);
            auto faces = std::min(static_cast<int>(ground->faces[key]), view->count);
            auto rest  = view->rest(cx, cy, spare, now + level * pace, cap, faces);

            lua_pushvalue(L, 12);
            lua_pushinteger(L, cx);
            lua_pushinteger(L, cy);
            if (whole)
                lua_pushinteger(L, static_cast<lua_Integer>(fine));
            else
                lua_pushnumber(L, fine);

            lua_pushboolean(L, vaulted[cell]);
            lua_pushnumber(L, spare);
            lua_pushnumber(L, blows + rest);
            lua_pushinteger(L, blows);
            lua_pushinteger(L, level);
            auto count = fight ? 1 + legs::KINDS : 1;
            lua_call(L, 8, count);
            auto worth = lua_tonumber(L, -count);
            auto gains = std::array<double, legs::KINDS>{};
            for (auto kind = 0; fight && kind < legs::KINDS; kind++)
            {
                gains[kind] = lua_tonumber(L, kind - legs::KINDS);
            }

            lua_pop(L, count);
            auto armed = std::any_of(strokes.begin(), strokes.end(), [&](const stroke& one) {
                return gains[one.kind] > 0;
            });

            auto room  = (spare > cap ? cap : spare) * ground->space(key);
            auto score = (fight ? 0.0 : room) - (blows + rest) * fine * exposed - level + worth;
            if (cell == origin)
                facing = blows + rest;
            else if (shut && blows + rest < facing && leaped[cell] == 0 && penned(first[cell]))
                score -= (facing - blows - rest) * fine * exposed;

            if (fight)
            {
                scores[cell] = score;
                ties[cell]   = room;
                if (best < 0 || score > top || (score == top && room > edge))
                {
                    best = cell;
                    top  = score;
                    edge = room;
                }

                for (auto pass = 0; pass < 2 && armed; pass++)
                {
                    auto steps = pass == 0 ? level : near[cell];
                    auto owed  = pass == 0 ? blows : dues[cell];
                    auto slots = limit - steps;
                    if (slots <= 0 || (pass == 1 && (steps < 0 || steps >= level || owed > most)))
                        continue;

                    auto turns = std::vector<std::pair<double, int>>{
                        {0.0, owed}
                    };
                    auto last = pass == 0 ? behind[cell] : prior[cell];
                    if (owed > 0 && last >= 0)
                    {
                        auto px     = x + last % side - limit;
                        auto py     = y + last / side - limit;
                        auto arrive = now + (steps - 1) * pace;
                        auto leave  = arrive;
                        auto due    = view->due(cx, cy, leave);
                        while (leave < now + cap && due < leave + pace + slack)
                        {
                            leave = due + slack + 1;
                            due   = view->due(cx, cy, leave);
                        }

                        auto from = arrive + (last == origin ? 0 : slack);
                        auto hits = (pass == 0 ? cost[last] : dues[last]) + (leave > from ? view->blows(px, py, from, leave) : 0);
                        if (hits < owed)
                            turns.emplace_back(leave - arrive, hits);
                    }

                    for (const auto& [wait, owed] : turns)
                    {
                        auto start = now + steps * pace;
                        auto ready = start + wait;
                        auto close = start + slots * pace;
                        auto away  = std::vector<uint8_t>(static_cast<size_t>(slots), 0);
                        auto earn  = [&]() {
                            auto sum = 0.0;
                            for (const auto& one : strokes)
                            {
                                auto gain = one.worth * gains[one.kind];
                                auto due  = std::max(start, now + one.at);
                                auto at   = std::max(ready, due);
                                while (gain > 0 && at < close)
                                {
                                    auto slot = static_cast<int>((at - start) / pace);
                                    if (slot >= slots)
                                        break;

                                    if (away[slot] != 0)
                                    {
                                        at = start + (slot + 1) * pace;
                                    }
                                    else
                                    {
                                        sum += gain * (std::min(one.every, close - at) + std::min(one.spare, at - due)) / one.every;
                                        at  += one.every;
                                        due  = at;
                                    }
                                }

                                if (due < close)
                                    sum += gain * std::min(one.spare, close - due) / one.every;
                            }

                            return sum;
                        };

                        auto stays = earn();
                        if (aim >= 0 && stays - owed * fine * exposed - steps - wait / pace + worth < peak)
                            continue;

                        auto taken = 0;
                        auto kept  = 0;
                        auto clear = false;
                        auto first = view->at(cx, cy);
                        auto quiet = first >= close;
                        for (auto direction = 0; direction < 4 && quiet == false && clear == false; direction++)
                        {
                            if ((ground->sides[key] & legs::SIDES[direction]) == 0)
                                continue;

                            auto nx = cx + legs::DX[direction];
                            auto ny = cy + legs::DY[direction];
                            lua_rawgeti(L, 3, ny * ground->width + nx);
                            auto vacant = lua_isnil(L, -1) || (nx == x && ny == y);
                            lua_pop(L, 1);
                            if (vacant && view->blows(nx, ny, now, first + pace) == 0 && roomy(nx, ny, cx, cy))
                                clear = true;
                        }

                        for (auto slot = 0; slot < slots && quiet == false; slot++)
                        {
                            auto from = start + slot * pace + (slot == 0 && steps > 0 ? slack : 0);
                            if (wait > 0)
                                from = std::max(from, ready);

                            auto hits = view->blows(cx, cy, from, start + (slot + 1) * pace);
                            if (hits == 0)
                                continue;

                            taken      += hits;
                            auto early  = slack > 0 && view->blows(cx, cy, from, from + slack) > 0;
                            auto free   = clear || (slot == 0 && cell != origin);
                            if (free == false)
                            {
                                kept += hits;
                            }
                            else
                            {
                                away[slot] = 1;
                                if (early && slot > 0)
                                    away[slot - 1] = 1;
                            }
                        }

                        auto stood = stays - taken * fine * toll;
                        auto fled  = earn() - kept * fine * toll;
                        auto value = (fled >= stood ? fled : stood) - owed * fine * exposed;
                        auto total = value - steps - wait / pace + worth;
                        auto hurt  = fled >= stood ? kept : taken;
                        if (aim < 0 || total > peak || (total == peak && hurt < paid))
                        {
                            aim    = cell;
                            peak   = total;
                            bond   = value;
                            yields = gains;
                            paid   = hurt;
                            flow   = fled >= stood ? 2 : 1;
                            dodge  = fled >= stood && away[0] != 0;
                            direct = pass == 1;
                            pause  = wait;
                        }
                    }
                }
            }
            else if (best < 0 || score > top)
            {
                best = cell;
                top  = score;
            }

            auto arrive = now + level * pace;
            auto leave  = arrive + pace + slack;
            auto open   = ground->sides[key];
            for (auto direction = 0; direction < 4; direction++)
            {
                if ((open & legs::SIDES[direction]) == 0)
                    continue;

                auto tx = cx + legs::DX[direction];
                auto ty = cy + legs::DY[direction];
                lua_rawgeti(L, 3, ty * ground->width + tx);
                auto taken = lua_isnil(L, -1) == false;
                lua_pop(L, 1);
                auto leap = false;
                if (taken)
                {
                    if (land == false)
                        continue;

                    lua_pushvalue(L, 13);
                    lua_pushinteger(L, cx);
                    lua_pushinteger(L, cy);
                    lua_pushinteger(L, direction + 1);
                    lua_call(L, 3, 2);
                    auto found = lua_isnil(L, -2) == false;
                    tx         = static_cast<int>(lua_tointeger(L, -2));
                    ty         = static_cast<int>(lua_tointeger(L, -1));
                    lua_pop(L, 2);
                    if (found == false)
                        continue;

                    leap = true;
                }

                if (std::abs(tx - x) > limit || std::abs(ty - y) > limit)
                    continue;

                auto to    = (ty - y + limit) * side + (tx - x + limit);
                auto total = blows + (view->at(tx, ty) < leave ? view->blows(tx, ty, arrive, leave) : 0);
                auto piles = laden[cell];
                if (lying)
                {
                    lua_rawgeti(L, 15, ty * ground->width + tx);
                    piles += lua_isnil(L, -1) ? 0 : 1;
                    lua_pop(L, 1);
                }

                auto known = cost[to] >= 0;
                auto equal = known && total == cost[to] && levels[to] == level + 1 && leap == false && vaulted[cell] == 0 && vaulted[to] == 0 && piles > laden[to];
                if (total > most || (known && total >= cost[to] && equal == false))
                    continue;

                cost[to]    = total;
                levels[to]  = level + 1;
                behind[to]  = cell;
                first[to]   = cell == origin ? direction + 1 : first[cell];
                leaped[to]  = cell == origin ? static_cast<uint8_t>(leap) : leaped[cell];
                vaulted[to] = static_cast<uint8_t>(leap || vaulted[cell] != 0);
                laden[to]   = piles;
                if (equal == false)
                    buckets[total].push_back(to);
            }
        }
    }

    auto hold = false;
    if (fight && aim >= 0 && bond > 0)
    {
        auto apart = std::vector<int>(static_cast<size_t>(side * side), -1);
        auto queue = std::vector<int>{aim};
        apart[aim] = 0;
        for (auto index = size_t(0); index < queue.size(); index++)
        {
            auto cell = queue[index];
            for (auto direction = 0; direction < 4; direction++)
            {
                auto tx = cell % side + legs::DX[direction];
                auto ty = cell / side + legs::DY[direction];
                if (tx < 0 || ty < 0 || tx >= side || ty >= side)
                    continue;

                auto to = ty * side + tx;
                if (cost[to] < 0 || apart[to] >= 0)
                    continue;

                apart[to] = apart[cell] + 1;
                queue.push_back(to);
            }
        }

        auto reach = now + levels[aim] * pace + pause;
        auto close = now + cap;
        best       = -1;
        for (auto cell = 0; cell < side * side; cell++)
        {
            if (cost[cell] < 0 || apart[cell] < 0 || levels[cell] >= limit)
                continue;

            auto late  = levels[cell] + apart[cell] + (cell == origin ? 1 : 0) - levels[aim] - pause / pace;
            auto after = bond;
            for (const auto& one : strokes)
            {
                auto at = std::max(reach, now + one.at);
                if (at < close)
                    after -= std::max(0.0, reach + late * pace - at - one.spare) / one.every * one.worth * yields[one.kind];
            }

            auto score = scores[cell] + (after > 0 ? after : 0);
            if (best < 0 || score > top || (score == top && ties[cell] > edge))
            {
                best = cell;
                top  = score;
                edge = ties[cell];
            }
        }
    }

    if (fight && aim >= 0 && peak >= top)
    {
        best = aim;
        top  = peak;
        if (direct)
        {
            first[aim]  = heads[aim];
            cost[aim]   = dues[aim];
            levels[aim] = near[aim];
            leaped[aim] = 0;
        }

        if (dodge && aim == origin && lua_toboolean(L, 18) != 0)
        {
            auto side_best = -1;
            for (auto direction = 0; direction < 4; direction++)
            {
                auto nx = legs::DX[direction];
                auto ny = legs::DY[direction];
                auto to = (ny + limit) * side + (nx + limit);
                if (cost[to] < 0 || levels[to] != 1 || first[to] != direction + 1 || leaped[to] != 0)
                    continue;

                if (view->blows(x + nx, y + ny, now, now + pace + slack) > 0)
                    continue;

                if (side_best < 0 || scores[to] > scores[side_best] || (scores[to] == scores[side_best] && ties[to] > ties[side_best]))
                    side_best = to;
            }

            if (side_best >= 0)
                best = side_best;
        }
        else if (levels[aim] == 1 && (dodge || pause > 0))
        {
            hold = true;
        }
    }
    else
    {
        flow = 0;
    }

    if (best < 0 || first[best] == 0 || hold)
        lua_pushnil(L);
    else
        lua_pushinteger(L, first[best]);

    if (best < 0)
        lua_pushnil(L);
    else
        lua_pushinteger(L, cost[best]);

    if (best < 0)
        return 2;

    lua_pushinteger(L, x + best % side - limit);
    lua_pushinteger(L, y + best / side - limit);
    lua_pushnumber(L, top);
    lua_pushboolean(L, leaped[best] != 0);
    lua_pushinteger(L, levels[best]);
    lua_pushinteger(L, flow);
    lua_pushboolean(L, hold);
    lua_pushnumber(L, now + (pause > 0 ? std::min(pause, pace) : pace));
    return 10;
}

pack::pack(const terrain& ground, const offset& reach, int here, double cost, double ahead) :
    _width(ground.width),
    _height(ground.height),
    _here(here),
    _reach(reach),
    _cost(cost),
    _ahead(ahead),
    _shut(ground.open.size()),
    _taken(ground.open.size()),
    _held(ground.open.size()),
    _left(ground.open.size()),
    _amounts(static_cast<size_t>(2 * reach.dx + 1) * (2 * reach.dy + 1), std::numeric_limits<double>::quiet_NaN())
{
    for (auto key = size_t{0}; key < ground.open.size(); key++)
    {
        this->_shut[key] = ground.open[key] == 0 ? 1 : 0;
    }

    for (auto dy = -reach.dy; dy <= reach.dy; dy++)
    {
        for (auto dx = -reach.dx; dx <= reach.dx; dx++)
        {
            if (dx != 0 || dy != 0)
                this->_rings.push_back({dx, dy});
        }
    }

    std::stable_sort(this->_rings.begin(), this->_rings.end(), [](const offset& left, const offset& right) {
        return std::abs(left.dx) + std::abs(left.dy) < std::abs(right.dx) + std::abs(right.dy);
    });
}

const std::vector<pack::offset>& pack::slots(int dx, int dy, int steps)
{
    auto& spans = this->_slots[steps];
    if (spans.empty())
        spans.resize(this->_amounts.size());

    auto& found = spans[static_cast<size_t>(dy + this->_reach.dy) * (2 * this->_reach.dx + 1) + dx + this->_reach.dx];
    if (found.empty())
    {
        for (auto& ring : this->_rings)
        {
            if (std::abs(ring.dx - dx) + std::abs(ring.dy - dy) <= steps)
                found.push_back(ring);
        }
        found.push_back({dx, dy});
    }

    return found;
}

pack::offset pack::settle(const mob& mob, int x, int y)
{
    auto& slots                                                    = this->slots(mob.x - x, mob.y - y, mob.steps);
    auto  own                                                      = slots.back();
    this->_left[static_cast<size_t>(mob.y) * this->_width + mob.x] = this->_turn;
    for (auto index = size_t{0}; index + 1 < slots.size(); index++)
    {
        auto tx = x + slots[index].dx;
        auto ty = y + slots[index].dy;
        if (tx < 0 || ty < 0 || tx >= this->_width || ty >= this->_height)
            continue;

        auto key = static_cast<size_t>(ty) * this->_width + tx;
        if (this->_shut[key] != 0 || this->_held[key] == this->_turn || (this->_taken[key] != 0 && this->_left[key] != this->_turn))
            continue;

        this->_held[key] = this->_turn;
        return slots[index];
    }

    this->_held[static_cast<size_t>(mob.y) * this->_width + mob.x] = this->_turn;
    return own;
}

double pack::amount(lua_State* L, int dx, int dy)
{
    auto& found = this->_amounts[static_cast<size_t>(dy + this->_reach.dy) * (2 * this->_reach.dx + 1) + dx + this->_reach.dx];
    if (std::isnan(found))
    {
        lua_pushvalue(L, 4);
        lua_pushinteger(L, dx);
        lua_pushinteger(L, dy);
        lua_call(L, 2, 1);
        found = lua_tonumber(L, -1);
        lua_pop(L, 1);
    }

    return found;
}

int pack::builtin_pack(lua_State* L)
{
    auto ground  = static_cast<terrain*>(luaL_checkudata(L, 1, terrain::METATABLE));
    auto reach   = offset{static_cast<int>(lua_tointeger(L, 4)), static_cast<int>(lua_tointeger(L, 5))};
    auto created = new (lua_newuserdata(L, sizeof(pack))) pack(*ground, reach, static_cast<int>(lua_tointeger(L, 6)), lua_tonumber(L, 7), lua_tonumber(L, 8));
    auto view    = lua_gettop(L);
    luaL_setmetatable(L, pack::METATABLE);

    lua_pushnil(L);
    while (lua_next(L, 2) != 0)
    {
        created->_taken[static_cast<size_t>(lua_tointeger(L, -2))] = 1;
        lua_pop(L, 1);
    }

    auto number = [L](const char* name) {
        lua_getfield(L, -1, name);
        auto found = lua_tonumber(L, -1);
        lua_pop(L, 1);
        return found;
    };
    auto count = static_cast<int>(lua_rawlen(L, 3));
    for (auto index = 1; index <= count; index++)
    {
        lua_rawgeti(L, 3, index);
        auto found   = mob{};
        found.x      = static_cast<int>(number("x"));
        found.y      = static_cast<int>(number("y"));
        found.steps  = static_cast<int>(number("steps"));
        found.hp     = number("hp");
        found.period = number("period");
        found.left   = static_cast<int>(number("x0"));
        found.right  = static_cast<int>(number("x1"));
        found.top    = static_cast<int>(number("y0"));
        found.bottom = static_cast<int>(number("y1"));
        lua_getfield(L, -1, "wakes");
        found.comes = lua_isnil(L, -1) == false;
        found.wakes = lua_tonumber(L, -1);
        lua_getfield(L, -2, "bound");
        found.bound = lua_toboolean(L, -1) != 0;
        lua_getfield(L, -3, "still");
        found.still = lua_toboolean(L, -1) != 0;
        lua_pop(L, 4);
        created->_mobs.push_back(found);
    }

    lua_settop(L, view);
    return 1;
}

int pack::builtin_pack_gc(lua_State* L)
{
    static_cast<pack*>(luaL_checkudata(L, 1, pack::METATABLE))->~pack();
    return 0;
}

int pack::builtin_weigh(lua_State* L)
{
    auto self  = static_cast<pack*>(lua_touserdata(L, 1));
    auto x     = static_cast<int>(lua_tointeger(L, 2));
    auto y     = static_cast<int>(lua_tointeger(L, 3));
    auto reach = self->_reach;
    auto total = 0.0;
    auto count = 0;
    self->_turn++;
    self->_dues.clear();
    self->_held[static_cast<size_t>(y) * self->_width + x] = self->_turn;
    self->_left[self->_here]                               = self->_turn;
    for (auto& mob : self->_mobs)
    {
        auto dx   = mob.x - x;
        auto dy   = mob.y - y;
        auto over = offset{std::max(0, std::abs(dx) - reach.dx), std::max(0, std::abs(dy) - reach.dy)};
        if (over.dx == 0 && over.dy == 0)
        {
            auto at = offset{dx, dy};
            if (mob.bound)
            {
                count++;
                at = self->settle(mob, x, y);
            }
            total += std::min(self->amount(L, at.dx, at.dy), mob.hp);
        }
        else if (mob.comes && (mob.still || (x >= mob.left && x <= mob.right && y >= mob.top && y <= mob.bottom)))
        {
            auto at   = std::max(0.0, mob.wakes + (over.dx + over.dy) * mob.period - self->_ahead);
            auto gain = std::min(self->amount(L, std::clamp(dx, -reach.dx, reach.dx), std::clamp(dy, -reach.dy, reach.dy)), mob.hp);
            self->_dues.push_back({at, gain});
        }
    }

    std::stable_sort(self->_dues.begin(), self->_dues.end(), [](const due& left, const due& right) {
        return left.at < right.at;
    });

    auto held = total;
    for (auto& due : self->_dues)
    {
        held  += due.gain;
        total  = std::max(total, held - self->_cost * due.at);
    }

    lua_pushnumber(L, total);
    lua_pushinteger(L, count);
    return 2;
}

int engine::builtin_open(lua_State* L)
{
    luaL_newmetatable(L, terrain::METATABLE);
    lua_pushcfunction(L, danger::builtin_terrain_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);

    luaL_newmetatable(L, danger::METATABLE);
    lua_pushcfunction(L, danger::builtin_view_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);

    luaL_newmetatable(L, press::METATABLE);
    lua_pushcfunction(L, press::builtin_press_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);

    luaL_newmetatable(L, pack::METATABLE);
    lua_pushcfunction(L, pack::builtin_pack_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);

    luaL_newmetatable(L, activity::METATABLE);
    lua_pushcfunction(L, activity::builtin_activity_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);

    lua_newtable(L);
    lua_pushcfunction(L, danger::builtin_terrain);
    lua_setfield(L, -2, "terrain");
    lua_pushcfunction(L, danger::builtin_space);
    lua_setfield(L, -2, "space");
    lua_pushcfunction(L, danger::builtin_paths);
    lua_setfield(L, -2, "paths");
    lua_pushcfunction(L, danger::builtin_roomy);
    lua_setfield(L, -2, "roomy");
    lua_pushcfunction(L, danger::builtin_flow);
    lua_setfield(L, -2, "flow");
    lua_pushcfunction(L, danger::builtin_pocket);
    lua_setfield(L, -2, "pocket");
    lua_pushcfunction(L, danger::builtin_airy);
    lua_setfield(L, -2, "airy");
    lua_pushcfunction(L, danger::builtin_sealing);
    lua_setfield(L, -2, "sealing");
    lua_pushcfunction(L, danger::builtin_angles);
    lua_setfield(L, -2, "angles");
    lua_pushcfunction(L, danger::builtin_view);
    lua_setfield(L, -2, "view");
    lua_pushcfunction(L, danger::builtin_at);
    lua_setfield(L, -2, "at");
    lua_pushcfunction(L, danger::builtin_blows);
    lua_setfield(L, -2, "blows");
    lua_pushcfunction(L, danger::builtin_threat);
    lua_setfield(L, -2, "threat");
    lua_pushcfunction(L, danger::builtin_steps);
    lua_setfield(L, -2, "steps");
    lua_pushcfunction(L, legs::builtin_holds);
    lua_setfield(L, -2, "holds");
    lua_pushcfunction(L, legs::builtin_plan);
    lua_setfield(L, -2, "plan");
    lua_pushcfunction(L, pack::builtin_pack);
    lua_setfield(L, -2, "pack");
    lua_pushcfunction(L, pack::builtin_weigh);
    lua_setfield(L, -2, "weigh");
    lua_pushcfunction(L, press::builtin_press);
    lua_setfield(L, -2, "press");
    lua_pushcfunction(L, press::builtin_lasts);
    lua_setfield(L, -2, "lasts");
    lua_pushcfunction(L, press::builtin_beside);
    lua_setfield(L, -2, "beside");
    lua_pushcfunction(L, press::builtin_nearing);
    lua_setfield(L, -2, "nearing");
    lua_pushcfunction(L, activity::builtin_activity);
    lua_setfield(L, -2, "activity");
    lua_pushcfunction(L, activity::builtin_fact);
    lua_setfield(L, -2, "fact");
    lua_pushcfunction(L, activity::builtin_read);
    lua_setfield(L, -2, "read");
    lua_pushcfunction(L, activity::builtin_node);
    lua_setfield(L, -2, "node");
    lua_pushcfunction(L, activity::builtin_settle);
    lua_setfield(L, -2, "settle");
    return 1;
}
