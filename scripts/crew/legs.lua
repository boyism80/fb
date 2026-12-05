local combat  = require("crew.data.combat")
local danger  = require("crew.danger")
local engine  = require("crew.engine")
local field   = require("crew.field")
local tactics = require("crew.tactics")

local M = {}

local abs  = math.abs
local huge = math.huge
local walk = field.walk

local function beside(crew, x, y)
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - x) + abs(mob.y - y) == 1 then
            return mob
        end
    end
    return nil
end

local function nearest(crew, me)
    local best, gap = nil, huge
    for _, mob in pairs(crew.mobs) do
        local d = abs(mob.x - me.x) + abs(mob.y - me.y)
        if d < gap or (d == gap and mob.oid < best.oid) then
            best, gap = mob, d
        end
    end
    return best, gap
end

function M.quarry(crew, me)
    local kept = me.chase ~= nil and crew.mobs[me.chase.oid] or nil
    if kept ~= nil then
        return kept, abs(kept.x - me.x) + abs(kept.y - me.y)
    end
    return nearest(crew, me)
end

function M.holds(crew, view, me, x, y, from)
    return engine.holds(view.native, crew.field.terrain, crew.taken, me, x, y, from, crew.pace, crew.margin, math.min(crew.horizon, 2 * math.ceil(view.period / crew.pace)))
end

function M.plan(crew, view, me, worth, exposed)
    return engine.plan(view.native, crew.field.terrain, crew.taken, me.x, me.y, crew.now, crew.pace, crew.margin, crew.horizon, crew.brave, exposed, worth)
end

local function nearer(crew, view, me, gap)
    local map         = crew.field
    local best, least = nil, gap(me.x, me.y)
    local open        = false
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and gap(tx, ty) < least then
            open = true
            if crew.taken[key] == nil and M.holds(crew, view, me, tx, ty, crew.now + crew.pace) then
                best, least = direction, gap(tx, ty)
            end
        end
    end
    return best, open
end

function M.seek(crew, view, me, prey)
    local width = crew.field.width
    local chase = me.chase
    local here  = me.y * width + me.x
    if chase == nil or chase.oid ~= prey.oid or chase.x ~= prey.x or chase.y ~= prey.y or (chase.steps[here] == nil and chase.whole ~= true) then
        local steps = field.flow(crew.field, prey.x, prey.y, nil, here)
        chase       = { oid = prey.oid, x = prey.x, y = prey.y, steps = steps, whole = steps[here] == nil }
        me.chase    = chase
    end
    return (nearer(crew, view, me, function(x, y)
        return chase.steps[y * width + x] or huge
    end))
end

function M.pinned(crew, member)
    if (member.held or 0) > crew.now then
        return true
    end
    if beside(crew, member.x, member.y) ~= nil then
        return true
    end
    local map = crew.field
    for direction = 1, 4 do
        local tx, _, key = walk(map, member.x, member.y, direction)
        if tx ~= nil and crew.taken[key] == nil then
            return false
        end
    end
    return true
end

local function tended(crew, me, bound)
    local map, healers = crew.field, {}
    for _, name in ipairs(crew.healers or {}) do
        local healer = crew.members[name]
        if healer ~= me and healer.dead ~= true and (bound ~= true or M.pinned(crew, healer)) then
            healers[#healers + 1] = healer
        end
    end
    if #healers == 0 then
        return function()
            return 0
        end
    end
    return function(x, y, fine)
        local lost = 0
        for index = 1, #healers do
            local healer = healers[index]
            if field.sees(map, healer.x, healer.y, x, y) == false then
                lost = lost + 1
            end
        end
        return -fine * crew.brave * lost
    end
end

function M.approach(crew, me, order)
    if crew.now - (me.engaged or 0) < crew.pace * crew.horizon then
        return nil
    end
    local map, taken = crew.field, crew.taken
    local near       = {}
    local period     = math.huge
    for _, mob in pairs(crew.mobs) do
        for direction = 1, 4 do
            local x, y = mob.x + field.DX[direction], mob.y + field.DY[direction]
            if x >= 0 and y >= 0 and x < map.width and y < map.height then
                near[y * map.width + x] = true
            end
        end
        period = mob.period < period and mob.period or period
    end
    local spare        = me.hp - me.hp // 2
    local lost         = tended(crew, me)
    local volleys      = crew.pace * crew.horizon // period
    local start        = me.y * map.width + me.x
    local first        = { [start] = 0 }
    local queue, depth = { start }, { 0 }
    local head         = 1
    while head <= #queue do
        local key, level = queue[head], depth[head]
        head             = head + 1
        local faces      = map.faces[key]
        local harm       = faces * volleys * order.blow - order.mend * crew.pace * crew.horizon
        if key ~= start and near[key] and faces <= order.sustain and spare >= (harm > 0 and harm or 0) + (faces + 2) * order.blow and
            lost(key % map.width, key // map.width, 1) == 0 then
            return first[key]
        end
        if level < crew.horizon then
            for direction = 1, 4 do
                local _, _, to = walk(map, key % map.width, key // map.width, direction)
                if to ~= nil and first[to] == nil and taken[to] == nil then
                    first[to]                            = key == start and direction or first[key]
                    queue[#queue + 1], depth[#depth + 1] = to, level + 1
                end
            end
        end
    end
    return nil
end

function M.roam(crew, me)
    local goal = crew.goal
    if goal == nil then
        return nil, huge
    end
    local map = crew.field
    for _, name in ipairs(crew.healers or {}) do
        local healer = crew.members[name]
        if healer.dead ~= true and M.pinned(crew, healer) and field.sees(map, healer.x, healer.y, me.x, me.y) == false then
            return nil, crew.now + crew.pace
        end
    end
    local flow = crew.flow
    if flow == nil or flow.index ~= goal.index then
        flow      = { index = goal.index, steps = field.flow(map, goal.x, goal.y) }
        crew.flow = flow
    end
    local best, least = nil, flow.steps[me.y * map.width + me.x]
    if least == nil then
        crew.scouted[goal.index] = crew.now
        return nil, crew.now + crew.pace
    end
    local waiting = false
    for direction = 1, 4 do
        local tx, _, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and (flow.steps[key] or huge) < least then
            local holder = crew.taken[key]
            if holder == nil then
                best, least = direction, flow.steps[key]
            elseif crew.members[holder.name] == holder then
                waiting = true
            end
        end
    end
    if best == nil and waiting == false then
        crew.scouted[goal.index] = crew.now
    end
    return best, crew.now + crew.pace
end

local function skirt(crew, me, goal)
    local map         = crew.field
    local here        = me.y * map.width + me.x
    local first       = { [here] = 0 }
    local queue, head = { here }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        if at == goal then
            return first[at] ~= 0 and first[at] or nil
        end
        for direction = 1, 4 do
            local tx, _, key = walk(map, at % map.width, at // map.width, direction)
            if tx ~= nil and first[key] == nil and crew.taken[key] == nil then
                first[key]        = at == here and direction or first[at]
                queue[#queue + 1] = key
            end
        end
    end
    return nil
end

function M.gather(crew, me, order)
    local pile = order.pile
    local map  = crew.field
    if pile == nil then
        return nil, order.piled
    end
    if pile.x == me.x and pile.y == me.y then
        return nil, crew.now + crew.pace
    end
    local trail = me.trail
    if trail == nil or trail.oid ~= pile.oid then
        trail    = { oid = pile.oid, steps = field.flow(map, pile.x, pile.y) }
        me.trail = trail
    end
    local best, least = nil, trail.steps[me.y * map.width + me.x]
    if least == nil or map.open[pile.y * map.width + pile.x] ~= true then
        me.barred           = me.barred or {}
        me.barred[pile.oid] = true
        return nil, crew.now + crew.pace
    end
    for direction = 1, 4 do
        local tx, _, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (trail.steps[key] or huge) < least then
            best, least = direction, trail.steps[key]
        end
    end
    return best or skirt(crew, me, pile.y * map.width + pile.x), crew.now + crew.pace
end

function M.retreat(crew, me, order)
    local way = field.leave(crew.field)
    if way == nil then
        return nil, nil
    end
    return M.depart(crew, me, way, order.exposed or 1)
end

function M.advance(crew, me, order)
    local map   = crew.field
    local way   = field.onto(map, crew.bound.map)
    local lead  = crew.members[crew.lead]
    local ahead = way.steps[lead.y * map.width + lead.x] or 0
    if lead.elsewhere ~= nil or (crew.settled ~= nil and (me == lead or (way.steps[me.y * map.width + me.x] or 0) > ahead)) then
        return M.depart(crew, me, way, order.exposed or 1)
    end
    local count = 0
    for _, member in pairs(crew.members) do
        count = member.elsewhere == nil and count + 1 or count
    end
    local steps       = way.steps
    local here        = me.y * map.width + me.x
    local best, least = nil, steps[here]
    if least == nil or least <= count then
        return nil, crew.now + crew.pace
    end
    local bar = me.bar
    if bar ~= nil and (bar.way ~= way or least < bar.steps) then
        bar, me.bar = nil, nil
    end
    for direction = 1, 4 do
        local tx, _, key = walk(map, me.x, me.y, direction)
        if bar == nil and tx ~= nil and crew.taken[key] == nil and (steps[key] or huge) < least then
            best, least = direction, steps[key]
        end
    end
    if best ~= nil then
        return best, crew.now + crew.pace
    end
    if least <= 2 * count then
        me.bar = nil
        return nil, crew.now + crew.pace
    end
    bar                = bar or { way = way, steps = least }
    me.bar             = bar
    local first, depth = { [here] = 0 }, { [here] = 0 }
    local queue, head  = { here }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        if steps[at] < bar.steps then
            return first[at], crew.now + crew.pace
        end
        for direction = 1, 4 do
            local tx, _, key = walk(map, at % map.width, at // map.width, direction)
            if tx ~= nil and first[key] == nil and crew.taken[key] == nil and steps[key] ~= nil and depth[at] < field.RADIUS then
                first[key], depth[key] = at == here and direction or first[at], depth[at] + 1
                queue[#queue + 1]      = key
            end
        end
    end
    me.bar = nil
    return nil, crew.now + crew.pace
end

function M.around(crew, me, way)
    local map         = crew.field
    local here        = me.y * map.width + me.x
    local first       = { [here] = 0 }
    local queue, head = { here }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        if way.doors[at] ~= nil and at ~= here then
            return first[at]
        end
        for direction = 1, 4 do
            local tx, _, key = walk(map, at % map.width, at // map.width, direction)
            if tx ~= nil and first[key] == nil and crew.taken[key] == nil then
                first[key]        = at == here and direction or first[at]
                queue[#queue + 1] = key
            end
        end
    end
    return nil
end

function M.exits(crew, me, order, direction)
    local way = (order.retreat == true or crew.leaving ~= nil) and field.leave(crew.field) or nil
    if way == nil and crew.advance == true then
        way = field.onto(crew.field, crew.bound.map)
    end
    return way ~= nil and way.doors[me.y * crew.field.width + me.x] == direction
end

function M.depart(crew, me, way, exposed)
    local map    = crew.field
    local now    = crew.now
    local here   = me.y * map.width + me.x
    local barred = me.barred or {}
    me.barred    = barred
    if map.open[here] ~= true then
        if me.stalled == nil then
            me.stalled = now
            return nil, now + 2 * crew.pace
        end
        if now - me.stalled < 2 * crew.pace then
            return nil, me.stalled + 2 * crew.pace
        end
        local back = nil
        for direction = 1, 4 do
            local tx, ty = me.x + field.DX[direction], me.y + field.DY[direction]
            local key    = ty * map.width + tx
            if way.doors[key] == field.BACK[direction] then
                barred[key] = true
                back        = (crew.taken[key] == nil and walk(map, me.x, me.y, direction) ~= nil) and direction or back
            end
        end
        return back, now + crew.pace
    end
    me.stalled  = nil
    local door  = way.doors[here]
    local tried = me.tried
    if door ~= nil and tried ~= nil and tried.key == here and now - tried.at >= 2 * crew.pace then
        barred[here] = true
    end
    if door ~= nil and barred[here] ~= true and crew.taken[(me.y + field.DY[door]) * map.width + me.x + field.DX[door]] == nil then
        me.tried = (tried ~= nil and tried.key == here) and tried or { key = here, at = now }
        return door, now + crew.pace
    end
    if door ~= nil then
        for direction = 1, 4 do
            local tx, _, key = walk(map, me.x, me.y, direction)
            if tx ~= nil and crew.taken[key] == nil and way.doors[key] ~= nil and barred[key] ~= true then
                return direction, now + crew.pace
            end
        end
    end
    local steps = way.steps
    if steps[here] == nil then
        return nil, nil
    end
    if next(crew.mobs) == nil then
        local detour = me.detour
        if detour ~= nil and steps[here] < detour.steps then
            detour, me.detour = nil, nil
        end
        local best, least = nil, steps[here]
        for direction = 1, 4 do
            local tx, _, key = walk(map, me.x, me.y, direction)
            if tx ~= nil and crew.taken[key] == nil and (steps[key] or huge) < least and (detour == nil or detour.left[key] == nil) then
                best, least = direction, steps[key]
            end
        end
        if best == nil then
            best   = M.around(crew, me, way)
            detour = best ~= nil and (detour or { steps = steps[here], left = {} }) or detour
        end
        if detour ~= nil and best ~= nil then
            detour.left[here] = true
        end
        me.detour = detour
        return best, now + crew.pace
    end
    local view      = danger.view(crew, me.name)
    local direction = M.plan(crew, view, me, function(x, y, worth)
        return -(steps[y * map.width + x] or map.most) * worth
    end, exposed)
    return direction, now + crew.pace
end

function M.behind(crew, me)
    local now               = crew.now
    local last, far, period = nil, -1, 0
    local late              = {}
    for oid, mob in pairs(crew.mobs) do
        local over = math.max(abs(mob.x - me.x) - combat.sight.x, abs(mob.y - me.y) - combat.sight.y)
        if tactics.aggro(crew, oid) == me.name and (mob.aims == nil or mob.aims == me.name) and over >= 0 then
            late[#late + 1] = oid
            period          = math.max(period, mob.period)
            if over > far or (over == far and oid < last.oid) then
                last, far = mob, over
            end
        end
    end
    local lagged = me.lagged
    if last == nil then
        me.lagged = nil
        return nil
    end
    if lagged == nil or far < lagged.far then
        lagged    = { at = now, far = far }
        me.lagged = lagged
    end
    if now - lagged.at >= 2 * period then
        for _, oid in ipairs(late) do
            crew.dealt[oid] = nil
        end
        me.lagged = nil
        return nil
    end
    return last
end

function M.engage(crew, me, order)
    if next(crew.mobs) == nil then
        me.cornered = nil
        for _, member in pairs(crew.members) do
            if member.elsewhere ~= nil then
                return nil, crew.now + crew.pace
            end
        end
        return M.roam(crew, me)
    end
    local now         = crew.now
    local view        = danger.view(crew, me.name)
    local fine, limit = M.holds(crew, view, me, me.x, me.y, now + crew.margin)
    if beside(crew, me.x, me.y) ~= nil then
        me.engaged = now
    end
    local blast   = crew.blast
    local herding = blast ~= nil and blast.fire ~= true and crew.lead == me.name
    local behind  = herding and M.behind(crew, me) or nil
    if blast ~= nil and blast.spot ~= nil and crew.lead == me.name then
        local spot = blast.spot
        return nearer(crew, view, me, function(x, y)
            return abs(x - spot.x) + abs(y - spot.y)
        end), now + crew.pace
    end
    if fine == false then
        local covered = tended(crew, me, true)
        local way     = crew.onward ~= nil and field.onto(crew.field, crew.onward.map) or nil
        local width   = crew.field.width
        local worth   = covered
        if behind ~= nil then
            worth = function(x, y, weight)
                return -(abs(x - behind.x) + abs(y - behind.y)) * weight
            end
        elseif herding and way ~= nil then
            worth = function(x, y, weight)
                return -(way.steps[y * width + x] or crew.field.most) * weight
            end
        elseif way ~= nil then
            worth = function(x, y, weight)
                return covered(x, y, weight) - weight * (way.steps[y * width + x] or 0) / (width * crew.field.height)
            end
        end
        local direction, blows = M.plan(crew, view, me, worth, 1)
        me.cornered            = (direction == nil or blows > 0) and danger.threat(view, me.x, me.y, 2) or nil
        if direction == nil and beside(crew, me.x, me.y) == nil and order.bereft ~= true then
            direction = M.approach(crew, me, order)
        end
        return direction, now + crew.pace
    end
    me.cornered = nil
    if blast ~= nil and crew.lead == me.name then
        local keeper = blast.fire == true and crew.members[crew.aura or crew.auror] or nil
        local aura   = keeper ~= nil and crew.orders[keeper.name].aura or nil
        if aura ~= nil and (abs(keeper.x - me.x) > aura.reach.x or abs(keeper.y - me.y) > aura.reach.y) then
            return nearer(crew, view, me, function(x, y)
                return abs(x - keeper.x) + abs(y - keeper.y)
            end), now + crew.pace
        elseif blast.fire ~= true and (blast.way ~= nil or crew.goal ~= nil) then
            if behind ~= nil then
                return nil, now + crew.pace
            end
            if blast.way == nil then
                return M.roam(crew, me)
            end
            local steps = blast.way.steps
            return nearer(crew, view, me, function(x, y)
                return steps[y * crew.field.width + x] or huge
            end), now + crew.pace
        end
        return nil, now + crew.pace
    end
    local pile = order.pile
    if pile ~= nil and pile.own == true and (pile.x ~= me.x or pile.y ~= me.y) then
        local trail = me.trail
        if trail == nil or trail.oid ~= pile.oid then
            trail    = { oid = pile.oid, steps = field.flow(crew.field, pile.x, pile.y) }
            me.trail = trail
        end
        local width  = crew.field.width
        local toward = nearer(crew, view, me, function(x, y)
            return trail.steps[y * width + x] or huge
        end)
        if toward ~= nil then
            return toward, now + crew.pace
        end
    end
    local hands = require("crew.hands")
    local here  = me.y * crew.field.width + me.x
    for _, sweep in ipairs(hands.sweeps(crew, me, order)) do
        local angles = tactics.angles(crew, sweep)
        if angles[here] ~= nil and angles[here].hits >= sweep.need then
            return nil, now + crew.pace
        end
        local width, covered = crew.field.width, tended(crew, me)
        local spot, far      = nil, nil
        for dy = -crew.brave, crew.brave do
            local span = crew.brave - abs(dy)
            for dx = -span, span do
                local x, y  = me.x + dx, me.y + dy
                local key   = y * width + x
                local angle = x >= 0 and x < width and angles[key] or nil
                local apart = abs(dx) + abs(dy)
                if angle ~= nil and angle.hits >= sweep.need and crew.taken[key] == nil and (far == nil or apart < far or (apart == far and key < spot)) and
                    covered(x, y, 1) == 0 then
                    spot, far = key, apart
                end
            end
        end
        if spot ~= nil then
            local sx, sy = spot % width, spot // width
            local toward = nearer(crew, view, me, function(x, y)
                return abs(x - sx) + abs(y - sy)
            end)
            if toward ~= nil then
                return toward, now + crew.pace
            end
        end
    end
    local leap = hands.leap(crew, me, order)
    local spot = nil
    for _, lane in ipairs(leap ~= nil and tactics.lanes(crew, me, leap) or {}) do
        lane.far = abs(lane.x - me.x) + abs(lane.y - me.y)
        if spot == nil or lane.far < spot.far then
            spot = lane
        end
    end
    if spot ~= nil and spot.far == 0 then
        return nil, now + crew.pace
    end
    if beside(crew, me.x, me.y) ~= nil then
        if spot ~= nil and spot.far == 1 and M.holds(crew, view, me, spot.x, spot.y, now + crew.pace) and tended(crew, me)(spot.x, spot.y, 1) == 0 then
            return field.toward(me.x, me.y, spot.x, spot.y), now + crew.pace
        end
        return nil, limit
    end
    local prey, gap = M.quarry(crew, me)
    if prey ~= nil and gap > 1 and order.bereft ~= true then
        if spot ~= nil and spot.far < gap then
            local aside = nearer(crew, view, me, function(x, y)
                return abs(spot.x - x) + abs(spot.y - y)
            end)
            if aside ~= nil then
                return aside, now + crew.pace
            end
        end
        local toward = M.seek(crew, view, me, prey) or M.approach(crew, me, order)
        if toward ~= nil then
            return toward, now + crew.pace
        end
    end
    return nil, limit
end

function M.trailed(crew, me, lead, reach)
    for _, other in pairs(crew.members) do
        if other ~= me and other ~= lead and other.dead ~= true and abs(other.x - me.x) + abs(other.y - me.y) == 1 and
            (abs(lead.x - other.x) > reach.x or abs(lead.y - other.y) > reach.y) then
            return true
        end
    end
    return false
end

local function plugs(crew, x, y)
    local pocket = crew.pocket
    if pocket == nil then
        return false
    end
    local map = crew.field
    if pocket[y * map.width + x] then
        return false
    end
    for direction = 1, 4 do
        local tx, _, key = walk(map, x, y, direction)
        if tx ~= nil and pocket[key] then
            return true
        end
    end
    return false
end

function M.follow(crew, me, order)
    local now   = crew.now
    local body  = crew.members[(crew.raises or {})[me.name]]
    local lead  = body or crew.members[order.lead]
    local map   = crew.field
    local reach = order.reach
    if order.aura ~= nil and ((me.buffs[order.aura.spell] or 0) > now or (crew.firing == true and crew.auror == me.name)) then
        reach = order.aura.reach
    end
    local alone = lead == nil or (lead.dead == true and body == nil)
    local near  = alone or (abs(lead.x - me.x) <= reach.x and abs(lead.y - me.y) <= reach.y and field.sees(map, me.x, me.y, lead.x, lead.y) and
        abs(lead.x - me.x) + abs(lead.y - me.y) > 1)
    if next(crew.mobs) == nil then
        if near and M.trailed(crew, me, lead, reach) == false then
            return nil, huge
        end
        local best, least = nil, abs(lead.x - me.x) + abs(lead.y - me.y)
        if least <= 1 then
            for direction = 1, 4 do
                local tx, ty, key = walk(map, me.x, me.y, direction)
                if tx ~= nil and crew.taken[key] == nil and abs(lead.x - tx) + abs(lead.y - ty) > least then
                    best, least = direction, abs(lead.x - tx) + abs(lead.y - ty)
                end
            end
            return best, now + crew.pace
        end
        local heel = me.heel
        if heel == nil or heel.map ~= map or heel.x ~= lead.x or heel.y ~= lead.y then
            heel    = { map = map, x = lead.x, y = lead.y, steps = field.flow(map, lead.x, lead.y) }
            me.heel = heel
        end
        least = heel.steps[me.y * map.width + me.x] or huge
        for direction = 1, 4 do
            local tx, ty, key = walk(map, me.x, me.y, direction)
            if tx ~= nil and crew.taken[key] == nil and (heel.steps[key] or huge) < least and abs(lead.x - tx) + abs(lead.y - ty) > 1 then
                best, least = direction, heel.steps[key]
            end
        end
        return best, now + crew.pace
    end
    local view        = danger.view(crew, me.name)
    local fine, limit = M.holds(crew, view, me, me.x, me.y, now + crew.margin)
    if fine and near and plugs(crew, me.x, me.y) == false then
        me.cornered = nil
        return nil, limit
    end
    local direction, blows = M.plan(crew, view, me, function(x, y, worth)
        if alone then
            return 0
        end
        if plugs(crew, x, y) then
            return -crew.brave * worth
        end
        local dx, dy = abs(lead.x - x), abs(lead.y - y)
        if dx + dy <= 1 then
            return -worth
        end
        if dx <= reach.x and dy <= reach.y and field.sees(map, x, y, lead.x, lead.y) then
            return 0
        end
        return -(crew.brave + dx + dy) * worth
    end, order.exposed)
    me.cornered = (blows or 0) > 0 and danger.threat(view, me.x, me.y, 2) or nil
    if direction == nil then
        return nil, fine and limit or now + crew.pace
    end
    return direction, now + crew.pace
end

function M.run(crew, me, order)
    if (me.held or 0) > crew.now then
        return nil, me.held
    end
    for _, mode in ipairs(order.modes) do
        if mode == "retreat" then
            local direction, wake = M.retreat(crew, me, order)
            if wake ~= nil then
                return direction, wake
            end
        else
            if mode == "advance" and order.role == "engage" then
                me.cornered = nil
            end
            return M[mode](crew, me, order)
        end
    end
    return nil, nil
end

return M
