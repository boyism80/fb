local combat  = require("crew.data.combat")
local danger  = require("crew.danger")
local engine  = require("crew.engine")
local field   = require("crew.field")
local tactics = require("crew.tactics")
local loot    = require("crew.loot")
local state   = require("crew.state")

local M = {}

local abs  = math.abs
local huge = math.huge
local walk = field.walk

local function raised(more, value, ...)
    return value + more, ...
end

local function beside(crew, x, y)
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - x) + abs(mob.y - y) == 1 then
            return mob
        end
    end
    return nil
end

local function nearest(crew, me, within)
    local best, gap = nil, huge
    for _, mob in pairs(crew.mobs) do
        local d = tactics.hunted(crew, mob) and (within == nil or within(mob)) and abs(mob.x - me.x) + abs(mob.y - me.y) or huge
        if d < gap or (d == gap and d < huge and mob.oid < best.oid) then
            best, gap = mob, d
        end
    end
    return best, gap
end

function M.quarry(crew, me, within)
    local kept      = me.chase ~= nil and crew.mobs[me.chase.oid] or nil
    local best, gap = nearest(crew, me, within)
    if kept ~= nil and tactics.hunted(crew, kept) and (within == nil or within(kept)) then
        local far = me.chase.steps[me.y * crew.field.width + me.x]
        if best == kept or far == nil or gap >= far then
            return kept, abs(kept.x - me.x) + abs(kept.y - me.y)
        end
        local step = gap == 1
        for direction = 1, #field.DX do
            local tx, ty, key = walk(crew.field, me.x, me.y, direction)
            step              = step or (tx ~= nil and crew.taken[key] == nil and abs(best.x - tx) + abs(best.y - ty) == 1)
        end
        if step == false then
            return kept, abs(kept.x - me.x) + abs(kept.y - me.y)
        end
    end
    return best, gap
end

function M.leash(crew, me, order)
    local head = me.name ~= order.lead and (crew.blast == nil or crew.blaster ~= me.name) and crew.members[order.lead] or nil
    if head == nil or state.present(head) == false then
        return nil
    end
    local map = crew.field
    return function(mob)
        return abs(mob.x - head.x) <= combat.sight.x and abs(mob.y - head.y) <= combat.sight.y and field.sees(map, head.x, head.y, mob.x, mob.y)
    end, head
end

M.holds = danger.holds

local function followed(crew, me)
    local map, blow = crew.field, (crew.orders[me.name] or {}).blow or 0
    local healers   = nil
    return function(x, y, fine)
        if blow <= 0 then
            return 0
        end
        if healers == nil then
            healers    = {}
            local shut = {}
            for _, mob in pairs(crew.mobs) do
                shut[mob.y * map.width + mob.x] = true
            end
            for _, name in ipairs(crew.menders or {}) do
                local healer, plan = crew.members[name], crew.orders[name]
                if healer ~= me and state.present(healer) and plan ~= nil and plan.steady ~= nil and M.pinned(crew, healer) == false then
                    healers[#healers + 1] = {
                        screen = { field.screen(map, healer.x, healer.y) },
                        rate   = plan.steady.hp * tactics.share(crew, healer, plan) / crew.beat,
                        steps  = field.flow(map, healer.x, healer.y, 2 * crew.horizon, nil, shut),
                    }
                end
            end
        end
        if #healers == 0 then
            return 0
        end
        local key, comfort, lost = y * map.width + x, math.min(combat.sight.x, combat.sight.y) - combat.adjacent, 0
        for index = 1, #healers do
            local entry  = healers[index]
            local screen = entry.screen
            local edge   = math.min(x - screen[1], screen[2] - x, y - screen[3], screen[4] - y)
            local loss   = edge < 0 and 1 or 1 - (math.min(edge, combat.adjacent) / combat.adjacent) ^ 2
            if loss > 0 then
                local steps = entry.steps[key] or 2 * crew.horizon + 1
                lost        = lost + entry.rate * loss * math.max(steps - comfort, 0) * crew.pace
            end
        end
        return fine * lost / blow
    end
end

local function piled(crew, me)
    local lying, width, barred = {}, crew.field.width, me.barred or {}
    for _, pile in ipairs(me.piles or {}) do
        if barred[pile.oid] == nil then
            lying[pile.y * width + pile.x] = true
        end
    end
    return lying
end

function M.lure(crew, me)
    local pile, toll, plan = me.claimed, tactics.wage(crew), crew.orders[me.name]
    local width            = crew.field.width
    local steps            = pile ~= nil and tactics.idle(crew, me, pile) or nil
    if steps == nil or toll == nil or plan == nil or (pile.x == me.x and pile.y == me.y) then
        return nil
    end
    local heal = tactics.mend(crew, me)
    local gain = loot.value(crew, pile) - toll * steps * crew.pace
    if gain <= 0 then
        return nil
    end
    local blows = (plan.blow or 0) > 0 and heal > 0 and gain / (toll * math.ceil(plan.blow / heal) * crew.beat) or nil
    return { key = pile.y * width + pile.x, blows = blows, span = gain / toll, whole = loot.value(crew, pile) / toll }
end

function M.plan(crew, view, me, worth, exposed, order, rate, fight)
    local ambush = order ~= nil and order.ambush or nil
    local land   = nil
    local lure   = M.lure(crew, me)
    local judge  = worth
    if lure ~= nil and (rate ~= nil or lure.blows ~= nil) then
        local width = crew.field.width
        judge       = function(x, y, fine, vaulted, spare, hits, met, level)
            if y * width + x ~= lure.key then
                return worth(x, y, fine, vaulted, spare, hits, met, level)
            end
            local passing = fight ~= nil and (hits - met) * fine * exposed or 0
            local more    = passing + (rate ~= nil and (fight ~= nil and lure.whole or lure.span) * fine * rate or lure.blows * fine * exposed)
            return raised(more, worth(x, y, fine, vaulted, spare, hits, met, level))
        end
    end
    local haven = me.haven
    if haven ~= nil and crew.now - haven.at <= 2 * crew.pace then
        local span, plain = crew.field.width + crew.field.height, judge
        judge             = function(x, y, fine, ...)
            return raised(-fine * (abs(haven.x - x) + abs(haven.y - y)) / span, plain(x, y, fine, ...))
        end
    end
    local drawn = judge
    if ambush ~= nil and me.mp >= ambush.mp and (me.ready[ambush.spell] or 0) <= crew.now then
        local hands, width = require("crew.hands"), crew.field.width
        land               = function(x, y, face)
            local over   = { x = x + field.DX[face], y = y + field.DY[face] }
            local holder = crew.taken[over.y * width + over.x]
            if holder == nil or crew.members[holder.name] == holder then
                return nil
            end
            return hands.landing(crew, me, over, face)
        end
        local lost         = followed(crew, me)
        judge              = function(x, y, fine, vaulted, ...)
            return raised(vaulted and -lost(x, y, fine) or 0, drawn(x, y, fine, vaulted, ...))
        end
    end
    local blow                                                 = (crew.orders[me.name] or {}).blow or 0
    local bound                                                = blow > 0 and math.max(0, math.ceil(me.hp / (blow * combat.behind * combat.critical.factor)) - 1) or nil
    local direction, blows, gx, gy, top, leap, far, flow, hold, wake = engine.plan(view.native, crew.field.terrain, fight and fight.taken or crew.taken, me.x, me.y, crew.now, crew.pace,
        math.floor(math.min(danger.margin(crew, me), crew.margin + crew.pace)), crew.horizon, math.max(crew.brave, fight and fight.prize or 0),
        exposed, judge, land, bound, piled(crew, me), fight and fight.strokes or nil, fight and fight.toll or nil, fight and fight.leave or nil, fight and fight.shut or nil)
    me.leap                                                    = nil
    me.haven                                                   = gx ~= nil and { x = gx, y = gy, at = crew.now } or nil
    if leap == true and direction ~= nil then
        me.leap = { x = me.x, y = me.y, face = direction, at = crew.now }
        return nil, blows, gx, gy, top, far, flow, hold, wake
    end
    return direction, blows, gx, gy, top, far, flow, hold, wake
end

function M.pinned(crew, member)
    if (member.held or 0) > crew.now or (crew.anchor ~= nil and crew.anchor.name == member.name) then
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

local function heeled(crew, me, lead)
    local map  = crew.field
    local heel = me.heel
    if heel == nil or heel.map ~= map or heel.x ~= lead.x or heel.y ~= lead.y then
        heel    = { map = map, x = lead.x, y = lead.y, steps = field.flow(map, lead.x, lead.y) }
        me.heel = heel
    end
    return heel.steps
end

local function rounds(held, first, gap)
    local late, at, spent = { [first] = 0 }, first, 0
    for _ = 2, #held do
        local best, least = nil, huge
        for index = 1, #held do
            local far = late[index] == nil and gap(held[at], held[index].member.x, held[index].member.y) or huge
            if far < least then
                best, least = index, far
            end
        end
        spent          = spent + least
        late[best], at = spent, best
    end
    return late
end

local function drawn(crew, me)
    local map, held = crew.field, {}
    local gathers   = crew.blast ~= nil and crew.blaster == me.name
    me.drawn        = me.drawn or {}
    for name, member in pairs(crew.members) do
        local order = crew.orders[name]
        if member ~= me and state.present(member) and order ~= nil and M.pinned(crew, member) and (gathers == false or tactics.cornered(crew, member) or (crew.anchor ~= nil and crew.anchor.name == name)) then
            local reach = order.reach
            local range = math.max(reach.x, reach.y)
            local trail = me.drawn[name]
            if trail == nil or trail.map ~= map or trail.x ~= member.x or trail.y ~= member.y then
                trail          = { map = map, x = member.x, y = member.y, steps = field.flow(map, member.x, member.y, 2 * range) }
                me.drawn[name] = trail
            end
            local x0, x1, y0, y1 = field.screen(map, member.x, member.y)
            held[#held + 1]      = {
                member = member,
                steps  = trail.steps,
                range  = range,
                left   = math.max(x0, member.x - field.SCREEN.width),
                right  = math.min(x1, member.x + field.SCREEN.width),
                top    = math.max(y0, member.y - field.SCREEN.height),
                bottom = math.min(y1, member.y + field.SCREEN.height),
            }
        end
    end
    if #held == 0 then
        return function()
            return 0
        end
    end
    local function gap(entry, x, y)
        return entry.steps[y * map.width + x] or math.max(2 * entry.range + 1, abs(entry.member.x - x) + abs(entry.member.y - y))
    end
    for index = 1, #held do
        held[index].rounds = rounds(held, index, gap)
    end
    return function(x, y, fine)
        local pull = huge
        for index = 1, #held do
            local first, total = gap(held[index], x, y), 0
            for other = 1, #held do
                total = total + ((first + held[index].rounds[other]) / held[other].range) ^ 2
            end
            pull = math.min(pull, total)
        end
        for index = 1, #held do
            local entry = held[index]
            if x < entry.left or x > entry.right or y < entry.top or y > entry.bottom then
                pull = pull + 1
            end
        end
        return -fine * crew.brave * pull
    end
end

function M.roam(crew, me)
    local map    = crew.field
    local goal   = crew.goal
    local anchor = crew.anchor
    if anchor ~= nil then
        if field.sees(map, anchor.x, anchor.y, me.x, me.y) then
            return nil, crew.now + crew.pace
        end
        goal = { index = -1 - (anchor.y * map.width + anchor.x), x = anchor.x, y = anchor.y }
    end
    if goal == nil then
        return nil, huge
    end
    local flow = crew.flow
    if flow == nil or flow.index ~= goal.index then
        flow      = { index = goal.index, steps = field.flow(map, goal.x, goal.y) }
        crew.flow = flow
    end
    local best, least = nil, flow.steps[me.y * map.width + me.x]
    if least == nil then
        if anchor == nil then
            crew.scouted[goal.index] = crew.now
        end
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
    if best == nil then
        if waiting == false and anchor == nil then
            crew.scouted[goal.index] = crew.now
        end
        return nil, crew.now + crew.pace
    end
    local order    = crew.orders[me.name]
    local exposure = require("crew.hands").jeopardy(crew, me, order)
    local function worth(x, y, weight)
        local key  = y * map.width + x
        local late = (flow.steps[key] or map.width * map.height) * crew.pace + (exposure ~= nil and exposure(key) or 0)
        return -weight * late / (crew.horizon * crew.pace)
    end
    return M.plan(crew, danger.view(crew, me.name), me, worth, 1 / crew.horizon, order, nil, { strokes = {}, toll = 1, leave = false, shut = false }), crew.now + crew.pace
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
        return nil, nil
    end
    if pile.x == me.x and pile.y == me.y then
        return nil, crew.now + crew.pace
    end
    local trail = me.trail
    if trail == nil or trail.oid ~= pile.oid then
        trail    = { oid = pile.oid, steps = field.flow(map, pile.x, pile.y) }
        me.trail = trail
    end
    local here        = me.y * map.width + me.x
    local best, least = nil, trail.steps[here]
    if (least == nil and map.open[here] == true) or map.open[pile.y * map.width + pile.x] ~= true then
        me.barred           = me.barred or {}
        me.barred[pile.oid] = true
        return nil, crew.now + crew.pace
    end
    if nearest(crew, me) ~= nil and crew.advance ~= true and crew.leaving == nil then
        return nil, nil
    end
    for direction = 1, 4 do
        local tx, _, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (trail.steps[key] or huge) < (least or huge) then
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

local function mendable(crew, me)
    for _, name in ipairs(crew.menders) do
        local healer, steady = crew.members[name], crew.orders[name].steady
        if healer.elsewhere == nil and state.present(healer) and healer.mp >= steady.mp and
            (healer == me or field.sees(crew.field, healer.x, healer.y, me.x, me.y)) then
            return true
        end
    end
    return false
end

local function rejoin(crew, me, order, lead)
    local map, steps  = crew.field, heeled(crew, me, lead)
    local best, least = nil, steps[me.y * map.width + me.x] or huge
    for direction = 1, 4 do
        local tx, _, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (steps[key] or huge) < least then
            best, least = direction, steps[key]
        end
    end
    if best == nil then
        return M.follow(crew, me, order)
    end
    return best, crew.now + crew.pace
end

function M.advance(crew, me, order)
    local map   = crew.field
    local way   = field.onto(map, crew.bound.map)
    local lead  = crew.members[crew.lead]
    local ahead = way.steps[lead.y * map.width + lead.x] or 0
    if lead.elsewhere ~= nil and (me.thirsty == true or (me.foothold ~= nil and me.hp <= me.foothold and mendable(crew, me))) then
        return nil, crew.now + crew.pace
    end
    local here = me.y * map.width + me.x
    if lead.elsewhere ~= nil or (crew.settled ~= nil and (me == lead or (way.steps[here] or 0) > ahead)) then
        return M.depart(crew, me, way, order.exposed or 1)
    end
    if crew.settled ~= nil and way.doors[here] ~= nil and way.doors[lead.y * map.width + lead.x] == nil and M.around(crew, lead, way, {}) == nil then
        return M.depart(crew, me, way, order.exposed or 1)
    end
    if me ~= lead and field.sees(map, lead.x, lead.y, me.x, me.y) == false then
        return rejoin(crew, me, order, lead)
    end
    local count = 0
    for _, member in pairs(crew.members) do
        count = member.elsewhere == nil and count + 1 or count
    end
    local steps       = way.steps
    local best, least = nil, steps[here]
    if least == nil then
        for _, exit in ipairs(map.exits) do
            local since = me.stood ~= nil and me.stood.at or crew.now
            if exit.x == me.x and exit.y == me.y and exit.dest == crew.bound.map and crew.now - since < 2 * crew.pace then
                return nil, since + 2 * crew.pace
            end
        end
        for direction = 1, 4 do
            local tx, _, key = walk(map, me.x, me.y, direction)
            if tx ~= nil and crew.taken[key] == nil and steps[key] ~= nil and (least == nil or steps[key] < least) then
                best, least = direction, steps[key]
            end
        end
        return best, crew.now + crew.pace
    end
    if way.near[here] <= count then
        return nil, crew.now + crew.pace
    end
    local bar = me.bar
    if bar ~= nil and (bar.way ~= way or least < bar.steps) then
        bar, me.bar = nil, nil
    end
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        local seen        = tx ~= nil and (me == lead or field.sees(map, lead.x, lead.y, tx, ty))
        if bar == nil and seen and crew.taken[key] == nil and (steps[key] or huge) < least then
            best, least = direction, steps[key]
        end
    end
    if best ~= nil then
        return best, crew.now + crew.pace
    end
    if me ~= lead and ahead < least then
        return rejoin(crew, me, order, lead)
    end
    if me ~= lead then
        return nil, crew.now + crew.pace
    end
    if way.near[here] <= 2 * count then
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

function M.door(map, way, at)
    while way.doors[at] == nil do
        local lower = nil
        for side = 1, 4 do
            local tx, _, key = walk(map, at % map.width, at // map.width, side)
            if tx ~= nil and (way.steps[key] or huge) < (way.steps[lower] or way.steps[at]) then
                lower = key
            end
        end
        if lower == nil then
            return nil
        end
        at = lower
    end
    return { x = at % map.width, y = at // map.width }
end

function M.aim(crew, me, direction)
    local map  = crew.field
    local way  = field.onto(map, crew.bound.map)
    local here = me.y * map.width + me.x
    if way == nil or way.steps[here] == nil or me.elsewhere ~= nil then
        return
    end
    local door = M.door(map, way, here)
    if door == nil then
        return
    end
    me.going = door
    if direction ~= nil then
        return
    end
    me.jammed = M.barred(crew, me, way.steps, me.going, 0)
end

function M.barred(crew, me, steps, goal, range)
    local map  = crew.field
    local here = steps[me.y * map.width + me.x]
    for side = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, side)
        local holder      = tx ~= nil and crew.solid[key] or nil
        if here ~= nil and holder ~= nil and holder.oid == nil and crew.members[holder.name] ~= holder and (steps[key] or huge) < here then
            return { x = tx, y = ty, gx = goal.x, gy = goal.y, range = range }
        end
    end
    return nil
end

function M.trail(crew, me, order, direction)
    local lead  = crew.members[order.lead]
    local reach = order.reach
    if direction ~= nil or lead == nil or lead == me or lead.elsewhere ~= nil or lead.dead == true then
        return
    end
    if abs(lead.x - me.x) <= reach.x and abs(lead.y - me.y) <= reach.y and field.sees(crew.field, me.x, me.y, lead.x, lead.y) then
        return
    end
    me.jammed = M.barred(crew, me, heeled(crew, me, lead), lead, 1)
end

function M.around(crew, me, way, left)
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
            if tx ~= nil and first[key] == nil and crew.taken[key] == nil and left[key] == nil then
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
    local here = me.y * crew.field.width + me.x
    return way ~= nil and way.doors[here] == direction, way ~= nil and way.hops[here] == true
end

function M.depart(crew, me, way, exposed)
    local map    = crew.field
    local now    = crew.now
    local here   = me.y * map.width + me.x
    local barred = me.sealed or {}
    me.sealed    = barred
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
        local best, least = nil, huge
        for direction = 1, 4 do
            local tx, _, key = walk(map, me.x, me.y, direction)
            if tx ~= nil and crew.taken[key] == nil and (way.steps[key] or huge) < least then
                best, least = direction, way.steps[key]
            end
        end
        return back or best, now + crew.pace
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
            best   = M.around(crew, me, way, detour ~= nil and detour.left or {})
            detour = best ~= nil and (detour or { steps = steps[here], left = {} }) or nil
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
            if crew.mobs[oid] ~= nil then
                crew.mobs[oid].dealt = nil
            end
        end
        me.lagged = nil
        return nil
    end
    return last
end

local function opening(crew, view, x, y, start)
    local map, width  = crew.field, crew.field.width
    local first       = y * width + x
    local steps       = { [first] = 0 }
    local queue, head = { first }, 1
    while queue[head] ~= nil and #queue < crew.horizon do
        local at = queue[head]
        head     = head + 1
        for direction = 1, #field.DX do
            local tx, ty, key = walk(map, at % width, at // width, direction)
            if tx ~= nil and steps[key] == nil and crew.taken[key] == nil and start + (steps[at] + 1) * crew.pace + crew.margin < danger.at(view, tx, ty) then
                steps[key]        = steps[at] + 1
                queue[#queue + 1] = key
            end
        end
    end
    return #queue
end

local function grave(crew)
    local back = crew.back
    if back == nil or back.field ~= crew.field then
        return nil
    end
    for _, member in pairs(crew.members) do
        local corpse = state.present(member) and member.corpse or nil
        if corpse ~= nil and corpse.x == back.x and corpse.y == back.y then
            return back
        end
    end
    return nil
end

local function vacant(crew)
    for oid in pairs(crew.mobs) do
        if crew.stranded == nil or crew.stranded[oid] == nil then
            return false
        end
    end
    return true
end

local function burden(crew, me, order)
    local window = crew.horizon * crew.pace
    local blow   = (order.blow or 0) * (1 + combat.critical.chance * (combat.critical.factor - 1))
    local heal   = 0
    for _, flow in ipairs(tactics.relief(crew, me)) do
        heal = heal + flow.hp / flow.every
    end
    if heal == 0 and order.steady ~= nil and me.mp >= order.steady.mp then
        heal = order.steady.hp / crew.beat
    end
    local owed = math.max(0, blow - math.max(0, me.hp + heal * window - me.max_hp))
    local dent = blow > 0 and math.min(window, math.max(tactics.dent(crew, me, order, blow), owed > 0 and (heal > 0 and owed / heal or huge) or 0)) or 0
    return dent, math.max(dent / window, 1 / crew.horizon), owed
end

local function shares(crew, me, order)
    local bent  = crew.bents[me.name]
    local whole = bent.melee + bent.ranged
    if #order.casts == 0 or bent.ranged * crew.horizon < whole then
        return 1, 0
    elseif bent.melee * crew.horizon < whole then
        return 0, 1
    end
    return bent.melee / whole, bent.ranged / whole
end

local function tolls(crew, me, order, power, able)
    local window        = crew.horizon * crew.pace
    local dent, _, owed = burden(crew, me, order)
    local spent         = (able == false or owed == 0) and 0 or power > 0 and owed * order.strike.rate / power or window
    local mended        = 0
    for _, flow in ipairs(tactics.relief(crew, me)) do
        mended = mended + flow.hp / flow.every
    end
    local tended = mended > 0 and (order.blow or 0) / mended or 0
    return tactics.stands(crew, me, order, me.hp) and math.min(1, math.max(dent, tended, spent) / window) or 1
end

local function lagging(crew, me, prey, near, shot)
    local blow = near > 0 and (me.swing or 0) / crew.swing or 0
    if blow <= 0 then
        return function()
            return 0
        end
    end
    local share = blow / (blow + shot)
    local spare = shot > 0 and prey.hp / shot - prey.hp / (blow + shot) or huge
    return function(steps)
        return math.min(math.max(0, steps - 1) * crew.pace * share, spare)
    end
end

local function arrivals(crew, me, marks, span)
    local width, tall  = crew.field.width, crew.field.height
    local lines, times = {}, {}
    table.sort(marks, function(a, b)
        return a.oid < b.oid
    end)
    local function land(mob, x, y, at)
        if x < 0 or y < 0 or x >= width or y >= tall then
            return
        end
        local key = y * width + x
        local line, time = lines[key], times[key]
        if line == nil then
            lines[key], times[key] = { mob }, { at }
            return
        end
        local spot = #line + 1
        while spot > 1 and time[spot - 1] > at do
            line[spot], time[spot] = line[spot - 1], time[spot - 1]
            spot                   = spot - 1
        end
        line[spot], time[spot] = mob, at
    end
    for index = 1, #marks do
        local mob  = marks[index]
        local acts = math.max(mob.acted + mob.period, crew.now, mob.still or 0) - crew.now
        local far  = acts + mob.period < span and tactics.aimed(crew, mob, me) > 0 and math.ceil((span - acts) / mob.period) or 1
        for gap = 1, far do
            local at = gap == 1 and 0 or acts + (gap - 1) * mob.period
            for side = 0, gap - 1 do
                land(mob, mob.x + side, mob.y - gap + side, at)
                land(mob, mob.x + gap - side, mob.y + side, at)
                land(mob, mob.x - side, mob.y + gap - side, at)
                land(mob, mob.x - gap + side, mob.y - side, at)
            end
        end
    end
    return lines, times
end

local function accrued(time, seats, unit, from, room, worth)
    local total = 0
    for index = 1, seats do
        local start = math.max(from, time[index] / unit)
        local till  = index < seats and time[index + 1] / unit or room
        total       = total + worth(index) * math.max(0, math.min(till, room) - start)
    end
    return total
end

local function swept(held, open, more, side, back)
    local top = 0
    for face = 1, 4 do
        local left = held[face] and more or more - 1
        if open[face] and left >= 0 then
            local sum, rest = 1, {}
            for other = 1, 4 do
                local gain = other == field.BACK[face] and back or side
                if other ~= face and held[other] then
                    sum = sum + gain
                elseif other ~= face and open[other] then
                    rest[#rest + 1] = gain
                end
            end
            table.sort(rest, function(a, b)
                return a > b
            end)
            for index = 1, math.min(left, #rest) do
                sum = sum + rest[index]
            end
            top = math.max(top, sum)
        end
    end
    return top
end

local function sweeps(crew, me, order, marks, power, toll)
    local side, back = tactics.splashes(crew, me)
    if side + back <= 0 then
        return nil
    end
    local map, span = crew.field, crew.horizon * crew.pace
    local swing     = require("crew.hands").stroke(crew, me, order, power) * math.max(side, back) / crew.swing
    local worthy    = {}
    for _, mob in ipairs(marks) do
        if swing * mob.period > toll * span then
            worthy[#worthy + 1] = mob
        end
    end
    local lines, times = arrivals(crew, me, worthy, span)
    local spots        = {}
    return function(key, from)
        local line, time = lines[key], times[key]
        if line == nil or from >= span then
            return 1
        end
        local spot = spots[key]
        if spot == nil then
            local x, y = key % map.width, key // map.width
            spot       = { held = {}, open = {}, count = 0, seats = 0 }
            for index = 1, #line do
                for direction = 1, 4 do
                    if time[index] == 0 and line[index].x == x + field.DX[direction] and line[index].y == y + field.DY[direction] then
                        spot.held[direction], spot.count = true, spot.count + 1
                    end
                end
            end
            for direction = 1, 4 do
                spot.open[direction] = spot.held[direction] or walk(map, x, y, direction) ~= nil
                spot.seats           = spot.seats + (spot.open[direction] and 1 or 0)
            end
            spots[key] = spot
        end
        return accrued(time, math.min(#line, spot.seats), 1, from, span, function(index)
            spot[index] = spot[index] or (index < spot.count and 1 or swept(spot.held, spot.open, index - spot.count, side, back))
            return spot[index]
        end) / (span - from)
    end
end

local function reaches(crew, me, order, within, apart, power, toll)
    local map          = crew.field
    local hands, found = require("crew.hands"), {}
    local bonus, far   = {}, {}
    local footing      = apart and hands.footing(crew, me, order) or nil
    local shift, marks = huge, {}
    for _, mob in pairs(crew.mobs) do
        if tactics.hunted(crew, mob) and (within == nil or within(mob)) then
            marks[#marks + 1] = mob
            shift             = math.min(shift, math.max(mob.acted + mob.period, mob.still or 0))
            for _, key in ipairs(field.around(map, mob.x, mob.y)) do
                if found[key] == nil then
                    found[key], far[key] = 1, apart and footing(key % map.width, key // map.width) or 0
                end
            end
        end
    end
    local leap = hands.leap(crew, me, order)
    for _, lane in ipairs(leap ~= nil and tactics.lanes(crew, me, leap) or {}) do
        if hands.lands(crew, me, order, leap, lane) then
            local key  = lane.y * map.width + lane.x
            bonus[key] = (bonus[key] or 0) + (power > 0 and tactics.amount(leap.damage, me) / power or 0)
            far[key]   = far[key] or 0
        end
    end
    local lure = M.lure(crew, me)
    if lure ~= nil then
        far[lure.key] = far[lure.key] or 0
    end
    if apart then
        local reach = order.reach
        local flow  = field.flow(map, me.x, me.y, crew.horizon)
        local any   = next(far) ~= nil
        setmetatable(far, {
            __index = function(_, key)
                local gain = 0
                local x, y = key % map.width, key // map.width
                for index = 1, flow[key] ~= nil and #marks or 0 do
                    local mob = marks[index]
                    if abs(mob.x - x) <= reach.x and abs(mob.y - y) <= reach.y and field.sees(map, x, y, mob.x, mob.y) then
                        gain = footing(x, y)
                        break
                    end
                end
                rawset(far, key, gain)
                return gain
            end
        })
        for key in pairs(any == false and #marks > 0 and flow or {}) do
            any = any or far[key] > 0
            if any then
                break
            end
        end
        if any == false then
            return nil
        end
    elseif next(far) == nil then
        return nil
    end
    return { near = found, far = far, sweep = sweeps(crew, me, order, marks, power, toll), bonus = bonus, shift = shift, needle = apart and M.needles(crew, me, order) or nil }
end

function M.needles(crew, me, order)
    if order.bereft == true or #(order.casts or {}) == 0 or next(crew.mobs) == nil then
        return nil
    end
    local crossing = false
    for _, nuke in ipairs(order.casts) do
        crossing = crossing or (nuke.shape == "cross" and nuke.delay == nil)
    end
    if crossing == false then
        return nil
    end
    local seen = me.needling
    if seen ~= nil and seen.at == crew.now and seen.rev == crew.rev and seen.x == me.x and seen.y == me.y and seen.mp == me.mp then
        return seen.value
    end
    seen                  = { at = crew.now, rev = crew.rev, x = me.x, y = me.y, mp = me.mp }
    me.needling           = seen
    local hands           = require("crew.hands")
    local thrifty         = order.charge == nil and order.strike == nil
    local beats           = crew.pace * crew.horizon / crew.beat
    local stake           = hands.stake(crew, me, order)
    local crosses, single = {}, 0
    for _, nuke in ipairs(order.casts) do
        local cost = tactics.amount(nuke.mp, me)
        if nuke.delay == nil and cost > 0 and (thrifty == false or me.mp >= cost) then
            local rate = thrifty and cost or 1
            if nuke.shape == "cross" then
                crosses[#crosses + 1] = { cost = cost, rate = rate, one = setmetatable({ shape = "one" }, { __index = nuke }) }
            elseif nuke.shape == "one" then
                for _, mob in pairs(crew.mobs) do
                    if tactics.hunted(crew, mob) and field.sees(crew.field, me.x, me.y, mob.x, mob.y) then
                        single = math.max(single, hands.gain(crew, me, nuke, mob, stake) / rate)
                    end
                end
            end
        end
    end
    if #crosses == 0 then
        return nil
    end
    local unit = 0
    if thrifty then
        for _, nuke in ipairs(order.casts) do
            local cost = tactics.amount(nuke.mp, me)
            unit       = cost > 0 and nuke.shape == "one" and math.max(unit, tactics.amount(nuke.damage, me) / cost) or unit
        end
    else
        unit = hands.earning(crew, me, order) * crew.beat
    end
    if unit <= 0 then
        return nil
    end
    local busy   = 0
    local poison = (order.poisons or {})[1]
    if poison ~= nil and me.mp >= poison.mp then
        for _, mob in pairs(crew.mobs) do
            if tactics.hunted(crew, mob) and tactics.hexed(crew, mob, poison.spell) == false and field.sees(crew.field, me.x, me.y, mob.x, mob.y) and
                abs(mob.x - me.x) <= order.reach.x and abs(mob.y - me.y) <= order.reach.y and hands.dosed(crew, poison, mob) > single then
                busy = busy + 1 / math.max(1, #crew.roster)
            end
        end
    end
    local most, least = 0, huge
    for _, cross in ipairs(crosses) do
        most, least = math.max(most, cross.cost), math.min(least, cross.cost)
    end
    if order.charge ~= nil and me.mp < most * math.max(0, beats - busy) then
        busy = busy + 1 / order.charge.chance
    end
    local room = math.max(0, beats - busy)
    if order.charge == nil then
        room = math.min(room, me.mp / least)
    end
    local map   = crew.field
    local width = map.width
    local marks = {}
    for _, mob in pairs(crew.mobs) do
        if tactics.hunted(crew, mob) then
            marks[#marks + 1] = mob
        end
    end
    local lines, times = arrivals(crew, me, marks, room * crew.beat)
    local kept, once = {}, {}
    local function struck(cross, body, mob)
        if hands.holder(crew, me, mob, stake) ~= nil then
            return hands.gain(crew, body, cross.one, mob, stake)
        end
        once[cross]      = once[cross] or {}
        once[cross][mob] = once[cross][mob] or hands.gain(crew, body, cross.one, mob, stake)
        return once[cross][mob]
    end
    seen.value = function(key)
        if kept[key] == nil then
            local x, y = key % width, key // width
            local line, time = lines[key], times[key]
            local seats = line ~= nil and #line > 1 and math.min(#line, #field.around(map, x, y)) or 0
            local best = 0
            if seats > 1 then
                local body = setmetatable({ x = x, y = y }, { __index = me })
                for _, cross in ipairs(crosses) do
                    local sum   = 0
                    local total = accrued(time, seats, crew.beat, 0, room, function(index)
                        sum = sum + struck(cross, body, line[index])
                        return math.max(0, sum / cross.rate - single)
                    end)
                    best        = math.max(best, total)
                end
            end
            kept[key] = best / unit / beats
        end
        return kept[key]
    end
    return seen.value
end

local function rewards(crew, gains)
    local window = crew.horizon * crew.pace
    return function(key, level, weight)
        local due   = crew.now + level * crew.pace
        local scale = weight / window
        local near  = gains.near[key] or 0
        local far   = gains.far[key] or 0
        if gains.needle ~= nil and far > 0 then
            far = far * (1 + gains.needle(key))
        end
        if gains.sweep ~= nil and near > 0 then
            near = gains.sweep(key, level * crew.pace)
        end
        local extra = due <= gains.shift and (gains.bonus[key] or 0) * scale or 0
        if near == 0 and far == 0 then
            return extra
        end
        return extra, near * scale, near > 0 and scale or 0, far * scale
    end
end

function M.closing(crew, me, steps)
    local map  = crew.field
    local here = steps[me.y * map.width + me.x] or huge
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and (steps[key] or huge) < here then
            local open = true
            for _, mob in pairs(crew.mobs) do
                open = open and abs(mob.x - tx) + abs(mob.y - ty) > 1
            end
            if open then
                return false
            end
        end
    end
    return true
end

function M.detour(crew, me, blast)
    local map, trail = crew.field, blast.trail
    if trail == nil or trail.goals == nil then
        return trail
    end
    local shut = {}
    for oid, mob in pairs(crew.mobs) do
        if oid ~= trail.oid then
            shut[mob.y * map.width + mob.x] = true
            for direction = 1, 4 do
                shut[(mob.y + field.DY[direction]) * map.width + mob.x + field.DX[direction]] = true
            end
        end
    end
    local kept = blast.detour
    if kept ~= nil and kept.base == trail then
        local x, y, open = me.x, me.y, true
        local gap        = kept.steps[y * map.width + x]
        while open and gap ~= nil and gap > 0 do
            local nx, ny, least = nil, nil, gap
            for direction = 1, 4 do
                local tx, ty, key = walk(map, x, y, direction)
                if tx ~= nil and (kept.steps[key] or huge) < least then
                    nx, ny, least = tx, ty, kept.steps[key]
                end
            end
            open      = nx ~= nil and (least == 0 or shut[ny * map.width + nx] == nil)
            x, y, gap = nx, ny, least
        end
        if open and gap ~= nil then
            return kept
        end
    end
    blast.detour = { base = trail, oid = trail.oid, steps = field.airy(map, trail.goals, shut) }
    return blast.detour
end

function M.sealed(crew, blast, goals, limit)
    local pack = {}
    for oid in pairs(blast.bound or {}) do
        pack[#pack + 1] = crew.mobs[oid]
    end
    return #goals > 0 and field.sealing(crew.field, goals, pack, crew.now, crew.pace, limit) or nil
end

function M.narrows(crew, me, clear)
    local map, taken = crew.field, {}
    local here       = me.y * map.width + me.x
    local slack      = tactics.room(map, me.x, me.y) < 1 and clear[here] ~= nil and clear[here] - crew.pace or huge
    for key, holder in pairs(crew.taken) do
        taken[key] = holder
    end
    for key, last in pairs(clear) do
        local x, y = key % map.width, key // map.width
        local gap  = abs(me.x - x) + abs(me.y - y)
        if gap > 0 and last - (gap + 1) * crew.pace < math.min(0, slack) and tactics.room(map, x, y) < 1 then
            taken[key] = taken[key] or me
        end
    end
    return taken
end

function M.sealing(crew, me, blast, way, limit)
    local map, goals = crew.field, {}
    for key, steps in pairs(way ~= nil and way.steps or {}) do
        if steps <= 1 then
            goals[#goals + 1] = key
        end
    end
    for _, post in ipairs(field.posts(map)) do
        if field.sees(map, me.x, me.y, post.x, post.y) == false then
            goals[#goals + 1] = post.y * map.width + post.x
        end
    end
    return M.sealed(crew, blast, goals, limit)
end

function M.nearing(blast, here, goal)
    local trail = blast.trail
    local key   = trail.oid or trail
    local least = blast.least
    if least == nil or least.key ~= key then
        least       = { key = key, gap = huge }
        blast.least = least
    end
    least.gap = math.min(least.gap, trail.steps[here] or huge)
    return (trail.steps[goal] or huge) < least.gap
end

function M.engage(crew, me, order)
    local within, head = M.leash(crew, me, order)
    if within ~= nil then
        local reach = order.reach
        local near  = abs(head.x - me.x) <= reach.x and abs(head.y - me.y) <= reach.y and field.sees(crew.field, me.x, me.y, head.x, head.y)
        if near == false or nearest(crew, me, within) == nil then
            return M.follow(crew, me, order)
        end
    end
    if vacant(crew) then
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
    local quarry      = order.bereft ~= true and M.quarry(crew, me, within) or nil
    if beside(crew, me.x, me.y) ~= nil then
        me.engaged = now
    end
    local blast = crew.blast ~= nil and crew.blaster == me.name and crew.blast or nil
    if blast ~= nil and blast.fire == true and blast.hold ~= true then
        me.cornered = fine == false and danger.threat(view, me.x, me.y, 2) or nil
        return nil, now + crew.pace
    end
    if blast ~= nil then
        M.behind(crew, me)
    end
    if blast ~= nil and blast.way == nil and blast.held == 0 and blast.coming == 0 and crew.goal ~= nil then
        me.cornered = nil
        return M.roam(crew, me)
    end
    local near, apart    = shares(crew, me, order)
    apart                = apart > 0 and apart * require("crew.hands").sustain(crew, me, order) or apart
    local power, _, able = tactics.might(crew, me, order)
    local toll           = tolls(crew, me, order, power, able)
    local gains          = order.bereft ~= true and blast == nil and reaches(crew, me, order, within, apart > 0, power, toll) or nil
    local map, width     = crew.field, crew.field.width
    local here           = me.y * width + me.x
    local back           = quarry == nil and gains == nil and grave(crew) or nil
    if quarry == nil and gains == nil and crew.anchor ~= nil then
        return M.roam(crew, me)
    end
    local window  = crew.horizon * crew.pace
    local exposed = math.max(blast ~= nil and blast.pace > 0 and blast.dent / blast.pace / window or toll, 1 / crew.horizon)
    local sight   = view
    local cover   = drawn(crew, me)
    local way     = crew.onward ~= nil and field.onto(map, crew.onward.map) or nil
    local corpse  = me.corpse
    local mending = order.bereft ~= true and tactics.backed(crew, me.name) and tactics.mended(crew, me, order) or 0
    local strokes = gains ~= nil and require("crew.hands").strokes(crew, me, order, power, near > 0, apart) or {}
    local fight   = { strokes = strokes, toll = toll, leave = fine == false, shut = blast == nil and mending == 0 }
    local chase   = nil
    if quarry ~= nil then
        chase = me.chase
        if chase == nil or chase.oid ~= quarry.oid or chase.x ~= quarry.x or chase.y ~= quarry.y or chase.map ~= map then
            chase    = { oid = quarry.oid, x = quarry.x, y = quarry.y, map = map, steps = field.flow(map, quarry.x, quarry.y) }
            me.chase = chase
        end
    end
    local lag         = chase ~= nil and blast == nil and lagging(crew, me, quarry, near, apart * power) or nil
    local burst, seek = nil, 0
    local body        = setmetatable({ mp = blast ~= nil and blast.mana or nil }, { __index = me })
    local trail       = blast ~= nil and M.detour(crew, me, blast) or nil
    local pace        = blast ~= nil and blast.pace or 0
    for _, list in ipairs(blast ~= nil and { order.blasts or {} } or {}) do
        for _, plan in ipairs(list) do
            if plan.spell == blast.spell then
                burst = plan
                seek  = pace > 0 and blast.fresh * tactics.amount(blast.damage or plan.damage, body, nil) / pace or 0
            end
        end
    end
    local hands   = require("crew.hands")
    local stances = blast == nil and hands.poised(crew, me, order) or {}
    local reward = gains ~= nil and rewards(crew, gains) or function()
        return 0
    end
    local poised = hands.armed(crew, me, stances)
    local rate   = #poised > 0 and tactics.pace(crew) or 0
    local aimed  = {}
    for _, poise in ipairs(rate > 0 and poised or {}) do
        for key, hits in pairs(tactics.angles(crew, poise.sweep, poise.need)) do
            aimed[key] = math.max(aimed[key] or 0, hits * poise.hit / rate)
        end
    end
    local exposure = blast == nil and hands.jeopardy(crew, me, order) or nil
    local more     = burst ~= nil and pace > 0 and blast.more or 0
    local unit     = more > 0 and tactics.amount(blast.damage or burst.damage, body, nil) / pace or 0
    local leave    = nil
    if more > 0 then
        leave = M.sealing(crew, me, blast, way, 2 * window)
    end
    local clear  = burst ~= nil and M.sealed(crew, blast, tactics.roomy(map), 2 * window) or nil
    fight.taken  = clear ~= nil and M.narrows(crew, me, clear) or nil
    local centre = setmetatable({ x = 0, y = 0 }, { __index = body })
    local spot   = { x = 0, y = 0 }
    local bound  = blast ~= nil and blast.bound or {}
    local reach  = burst ~= nil and burst.reach or combat.sight
    local dealt  = {}
    local function deals(dx, dy)
        local key    = dx * (2 * map.height) + dy
        local amount = dealt[key]
        if amount == nil then
            spot.x, spot.y = dx, dy
            amount         = tactics.amount(blast.damage or burst.damage, centre, spot)
            dealt[key]     = amount
        end
        return amount
    end
    local herd = {}
    for oid, mob in pairs(burst ~= nil and crew.mobs or {}) do
        local x0, x1, y0, y1 = 1, 0, 1, 0
        if leave ~= nil and bound[oid] == true and (mob.still or 0) <= crew.now then
            x0, x1, y0, y1 = field.screen(map, mob.x, mob.y)
        end
        local rest      = math.max(0, (mob.still or 0) - crew.now)
        local towed     = bound[oid] ~= true and tactics.towed(crew, mob, me)
        herd[#herd + 1] = {
            x      = mob.x,
            y      = mob.y,
            hp     = mob.hp or huge,
            bound  = bound[oid] == true and rest == 0,
            wakes  = (bound[oid] == true or towed) and rest or nil,
            still  = rest > 0 or towed,
            period = mob.period,
            steps  = window // mob.period,
            x0     = x0,
            x1     = x1,
            y0     = y0,
            y1     = y1,
        }
    end
    local cost  = blast ~= nil and blast.cost or 0
    local ahead = blast ~= nil and blast.ahead or 0
    table.sort(herd, function(a, b)
        local near, far = abs(a.x - me.x) + abs(a.y - me.y), abs(b.x - me.x) + abs(b.y - me.y)
        if near ~= far then
            return near < far
        end
        return a.y * width + a.x < b.y * width + b.x
    end)
    fight.prize = burst ~= nil and pace > 0 and #herd * tactics.amount(blast.damage or burst.damage, body, nil) / pace / window or 0
    local lasts = blast ~= nil and blast.seek == true and math.max(0, 1 - (blast.rest or 0) / window) or 1
    local crowd = burst ~= nil and engine.pack(map.terrain, crew.taken, herd, reach.x, reach.y, here, cost, ahead) or nil
    local function pack(x, y)
        local total, count = engine.weigh(crowd, x, y, deals)
        return (pace > 0 and total / pace or window) * tactics.room(map, x, y) * lasts, count
    end
    local followers = burst ~= nil and trail ~= nil and blast.seek ~= true and M.closing(crew, me, trail.steps) == false and select(2, pack(me.x, me.y)) or 0
    local function trapped(x, y, level)
        local last = leave ~= nil and leave[y * width + x] or nil
        local shut = last ~= nil and 1 - (last >= level * crew.pace and last or 0) / window or 0
        if shut <= 0 then
            return 0
        end
        return shut * math.max(0, more - (blast.nigh or 0) * field.standable(map, x, y, reach, reach == combat.sight)) * unit
    end
    local function worth(x, y, weight, _, safe, hits, met, level)
        local key          = y * width + x
        local gathered, by = 0, 0
        if burst ~= nil then
            gathered, by = pack(x, y)
        end
        local base = cover(x, y, weight) * toll + (gathered + (aimed[key] or 0) - trapped(x, y, level)) * weight / window
        if exposure ~= nil then
            base = base - weight * exposure(key) / window
        end
        if corpse ~= nil then
            base = base - weight * (abs(x - corpse.x) + abs(y - corpse.y)) / (width + map.height)
        elseif trail ~= nil then
            local gap = trail.steps[key] or width * map.height
            base      = base - weight * (by < followers and math.max(gap, trail.steps[here] or gap) or gap) * seek / window
        elseif chase ~= nil then
            local gap = chase.steps[key] or width * map.height
            base      = base - weight * ((lag ~= nil and lag(gap) / window or 0) + gap / (width * map.height))
        elseif way ~= nil then
            base = base - weight * (way.steps[key] or 0) / (width * map.height)
        elseif back ~= nil then
            base = base - weight * (back.steps[key] or 0) / (width * map.height)
        end
        if mending > 0 then
            local due = key == here and (fine and safe or limit - now) or safe + level * crew.pace - danger.margin(crew, me)
            if due < mending then
                return base
            end
            return base + (hits - met) * weight * exposed
        end
        return raised(base, reward(key, level, weight))
    end
    local toward, braved, gx, gy, _, far, flow, hold, wake = M.plan(crew, sight, me, worth, exposed, order, 1 / window, fight)
    local goal                                       = gx ~= nil and gy * width + gx or here
    if blast ~= nil then
        local stands = trail ~= nil and M.nearing(blast, here, goal) == false
        blast.tug = nil
        if stands and burst ~= nil and pace > 0 then
            local tx, ty, gap = nil, nil, trail.steps[here] or huge
            for direction = 1, 4 do
                local nx, ny, key = walk(map, me.x, me.y, direction)
                if nx ~= nil and crew.taken[key] == nil and (trail.steps[key] or huge) < gap then
                    tx, ty, gap = nx, ny, trail.steps[key]
                end
            end
            if tx ~= nil and trail.steps[here] ~= nil and tactics.amount(blast.damage or burst.damage, body, nil) > 0 then
                local whole = tactics.amount(blast.damage or burst.damage, body, nil) / pace
                local pull  = (cover(me.x, me.y, 1) - cover(tx, ty, 1)) * toll * window
                blast.tug   = {
                    mobs  = (pack(me.x, me.y) - pack(tx, ty)) / whole,
                    walk  = (trail.steps[here] - gap) * seek / whole,
                    mates = pull / whole,
                    seal  = (trapped(tx, ty, 1) - trapped(me.x, me.y, 0)) / whole,
                    blow  = exposed * window / whole,
                    due   = danger.at(view, me.x, me.y) - now,
                    next  = danger.at(view, tx, ty) - now,
                }
            end
        end
    end
    local struck = danger.at(view, me.x, me.y) < now + crew.margin
    local aimed  = (flow or 0) > 0
    me.cornered  = aimed == false and struck and (toward == nil or (braved or 0) > 0) and danger.threat(view, me.x, me.y, 2) or nil
    if aimed == false then
        me.haven = nil
    end
    if toward ~= nil then
        return toward, now + crew.pace
    end
    if aimed and hold ~= true and goal == here and limit > now then
        return nil, limit
    end
    return nil, hold == true and wake or now + crew.pace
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

local function posts(crew, me, lead)
    local map, window = crew.field, crew.horizon * crew.pace
    local prey        = M.quarry(crew, lead)
    local stand, far  = lead, 0
    if prey ~= nil then
        local steps = heeled(crew, me, lead)
        local least = nil
        for direction = 1, 4 do
            local tx, ty, key = walk(map, prey.x, prey.y, direction)
            local gap         = tx ~= nil and steps[key] or nil
            if gap ~= nil and (least == nil or gap < least) then
                stand, least = { x = tx, y = ty }, gap
            end
        end
        far = least or 0
    end
    local found = { { x = lead.x, y = lead.y, share = 1 } }
    if far > 0 and far * crew.pace < window then
        found[#found + 1] = { x = stand.x, y = stand.y, share = 1 - far * crew.pace / window }
    end
    local haven = lead.haven
    local back  = haven ~= nil and crew.now - haven.at <= 2 * crew.pace and heeled(crew, me, lead)[haven.y * map.width + haven.x] or nil
    if back ~= nil and back > 0 and back * crew.pace < window and (haven.x ~= stand.x or haven.y ~= stand.y) then
        found[#found + 1] = { x = haven.x, y = haven.y, share = 1 - back * crew.pace / window }
    end
    return found
end

local function hidden(crew, me, caster)
    local map, shown     = crew.field, crew.known.shown
    local width          = map.width
    local x0, x1, y0, y1 = field.screen(map, caster.x, caster.y)
    local left, _, top   = field.screen(map, x0, y0)
    local right          = math.min(map.width, x1 + field.SCREEN.width) - 1
    local foot           = math.min(map.height, y1 + field.SCREEN.height) - 1
    local mates          = {}
    for name, mate in pairs(crew.members) do
        if mate ~= me and name ~= caster.name and mate.dead ~= true and mate.elsewhere == nil then
            mates[#mates + 1] = mate
        end
    end
    local sums, span = {}, right - left + 2
    for index = 0, span * (foot - top + 2) - 1 do
        sums[index] = 0
    end
    for y = top, foot do
        local row = 0
        for x = left, right do
            if shown[y * width + x] == nil then
                local own, mine = abs(me.x - x) + abs(me.y - y), 1
                for index = 1, #mates do
                    local mate = mates[index]
                    local gap  = abs(mate.x - x) + abs(mate.y - y)
                    if gap < own or gap == own and mate.name < me.name then
                        mine = 0
                        break
                    end
                end
                row = row + mine
            end
            local at = (y - top + 1) * span + x - left + 1
            sums[at] = sums[at - span] + row
        end
    end
    return function(x, y)
        if x < x0 or x > x1 or y < y0 or y > y1 then
            return 0
        end
        local a, b, c, d = field.screen(map, x, y)
        b, d             = math.min(b, right), math.min(d, foot)
        local over, base = (c - top) * span - left, (d - top + 1) * span - left
        return sums[base + b + 1] - sums[base + a] - sums[over + b + 1] + sums[over + a]
    end
end

function M.strays(crew, me)
    local blast, caster = crew.blast, crew.members[crew.blaster or ""]
    local found         = {}
    if blast == nil or caster == nil or caster.name == me.name then
        return found
    end
    local burst = nil
    for _, plan in ipairs((crew.orders[caster.name] or {}).blasts or {}) do
        burst = plan.spell == blast.spell and plan or burst
    end
    local pace = tactics.plain(crew)
    if burst == nil or pace <= 0 then
        return found
    end
    local map, now = crew.field, crew.now
    local steps    = heeled(crew, me, caster)
    local mine     = field.flow(map, me.x, me.y)
    local body     = setmetatable({ mp = blast.mana }, { __index = caster })
    local each     = tactics.amount(blast.damage or burst.damage, body, nil)
    local window   = crew.horizon * crew.pace
    local term     = math.max((blast.floor or {}).time or 0, window)
    for _, mob in pairs(crew.mobs) do
        local x0, x1, y0, y1 = field.screen(map, mob.x, mob.y)
        local key            = mob.y * map.width + mob.x
        local held           = caster.x >= x0 and caster.x <= x1 and caster.y >= y0 and caster.y <= y1
        for name, mate in pairs(crew.members) do
            if name ~= me.name and mate.dead ~= true and mate.elsewhere == nil and mate.x >= x0 and mate.x <= x1 and mate.y >= y0 and mate.y <= y1 then
                local gap = abs(mate.x - mob.x) + abs(mate.y - mob.y)
                local own = abs(me.x - mob.x) + abs(me.y - mob.y)
                held      = held or gap < own or gap == own and name < me.name
            end
        end
        if held == false and steps[key] ~= nil and mine[key] ~= nil then
            local trail  = field.flow(map, mob.x, mob.y)
            local rest   = math.max(0, (mob.still or 0) - now)
            local stride = math.max(0, window - rest) / mob.period
            local value  = math.min(each, mob.hp or huge) / pace
            local reach  = math.max(burst.reach.x, burst.reach.y)
            found[#found + 1] = function(x, y, spot)
                if x < x0 or x > x1 or y < y0 or y > y1 or trail[spot] == nil or steps[spot] == nil then
                    return 0
                end
                local left = math.max(0, steps[spot] + math.max(0, trail[spot] - stride) - reach)
                return value * math.max(0, 1 - (window + rest + left * mob.period) / term)
            end
        end
    end
    local floor, known = blast.floor or {}, crew.known
    if blast.fire ~= true and known ~= nil and (floor.goal or 0) > blast.held then
        local unseen = hidden(crew, me, caster)
        local dense  = known.share * known.density * floor.keen
        local value  = math.min(each, floor.life) / pace
        local gap    = math.max(0, math.max(combat.sight.x, combat.sight.y) - window / floor.slow)
        local reach  = math.max(burst.reach.x, burst.reach.y)
        found[#found + 1] = function(x, y, spot)
            local count = steps[spot] ~= nil and unseen(x, y) or 0
            if count == 0 then
                return 0
            end
            local left = math.max(0, steps[spot] + gap - reach)
            return value * math.min(floor.goal - blast.held, count * dense) * math.max(0, 1 - (window + left * floor.slow) / term)
        end
    end
    return found
end

local function relied(crew, me, lead, heal)
    local window = crew.horizon * crew.pace
    local blow   = (crew.orders[lead.name] or {}).blow or 0
    local need   = lead.max_hp - lead.hp
    for _, mob in pairs(crew.mobs) do
        need = field.beside(mob, lead) and need + blow * window / mob.period or need
    end
    for _, flow in ipairs(tactics.relief(crew, lead)) do
        need = flow.by ~= me.name and need - flow.hp * window / flow.every or need
    end
    return math.max(0, math.min(1, need / (heal * window)))
end

local function standing(crew, me, head, order, reach, raising, fought)
    local map, window    = crew.field, crew.horizon * crew.pace
    local width, pace    = map.width, crew.pace
    local space, brave   = map.space, crew.brave
    local hp, mine       = me.hp, order.blow or 0
    local lead           = raising == false and head or nil
    local heal           = lead ~= nil and order.steady ~= nil and order.steady.hp * tactics.share(crew, me, order) / crew.beat or 0
    local spots          = heal > 0 and posts(crew, me, lead) or {}
    local steps          = head ~= nil and heeled(crew, me, head) or {}
    local known          = lead ~= nil and (crew.orders[lead.name] or {}).blow or 0
    local blow           = known > 0 and known or lead ~= nil and (lead.struck or 0) > 0 and lead.struck or order.steady ~= nil and order.steady.hp or 1
    local rooms          = lead ~= nil and lead.name == crew.lead and (crew.rooms or {})[me.name] or {}
    local range, far     = math.max(reach.x, reach.y), math.max(combat.sight.x, combat.sight.y)
    local faces          = lead ~= nil and math.max(map.faces[lead.y * width + lead.x] or 4, 1) or 1
    local rx, ry, sees   = reach.x, reach.y, field.sees
    local pocketed       = crew.pocket ~= nil
    local x0, x1, y0, y1 = 0, 0, 0, 0
    if lead ~= nil then
        x0, x1, y0, y1 = field.screen(map, lead.x, lead.y)
    end
    local ranged      = fought ~= true and ((crew.bents or {})[me.name] or {}).ranged or 0
    local marks, from = {}, nil
    for _, mob in pairs(ranged > 0 and crew.mobs or {}) do
        if tactics.hunted(crew, mob) then
            marks[#marks + 1] = mob
        end
    end
    if #marks > 0 then
        from = field.flow(map, me.x, me.y, crew.horizon)
    end
    local needle  = #marks > 0 and M.needles(crew, me, order) or nil
    local lure    = M.lure(crew, me)
    local fetched = lure ~= nil and lure.key or nil
    local drawn   = raising == false and M.strays(crew, me) or {}
    local rate    = heal > 0 and heal / blow or 1 / window
    local relies  = #drawn > 0 and heal > 0 and relied(crew, me, lead, heal) or 1
    return function(x, y, fine, _, safe, hits)
        local key                      = y * width + x
        local dead                     = fought ~= true and hits * mine > hp and window * (1 - hp / (hits * mine)) or 0
        local lost, stray, block, cast = 0, 0, 0, 0
        if lead ~= nil then
            local dx, dy = abs(lead.x - x), abs(lead.y - y)
            local shown  = nil
            for index = 1, #spots do
                local spot  = spots[index]
                local close = abs(spot.x - x) <= rx and abs(spot.y - y) <= ry
                local clear = close and sees(map, x, y, spot.x, spot.y)
                if index == 1 and close then
                    shown = clear
                end
                if clear == false then
                    local over = math.max((steps[key] or dx + dy) - range, 0) * pace
                    lost       = lost + spot.share * (key == fetched and math.min(window, 2 * over) or window + over)
                else
                    lost = lost + spot.share * dead
                end
            end
            if shown == nil then
                shown = x >= x0 and x <= x1 and y >= y0 and y <= y1 and sees(map, x, y, lead.x, lead.y)
            end
            if x < x0 or x > x1 or y < y0 or y > y1 or shown == false then
                stray = brave * (1 + (steps[key] or dx + dy) / far)
            end
            block = math.max(rooms[key] or 0, dx + dy == 1 and 1 / faces or 0)
        elseif head ~= nil then
            local dx, dy = abs(head.x - x), abs(head.y - y)
            if dx > rx or dy > ry or sees(map, x, y, head.x, head.y) == false then
                stray = brave * (1 + (steps[key] or dx + dy) / range)
            end
        end
        for index = 1, #marks do
            local mob = marks[index]
            if abs(mob.x - x) <= rx and abs(mob.y - y) <= ry and sees(map, x, y, mob.x, mob.y) then
                cast = ranged * math.max(0, window - (from[key] or crew.horizon) * pace) / window
                if needle ~= nil then
                    cast = cast * (1 + needle(key))
                end
                break
            end
        end
        local brought = 0
        for index = 1, #drawn do
            brought = brought + drawn[index](x, y, key)
        end
        lost       = brought > 0 and lost * relies or lost
        block      = block + (pocketed and plugs(crew, x, y) and 1 or 0)
        local room = safe == huge and fine - window * space[key] or 0
        return room + fine * (cast + brought * rate - heal * lost / blow - stray - brave * block)
    end, rate
end

function M.follow(crew, me, order)
    if crew.blast ~= nil and crew.blaster == me.name then
        return M.engage(crew, me, order)
    end
    local now   = crew.now
    local body  = crew.members[(crew.raises or {})[me.name]]
    local head  = body or (crew.tasks or {})[me.name] or crew.members[crew.blast ~= nil and crew.blaster or order.lead]
    local reach = order.reach
    if order.aura ~= nil and ((me.buffs[order.aura.spell] or 0) > now or (crew.firing == true and crew.firer == me.name)) then
        reach = order.aura.reach
    end
    if head ~= nil and (head.elsewhere ~= nil or (head.dead == true and body == nil)) then
        head = nil
    end
    local view        = danger.view(crew, me.name)
    local fine, limit = M.holds(crew, view, me, me.x, me.y, now + crew.margin)
    local bent        = order.bereft ~= true and head ~= nil and body == nil and crew.bents[me.name] or { melee = 0, ranged = 0 }
    local power, whole, able, near, apart, gains
    if math.max(bent.melee, bent.ranged) * crew.horizon >= 1 and (tactics.backed(crew, me.name) == false or tactics.mended(crew, me, order) == 0) then
        power, whole, able = tactics.might(crew, me, order)
        near, apart        = shares(crew, me, order)
        apart              = apart > 0 and apart * require("crew.hands").sustain(crew, me, order) or apart
        gains              = reaches(crew, me, order, nil, apart > 0, whole, tolls(crew, me, order, power, able))
    end
    local worth, rate = standing(crew, me, head, order, reach, body ~= nil, gains ~= nil and apart > 0)
    local fight       = nil
    if gains ~= nil then
        local map, cap      = crew.field, crew.horizon * crew.pace
        local worthy        = order.exposed / math.max(tolls(crew, me, order, power, able), 1 / crew.horizon)
        local plain, reward = worth, rewards(crew, gains)
        fight               = { strokes = require("crew.hands").strokes(crew, me, order, whole, near > 0, apart), toll = order.exposed, leave = fine == false, shut = true }
        worth               = function(x, y, weight, vaulted, safe, hits, met, level)
            return raised(plain(x, y, weight, vaulted, math.min(safe, cap), hits), reward(y * map.width + x, level, weight * worthy))
        end
    end
    local exposure = require("crew.hands").jeopardy(crew, me, order)
    if exposure ~= nil then
        local plain, window = worth, crew.horizon * crew.pace
        worth               = function(x, y, weight, ...)
            return raised(-weight * exposure(y * crew.field.width + x) / window, plain(x, y, weight, ...))
        end
    end
    local direction, blows = M.plan(crew, view, me, worth, order.exposed, order, rate, fight)
    me.cornered            = (blows or 0) > 0 and danger.threat(view, me.x, me.y, 2) or nil
    if direction == nil then
        return nil, fine and beside(crew, me.x, me.y) == nil and limit or now + crew.pace
    end
    return direction, now + crew.pace
end

function M.rise(crew, me)
    local raiser = crew.members[crew.rising[me.name] or ""]
    if raiser == nil then
        return nil, nil
    end
    local hands        = require("crew.hands")
    local map, width   = crew.field, crew.field.width
    local window, mend = crew.horizon * crew.pace, hands.mending(raiser, crew.orders[raiser.name])
    local here         = me.y * width + me.x
    local function worth(key, walked)
        local x, y = key % width, key // width
        if raiser ~= me and field.sees(map, raiser.x, raiser.y, x, y) == false then
            return nil
        end
        return window - walked * crew.pace - hands.dooms(crew, { name = me.name, x = x, y = y }, mend, raiser.name) * window
    end
    local best, top = here, worth(here, 0)
    for key, walked in pairs(field.flow(map, me.x, me.y, field.RADIUS, nil, crew.taken)) do
        local score = key ~= here and worth(key, walked) or nil
        if score ~= nil and (top == nil or score > top or (score == top and best ~= here and key < best)) then
            best, top = key, score
        end
    end
    if best == here then
        return nil, nil
    end
    local back        = field.flow(map, best % width, best // width, field.RADIUS, nil, crew.taken)
    local step, least = nil, nil
    for direction = 1, 4 do
        local tx, _, key = walk(map, me.x, me.y, direction)
        local left       = tx ~= nil and crew.taken[key] == nil and back[key] or nil
        if left ~= nil and (least == nil or left < least) then
            step, least = direction, left
        end
    end
    return step, step ~= nil and crew.now + crew.pace or nil
end

function M.boxed(crew, me, order)
    local map  = crew.field
    local pile = order.pile
    if me.dead == true or next(crew.mobs) == nil or map.open[me.y * map.width + me.x] ~= true or (pile ~= nil and pile.x == me.x and pile.y == me.y) then
        return false
    end
    for direction = 1, 4 do
        local tx, ty, key = field.joins(map, me.x, me.y, direction)
        local holder      = tx ~= nil and crew.taken[key] or nil
        if tx ~= nil and (holder == nil or crew.mobs[holder.oid] ~= holder) then
            if map.open[key] == true then
                return false
            end
            for _, exit in ipairs(map.exits) do
                if exit.x == tx and exit.y == ty then
                    return false
                end
            end
        end
    end
    return true
end

function M.run(crew, me, order)
    me.boxed    = nil
    crew.viewed = { at = crew.now }
    if me.stood == nil or me.stood.x ~= me.x or me.stood.y ~= me.y then
        me.stood = { x = me.x, y = me.y, at = crew.now }
    end
    if me.dead == true then
        local direction, wake = M.rise(crew, me)
        return direction, wake, nil
    end
    local pile = order.pile
    local pick = me.dead ~= true and pile ~= nil and pile.x == me.x and pile.y == me.y and pile or nil
    if (me.held or 0) > crew.now then
        return nil, me.held, pick
    end
    if M.boxed(crew, me, order) then
        me.boxed = true
    end
    local shared          = crew.taken
    local view            = nil
    local direction, wake = nil, nil
    crew.solid            = shared
    me.going, me.jammed   = nil, nil
    for _, mode in ipairs(order.modes) do
        view       = M.view(crew, me, shared, mode ~= "follow")
        crew.taken = view
        if mode == "retreat" or mode == "gather" then
            direction, wake = M[mode](crew, me, order)
            if wake ~= nil then
                break
            end
        else
            if mode == "advance" and me.name == crew.lead then
                me.cornered = nil
            end
            direction, wake = M[mode](crew, me, order)
            if mode == "advance" then
                M.aim(crew, me, direction)
            elseif mode == "follow" then
                M.trail(crew, me, order, direction)
            end
            break
        end
    end
    crew.taken = shared
    crew.solid = nil
    view       = M.view(crew, me, shared, false)
    me.want    = nil
    local map  = crew.field
    local here = me.y * map.width + me.x
    if direction ~= nil then
        local tx, _, key = walk(map, me.x, me.y, direction)
        local holder     = tx ~= nil and shared[key] or nil
        if holder ~= nil and crew.members[holder.name] == holder then
            me.want = key
            return nil, crew.now + crew.pace, pick
        end
    elseif view[here] ~= nil and view[here] ~= me then
        local wanter, top = view[here], nil
        local risk        = danger.view(crew, me.name)
        local exposure    = require("crew.hands").jeopardy(crew, me, order)
        for side = 1, 4 do
            local tx, ty, key = walk(map, me.x, me.y, side)
            if tx ~= nil and view[key] == nil and (exposure == nil or exposure(key) - exposure(here) <= crew.pace) then
                local rank = { opening(crew, risk, tx, ty, crew.now), abs(tx - wanter.x) + abs(ty - wanter.y) }
                if top == nil or rank[1] > top[1] or (rank[1] == top[1] and rank[2] > top[2]) then
                    direction, top = side, rank
                end
            end
        end
        wake = direction ~= nil and crew.now + crew.pace or wake
        pcall(function()
            log("debug",
                string.format("[crew:yield] bot=%s at=%.0f,%.0f wanter=%s/%s at=%.0f,%.0f want=%s dir=%s hp=%.0f", me.name, me.x, me.y, tostring(wanter.name), tostring(wanter.oid),
                    wanter.x or -1, wanter.y or -1, tostring(wanter.want), tostring(direction), me.hp))
        end)
    end
    return direction, wake, pick
end

function M.view(crew, me, taken, through)
    local map  = crew.field
    local view = {}
    local function ahead(member)
        return member.name == crew.lead or (me.name ~= crew.lead and member.name < me.name)
    end
    for key, holder in pairs(taken) do
        local member = crew.members[holder.name] == holder and holder or nil
        local loose  = false
        if through and member ~= nil and member ~= me and ahead(member) == false then
            for side = 1, 4 do
                local tx, _, near = walk(map, member.x, member.y, side)
                loose             = loose or (tx ~= nil and taken[near] == nil)
            end
        end
        if loose == false then
            view[key] = holder
        end
    end
    for _, member in pairs(crew.members) do
        if member ~= me and member.want ~= nil and state.present(member) and ahead(member) and (view[member.want] == nil or view[member.want] == me) then
            view[member.want] = member
        end
    end
    return view
end

return M
