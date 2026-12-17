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

local function beside(crew, x, y)
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - x) + abs(mob.y - y) == 1 then
            return mob
        end
    end
    return nil
end

local function packed(crew, x, y)
    local count = 0
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - x) + abs(mob.y - y) == 1 then
            count = count + 1
        end
    end
    return count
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
                        healer = healer,
                        rate   = plan.steady.hp * tactics.share(crew, healer, plan) / crew.beat,
                        steps  = field.flow(map, healer.x, healer.y, 2 * crew.horizon, nil, shut),
                    }
                end
            end
        end
        local key, comfort, lost = y * map.width + x, math.min(combat.sight.x, combat.sight.y) - combat.adjacent, 0
        for index = 1, #healers do
            local entry          = healers[index]
            local healer         = entry.healer
            local x0, x1, y0, y1 = field.screen(map, healer.x, healer.y)
            local edge           = math.min(x - x0, x1 - x, y - y0, y1 - y)
            local loss           = edge < 0 and 1 or 1 - (math.min(edge, combat.adjacent) / combat.adjacent) ^ 2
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
    if steps == nil or toll == nil or plan == nil or (plan.blow or 0) <= 0 then
        return nil
    end
    local heal = tactics.mend(crew, me)
    local gain = loot.value(crew, pile) - toll * steps * crew.pace
    if heal <= 0 or gain <= 0 then
        return nil
    end
    return { key = pile.y * width + pile.x, blows = gain / (toll * math.ceil(plan.blow / heal) * crew.beat) }
end

function M.plan(crew, view, me, worth, exposed, order)
    local ambush = order ~= nil and order.ambush or nil
    local land   = nil
    local lure   = M.lure(crew, me)
    local judge  = worth
    if lure ~= nil then
        local width = crew.field.width
        judge       = function(x, y, fine)
            return worth(x, y, fine) + (y * width + x == lure.key and lure.blows * fine * exposed or 0)
        end
    end
    local haven = me.haven
    if haven ~= nil and crew.now - haven.at <= 2 * crew.pace then
        local span, plain = crew.field.width + crew.field.height, judge
        judge             = function(x, y, fine)
            return plain(x, y, fine) - fine * (abs(haven.x - x) + abs(haven.y - y)) / span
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
        judge              = function(x, y, fine, vaulted)
            if vaulted then
                return drawn(x, y, fine) - lost(x, y, fine)
            end
            return drawn(x, y, fine)
        end
    end
    local blow                                = (crew.orders[me.name] or {}).blow or 0
    local bound                               = blow > 0 and math.max(0, math.ceil(me.hp / (blow * combat.behind * combat.critical.factor)) - 1) or nil
    local direction, blows, gx, gy, top, leap = engine.plan(view.native, crew.field.terrain, crew.taken, me.x, me.y, crew.now, crew.pace,
        math.floor(math.min(danger.margin(crew, me), crew.margin + crew.pace)), crew.horizon, crew.brave,
        exposed, judge, land, bound, piled(crew, me))
    me.leap                                   = nil
    me.haven                                  = gx ~= nil and { x = gx, y = gy, at = crew.now } or nil
    if leap == true then
        me.leap = { x = me.x, y = me.y, face = direction, at = crew.now }
        return nil, blows, gx, gy, top
    end
    return direction, blows, gx, gy, top
end

local function nearer(crew, view, me, gap, fit)
    local map                = crew.field
    local lying              = piled(crew, me)
    local best, least, laden = nil, gap(me.x, me.y), false
    local open               = false
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        local far         = tx ~= nil and gap(tx, ty) or huge
        if tx ~= nil and (far < least or (best ~= nil and far == least and laden == false and lying[key] == true)) then
            open = true
            if crew.taken[key] == nil and (fit ~= nil and fit(tx, ty) or fit == nil and M.holds(crew, view, me, tx, ty, crew.now + crew.pace)) then
                best, least, laden = direction, far, lying[key] == true
            end
        end
    end
    return best, open
end

function M.toward(crew, view, me, x, y, far)
    local width = crew.field.width
    local key   = y * width + x
    local lane  = me.lane
    if lane == nil or lane.key ~= key or lane.steps[me.y * width + me.x] == nil then
        lane    = { key = key, steps = field.flow(crew.field, x, y, far + 1) }
        me.lane = lane
    end
    return (nearer(crew, view, me, function(tx, ty)
        return lane.steps[ty * width + tx] or huge
    end))
end

function M.seek(crew, view, me, prey, fit)
    local width = crew.field.width
    local chase = me.chase
    local here  = me.y * width + me.x
    local shut  = {}
    local keys  = {}
    for _, member in pairs(crew.members) do
        if member ~= me and state.present(member) and M.pinned(crew, member) then
            local key       = member.y * width + member.x
            shut[key]       = true
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    local stuck = table.concat(keys, ",")
    if chase == nil or chase.oid ~= prey.oid or chase.x ~= prey.x or chase.y ~= prey.y or chase.stuck ~= stuck or (chase.steps[here] == nil and chase.whole ~= true) then
        local steps = field.flow(crew.field, prey.x, prey.y, nil, here, shut)
        chase       = { oid = prey.oid, x = prey.x, y = prey.y, stuck = stuck, steps = steps, whole = steps[here] == nil }
        me.chase    = chase
    end
    return (nearer(crew, view, me, function(x, y)
        return chase.steps[y * width + x] or huge
    end, fit))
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

local function aside(crew, view, me, order)
    local pile = order.pile
    if pile == nil or (pile.x == me.x and pile.y == me.y) then
        return nil
    end
    local trail = me.trail
    if trail == nil or trail.oid ~= pile.oid then
        trail    = { oid = pile.oid, steps = field.flow(crew.field, pile.x, pile.y) }
        me.trail = trail
    end
    local width = crew.field.width
    return (nearer(crew, view, me, function(x, y)
        return trail.steps[y * width + x] or huge
    end))
end

local function tended(crew, me)
    local map, healers = crew.field, {}
    for _, name in ipairs(crew.menders or {}) do
        local healer = crew.members[name]
        if healer ~= me and healer.dead ~= true then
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

local function heeled(crew, me, lead)
    local map  = crew.field
    local heel = me.heel
    if heel == nil or heel.map ~= map or heel.x ~= lead.x or heel.y ~= lead.y then
        heel    = { map = map, x = lead.x, y = lead.y, steps = field.flow(map, lead.x, lead.y) }
        me.heel = heel
    end
    return heel.steps
end

local function drawn(crew, me)
    local map, held = crew.field, {}
    me.drawn        = me.drawn or {}
    for name, member in pairs(crew.members) do
        local order = crew.orders[name]
        if member ~= me and state.present(member) and order ~= nil and order.swings ~= true and M.pinned(crew, member) then
            local reach = order.reach or combat.sight
            local range = math.max(reach.x, reach.y)
            local trail = me.drawn[name]
            if trail == nil or trail.map ~= map or trail.x ~= member.x or trail.y ~= member.y then
                trail          = { map = map, x = member.x, y = member.y, steps = field.flow(map, member.x, member.y, 2 * range) }
                me.drawn[name] = trail
            end
            held[#held + 1] = { member = member, steps = trail.steps, range = range }
        end
    end
    if #held == 0 then
        return function()
            return 0
        end
    end
    return function(x, y, fine)
        local key, pull = y * map.width + x, 0
        for index = 1, #held do
            local entry = held[index]
            local steps = entry.steps[key] or math.max(2 * entry.range + 1, abs(entry.member.x - x) + abs(entry.member.y - y))
            pull        = pull + (steps / entry.range) ^ 2
            if field.sees(map, entry.member.x, entry.member.y, x, y) == false then
                pull = pull + 1
            end
        end
        return -fine * crew.brave * pull
    end
end

function M.approach(crew, view, me)
    local map, taken = crew.field, crew.taken
    local near, shut = {}, {}
    local apart      = crew.now - (me.engaged or 0)
    for _, mob in pairs(crew.mobs) do
        shut[mob.y * map.width + mob.x] = true
        if mob.aims == me.name and apart < (abs(mob.x - me.x) + abs(mob.y - me.y)) * mob.period then
            return nil
        end
        local sides = tactics.hunted(crew, mob) and 4 or 0
        for direction = 1, sides do
            local x, y = mob.x + field.DX[direction], mob.y + field.DY[direction]
            if x >= 0 and y >= 0 and x < map.width and y < map.height then
                near[y * map.width + x] = true
            end
        end
    end
    local lost         = tended(crew, me)
    local safe         = crew.now + crew.pace + crew.margin
    local start        = me.y * map.width + me.x
    local first        = { [start] = 0 }
    local queue, depth = { start }, { 0 }
    local head         = 1
    while head <= #queue do
        local key, level = queue[head], depth[head]
        head             = head + 1
        if key ~= start and near[key] and lost(key % map.width, key // map.width, 1) == 0 then
            local tx, ty = walk(map, me.x, me.y, first[key])
            return danger.at(view, tx, ty) > safe and first[key] or nil
        end
        if level < crew.horizon then
            for direction = 1, 4 do
                local _, _, to = walk(map, key % map.width, key // map.width, direction)
                if to ~= nil and first[to] == nil and taken[to] == nil and shut[to] == nil then
                    first[to]                            = key == start and direction or first[key]
                    queue[#queue + 1], depth[#depth + 1] = to, level + 1
                end
            end
        end
    end
    return nil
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
    if best == nil and waiting == false and anchor == nil then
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
    local best, least = nil, trail.steps[me.y * map.width + me.x]
    if least == nil or map.open[pile.y * map.width + pile.x] ~= true then
        me.barred           = me.barred or {}
        me.barred[pile.oid] = true
        return nil, crew.now + crew.pace
    end
    local view   = next(crew.mobs) ~= nil and danger.view(crew, me.name) or nil
    local stands = order.legs == "engage"
    local fits   = function(x, y, beats)
        return view == nil or ((stands or beside(crew, x, y) == nil) and M.holds(crew, view, me, x, y, crew.now + beats * crew.pace))
    end
    local onward = function(x, y, left)
        if view == nil or left == 0 then
            return true
        end
        for direction = 1, 4 do
            local tx, ty, key = walk(map, x, y, direction)
            if tx ~= nil and crew.taken[key] == nil and (trail.steps[key] or huge) < left and fits(tx, ty, 2) then
                return true
            end
        end
        return false
    end
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (trail.steps[key] or huge) < least and fits(tx, ty, 1) and onward(tx, ty, trail.steps[key]) then
            best, least = direction, trail.steps[key]
        end
    end
    if best == nil then
        best = skirt(crew, me, pile.y * map.width + pile.x)
        if best ~= nil and fits(me.x + field.DX[best], me.y + field.DY[best], 1) == false then
            best = nil
        end
    end
    if best == nil and view ~= nil then
        if (stands or beside(crew, me.x, me.y) == nil) and M.holds(crew, view, me, me.x, me.y, crew.now + crew.margin) then
            return nil, crew.now + crew.pace
        end
        return nil, nil
    end
    return best, crew.now + crew.pace
end

function M.perch(crew, me)
    local perch = me.perch
    if perch == nil then
        return nil, nil
    end
    local now, map = crew.now, crew.field
    local view     = danger.view(crew, me.name)
    if perch.x == me.x and perch.y == me.y then
        local fine, limit = M.holds(crew, view, me, me.x, me.y, now + crew.margin)
        local margin      = danger.margin(crew, me)
        for _, mob in pairs(crew.mobs) do
            if field.beside(mob, me) then
                limit = math.min(limit, math.max(mob.acted + mob.period, now, mob.still or 0) - margin)
            end
        end
        if fine and limit > now then
            return nil, limit
        end
        me.perch = nil
        return nil, nil
    end
    local trail = me.roost
    if trail == nil or trail.key ~= perch.key then
        trail    = { key = perch.key, steps = field.flow(map, perch.x, perch.y, combat.sight.x + combat.sight.y + 1) }
        me.roost = trail
    end
    local best, least = nil, trail.steps[me.y * map.width + me.x]
    if least == nil then
        me.perch = nil
        return nil, nil
    end
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (trail.steps[key] or huge) < least and M.holds(crew, view, me, tx, ty, now + crew.pace) then
            best, least = direction, trail.steps[key]
        end
    end
    if best ~= nil then
        return best, now + crew.pace
    end
    if beside(crew, me.x, me.y) == nil and M.holds(crew, view, me, me.x, me.y, now + crew.margin) then
        return nil, now + crew.pace
    end
    me.perch = nil
    return nil, nil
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
        return M.follow(crew, me, order)
    end
    local count = 0
    for _, member in pairs(crew.members) do
        count = member.elsewhere == nil and count + 1 or count
    end
    local steps       = way.steps
    local best, least = nil, steps[here]
    if least == nil then
        for _, exit in ipairs(map.exits) do
            if exit.x == me.x and exit.y == me.y and exit.dest == crew.bound.map then
                return nil, crew.now + crew.pace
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
        return M.follow(crew, me, order)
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

function M.aim(crew, me, direction)
    local map  = crew.field
    local way  = field.onto(map, crew.bound.map)
    local here = me.y * map.width + me.x
    local at   = here
    if way == nil or way.steps[at] == nil or me.elsewhere ~= nil then
        return
    end
    while way.doors[at] == nil do
        local lower = nil
        for side = 1, 4 do
            local tx, _, key = walk(map, at % map.width, at // map.width, side)
            if tx ~= nil and (way.steps[key] or huge) < (way.steps[lower] or way.steps[at]) then
                lower = key
            end
        end
        if lower == nil then
            return
        end
        at = lower
    end
    me.going = { x = at % map.width, y = at // map.width }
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
    if direction ~= nil or lead == nil or lead == me or lead.elsewhere ~= nil or lead.dead == true or reach == nil then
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
    local frail       = danger.at(view, me.x, me.y) < huge and tactics.stands(crew, me, order, me.hp) == false
    local quarry      = order.bereft ~= true and M.quarry(crew, me, within) or nil
    local dared       = nil
    local bold        = function()
        if dared == nil then
            dared = quarry ~= nil and tactics.finishes(crew, me, order, quarry)
        end
        return dared
    end
    if beside(crew, me.x, me.y) ~= nil then
        me.engaged = now
    end
    if fine == false and limit >= now + crew.margin and bold() then
        local key  = quarry.y * crew.field.width + quarry.x
        local kept = crew.taken[key]
        if kept == quarry then
            crew.taken[key] = nil
        end
        fine            = (M.holds(crew, danger.spared(crew, me.name, quarry), me, me.x, me.y, now + crew.margin))
        crew.taken[key] = kept
    end
    local backed = order.bereft ~= true and tactics.backed(crew, me.name)
    local nimble = order.bereft ~= true
    local sound  = now + (backed and tactics.mended(crew, me, order) or 0)
    if sound > now and danger.at(view, me.x, me.y) < sound then
        local width          = crew.field.width
        local from           = field.flow(crew.field, me.x, me.y, crew.horizon)
        local covered        = tended(crew, me)
        local way            = crew.onward ~= nil and field.onto(crew.field, crew.onward.map) or nil
        local spot, far, top = nil, nil, nil
        for key, apart in pairs(from) do
            local x, y = key % width, key // width
            local due  = danger.at(view, x, y)
            if apart > 0 and crew.taken[key] == nil and due >= sound and due > now + apart * crew.pace then
                local rank  = { -(crew.field.space[key] or 0), covered(x, y, 1), way ~= nil and way.steps[key] or huge, -due, apart, key }
                local ahead = top == nil
                for at = 1, top ~= nil and #rank or 0 do
                    if rank[at] ~= top[at] then
                        ahead = rank[at] < top[at]
                        break
                    end
                end
                if ahead then
                    spot, far, top = key, apart, rank
                end
            end
        end
        if spot ~= nil then
            local lane   = field.flow(crew.field, spot % width, spot // width, far + 1)
            local toward = nearer(crew, view, me, function(x, y)
                return lane[y * width + x] or huge
            end, function(x, y)
                return danger.at(view, x, y) > now + crew.pace
            end)
            if toward ~= nil then
                return toward, now + crew.pace
            end
        end
    end
    if fine == false and limit >= now + crew.margin and backed then
        fine = true
    end
    if fine == false then
        crew.taken = crew.solid or crew.taken
    end
    local blast = crew.blast
    if blast ~= nil and crew.blaster == me.name then
        me.cornered = nil
        if fine == false then
            local direction, blows = M.plan(crew, view, me, drawn(crew, me), 1)
            me.cornered            = (direction == nil or blows > 0) and danger.threat(view, me.x, me.y, 2) or nil
        end
        if blast.fire == true then
            return nil, now + crew.pace
        end
        if M.behind(crew, me) ~= nil then
            return blast.rise, now + crew.pace
        end
        if blast.step == nil and blast.way == nil and blast.held == 0 and crew.goal ~= nil then
            return M.roam(crew, me)
        end
        return blast.step, now + crew.pace
    end
    if fine == false and frail == false and order.brawl == true and blast == nil then
        local covered, width  = tended(crew, me), crew.field.width
        local best, direction = packed(crew, me.x, me.y), nil
        for step = 1, #field.DX do
            local x, y = me.x + field.DX[step], me.y + field.DY[step]
            if field.joins(crew.field, me.x, me.y, step) ~= nil and crew.taken[y * width + x] == nil and covered(x, y, 1) == 0 then
                local count = packed(crew, x, y)
                if count > best then
                    best, direction = count, step
                end
            end
        end
        if direction ~= nil then
            return direction, now + crew.pace
        end
        fine = true
    end
    local room, rooms = nil, {}
    local sides       = {}
    if fine == false and nimble then
        room       = opening(crew, view, me.x, me.y, now)
        local open = false
        for step = 1, #field.DX do
            local tx, ty, key = walk(crew.field, me.x, me.y, step)
            if tx ~= nil and crew.taken[key] == nil then
                rooms[key] = opening(crew, view, tx, ty, now + crew.pace)
                sides[key] = rooms[key]
                open       = open or rooms[key] >= crew.horizon
            end
        end
        if room < crew.horizon or open == false then
            rooms = {}
            fine  = order.strike ~= nil and require("crew.hands").armed(crew, me, order)
        end
    end
    if fine == false and nimble then
        local covered   = tended(crew, me)
        local way       = crew.onward ~= nil and field.onto(crew.field, crew.onward.map) or nil
        local pick, top = nil, nil
        for step = 1, #field.DX do
            local tx, ty, key = walk(crew.field, me.x, me.y, step)
            local due         = tx ~= nil and danger.at(view, tx, ty) or 0
            if sides[key] ~= nil and due > now + crew.pace + crew.margin then
                local rank  = { -sides[key], -(crew.field.space[key] or 0), covered(tx, ty, 1), way ~= nil and way.steps[key] or huge, -due }
                local ahead = top == nil
                for at = 1, top ~= nil and #rank or 0 do
                    if rank[at] ~= top[at] then
                        ahead = rank[at] < top[at]
                        break
                    end
                end
                if ahead then
                    pick, top = step, rank
                end
            end
        end
        if pick ~= nil then
            me.cornered = nil
            return pick, now + crew.pace
        end
    end
    if fine == false then
        local covered = drawn(crew, me)
        local way     = crew.onward ~= nil and field.onto(crew.field, crew.onward.map) or nil
        local width   = crew.field.width
        local worth   = covered
        if me.corpse ~= nil then
            local corpse = me.corpse
            worth        = function(x, y, weight)
                return covered(x, y, weight) - weight * (abs(x - corpse.x) + abs(y - corpse.y)) / (width + crew.field.height)
            end
        elseif way ~= nil then
            worth = function(x, y, weight)
                return covered(x, y, weight) - weight * (way.steps[y * width + x] or 0) / (width * crew.field.height)
            end
        end
        local shut = {}
        for key, count in pairs(rooms) do
            if count < crew.horizon then
                shut[#shut + 1] = key
                crew.taken[key] = me
            end
        end
        local direction, blows, gx, gy, top = M.plan(crew, view, me, worth, 1, order)
        for _, key in ipairs(shut) do
            crew.taken[key] = nil
        end
        me.cornered = (direction == nil or blows > 0) and danger.threat(view, me.x, me.y, 2) or nil
        pcall(function()
            local key  = me.y * width + me.x
            local goal = gx ~= nil and gy * width + gx or nil
            local text = string.format("[crew:kite] bot=%s at=%.0f,%.0f faces=%.0f space=%.0f spare=%.0f dir=%s blows=%s goal=%s,%s/f%s/s%s/t%s/w%s/top%s", me.name, me.x, me.y,
                crew.field.faces[key] or -1,
                crew.field.space[key] or -1, danger.at(view, me.x, me.y) - now, tostring(direction), tostring(blows), tostring(gx), tostring(gy),
                tostring(goal and crew.field.faces[goal]), tostring(goal and crew.field.space[goal]), tostring(goal and math.floor(danger.at(view, gx, gy) - now)),
                tostring(goal and math.floor(worth(gx, gy, 1))), tostring(top and math.floor(top)))
            for step = 1, 4 do
                local tx, ty = me.x + field.DX[step], me.y + field.DY[step]
                local near   = ty * width + tx
                if field.joins(crew.field, me.x, me.y, step) ~= nil then
                    text = text ..
                        string.format(" %.0f:%.0f,%.0f/f%.0f/s%.0f/t%.0f%s", step, tx, ty, crew.field.faces[near] or -1, crew.field.space[near] or -1, danger.at(view, tx, ty) - now,
                            crew.taken[near] ~= nil and "/taken" or "")
                end
            end
            log("debug", text)
        end)
        if direction == nil and beside(crew, me.x, me.y) == nil and order.bereft ~= true then
            pcall(function()
                log("debug", string.format("[crew:approach] bot=%s at=%.0f,%.0f hp=%.0f engaged=%.0f", me.name, me.x, me.y, me.hp, crew.now - (me.engaged or 0)))
            end)
            direction = M.approach(crew, view, me)
        end
        return direction, now + crew.pace
    end
    me.cornered = nil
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
        local from           = field.flow(crew.field, me.x, me.y, crew.brave)
        local spot, far      = nil, nil
        for key, apart in pairs(from) do
            local angle = angles[key]
            if angle ~= nil and angle.hits >= sweep.need and crew.taken[key] == nil and (far == nil or apart < far or (apart == far and key < spot)) and
                covered(key % width, key // width, 1) == 0 then
                spot, far = key, apart
            end
        end
        if spot ~= nil then
            local toward = M.toward(crew, view, me, spot % width, spot // width, far)
            if toward ~= nil then
                return toward, now + crew.pace
            end
        end
    end
    local leap   = hands.leap(crew, me, order)
    local spot   = nil
    local closer = huge
    local lanes  = leap ~= nil and tactics.lanes(crew, me, leap) or {}
    if #lanes > 0 then
        local width = crew.field.width
        local prey  = M.quarry(crew, me, within)
        local goal  = prey ~= nil and prey.y * width + prey.x or nil
        local from  = field.flow(crew.field, me.x, me.y, nil, goal)
        closer      = goal ~= nil and from[goal] or huge
        for _, lane in ipairs(lanes) do
            lane.far = from[lane.y * width + lane.x]
            if lane.far ~= nil and (spot == nil or lane.far < spot.far) and hands.lands(crew, me, order, leap, lane) then
                spot = lane
            end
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
    local prey, gap = M.quarry(crew, me, within)
    if prey == nil and crew.anchor ~= nil then
        return M.roam(crew, me)
    end
    local back = prey == nil and grave(crew) or nil
    if back ~= nil then
        local reach, width = order.reach or combat.sight, crew.field.width
        if abs(back.x - me.x) > reach.x or abs(back.y - me.y) > reach.y or field.sees(crew.field, me.x, me.y, back.x, back.y) == false then
            local toward = nearer(crew, view, me, function(x, y)
                return back.steps[y * width + x] or huge
            end)
            if toward ~= nil then
                return toward, now + crew.pace
            end
        end
    end
    if prey ~= nil and gap > 1 and order.bereft ~= true then
        if spot ~= nil and spot.far < closer then
            local lane = M.toward(crew, view, me, spot.x, spot.y, spot.far)
            if lane ~= nil then
                return lane, now + crew.pace
            end
        end
        local covered = order.brawl == true and frail == false and tended(crew, me) or nil
        local toward  = aside(crew, view, me, order) or M.seek(crew, view, me, prey, covered ~= nil and function(x, y)
            return covered(x, y, 1) == 0
        end or ((prey.aims == nil or prey.aims == me.name) and tactics.dares(crew, me, order, prey) or
            prey.aims ~= nil and prey.aims ~= me.name and math.max(prey.acted + prey.period, prey.still or 0) <= now and bold()) and function(x, y)
            return abs(prey.x - x) + abs(prey.y - y) == 1 or M.holds(crew, view, me, x, y, now + crew.pace)
        end or nil) or M.approach(crew, view, me)
        if toward ~= nil then
            return toward, now + crew.pace
        end
    end
    return nil, limit
end

function M.trailed(crew, me, lead, reach)
    for _, other in pairs(crew.members) do
        if other ~= me and other ~= lead and other.dead ~= true and field.beside(other, me) and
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

local function roomier(crew, me, lead, reach, safe, rooms)
    local map         = crew.field
    local best, least = nil, rooms[me.y * map.width + me.x] or 0
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (rooms[key] or 0) < least and abs(lead.x - tx) <= reach.x and abs(lead.y - ty) <= reach.y and
            abs(lead.x - tx) + abs(lead.y - ty) > 1 and field.sees(map, tx, ty, lead.x, lead.y) and plugs(crew, tx, ty) == false and safe(tx, ty) then
            best, least = direction, rooms[key] or 0
        end
    end
    return best
end

local function closer(crew, me, lead, safe, rooms)
    local map         = crew.field
    local steps       = heeled(crew, me, lead)
    local bound       = 1 - crew.bents[me.name].free
    local best, least = nil, steps[me.y * map.width + me.x] or huge
    local held        = rooms ~= nil and rooms[me.y * map.width + me.x] or 0
    for direction = 1, 4 do
        local tx, ty, key = walk(map, me.x, me.y, direction)
        if tx ~= nil and crew.taken[key] == nil and steps[key] ~= nil and (least - steps[key]) * bound > 0 and abs(lead.x - tx) + abs(lead.y - ty) > 1 and
            (rooms == nil or (rooms[key] or 0) <= held) and plugs(crew, tx, ty) == false and (safe == nil or safe(tx, ty)) then
            best, least = direction, steps[key]
        end
    end
    return best
end

function M.follow(crew, me, order)
    if crew.blast ~= nil and crew.blaster == me.name and order.anchor == nil then
        return M.engage(crew, me, order)
    end
    local now   = crew.now
    local body  = crew.members[(crew.raises or {})[me.name]]
    local head  = body or order.anchor or crew.members[crew.blast ~= nil and crew.blaster or order.lead]
    local lead  = head ~= nil and head.elsewhere == nil and head or nil
    local map   = crew.field
    local reach = order.reach
    local aura  = order.aura ~= nil and ((me.buffs[order.aura.spell] or 0) > now or (crew.firing == true and crew.firer == me.name))
    if aura then
        reach = order.aura.reach
    end
    local alone = lead == nil or (lead.dead == true and body == nil)
    local near  = alone or (abs(lead.x - me.x) <= reach.x and abs(lead.y - me.y) <= reach.y and field.sees(map, me.x, me.y, lead.x, lead.y) and
        abs(lead.x - me.x) + abs(lead.y - me.y) > 1)
    local mate  = alone == false and crew.members[lead.name] == lead
    if next(crew.mobs) == nil then
        if near and (alone or M.trailed(crew, me, lead, reach) == false) then
            local step = mate and closer(crew, me, lead) or nil
            return step, step ~= nil and now + crew.pace or huge
        end
        local best, least = nil, abs(lead.x - me.x) + abs(lead.y - me.y)
        if least <= 1 then
            local risk, top = danger.view(crew, me.name), nil
            for direction = 1, 4 do
                local tx, ty, key = walk(map, me.x, me.y, direction)
                if tx ~= nil and crew.taken[key] == nil and abs(lead.x - tx) + abs(lead.y - ty) > least then
                    local rank = { opening(crew, risk, tx, ty, now), abs(lead.x - tx) + abs(lead.y - ty) }
                    if top == nil or rank[1] > top[1] or (rank[1] == top[1] and rank[2] > top[2]) then
                        best, top = direction, rank
                    end
                end
            end
            return best, now + crew.pace
        end
        local steps = heeled(crew, me, lead)
        least       = steps[me.y * map.width + me.x] or huge
        for direction = 1, 4 do
            local tx, ty, key = walk(map, me.x, me.y, direction)
            if tx ~= nil and crew.taken[key] == nil and (steps[key] or huge) < least and abs(lead.x - tx) + abs(lead.y - ty) > 1 then
                best, least = direction, steps[key]
            end
        end
        return best, now + crew.pace
    end
    local view        = danger.view(crew, me.name)
    local fine, limit = M.holds(crew, view, me, me.x, me.y, now + crew.margin)
    fine              = fine and beside(crew, me.x, me.y) == nil
    local toward      = fine and alone == false and aside(crew, view, me, order) or nil
    if toward ~= nil then
        me.cornered = nil
        return toward, now + crew.pace
    end
    local rooms = mate and lead.name == crew.lead and (crew.rooms or {})[me.name] or {}
    if fine and near and plugs(crew, me.x, me.y) == false then
        me.cornered = nil
        local function safe(x, y)
            return beside(crew, x, y) == nil and danger.at(view, x, y) >= danger.at(view, me.x, me.y) and M.holds(crew, view, me, x, y, now + crew.pace)
        end
        local step = mate and (roomier(crew, me, lead, reach, safe, rooms) or closer(crew, me, lead, safe, rooms)) or nil
        if step ~= nil then
            return step, now + crew.pace
        end
        if M.lure(crew, me) == nil then
            return nil, limit
        end
    end
    local range            = math.max(reach.x, reach.y)
    local steps            = mate and heeled(crew, me, lead) or nil
    local bound            = 1 - crew.bents[me.name].free
    local direction, blows = M.plan(crew, view, me, function(x, y, worth)
        if alone then
            return 0
        end
        if plugs(crew, x, y) then
            return -crew.brave * worth
        end
        local dx, dy = abs(lead.x - x), abs(lead.y - y)
        if dx + dy <= 1 then
            return -(1 + crew.brave * (rooms[y * map.width + x] or 0)) * worth
        end
        if mate == false then
            local kept = dx <= reach.x and dy <= reach.y and field.sees(map, x, y, lead.x, lead.y)
            return kept and 0 or -(crew.brave + dx + dy) * worth
        end
        local far            = steps[y * map.width + x] or map.width + map.height
        local x0, x1, y0, y1 = field.screen(map, x, y)
        local edge           = math.min(lead.x - x0, x1 - lead.x, lead.y - y0, y1 - lead.y)
        if edge < 0 or (aura and (dx > reach.x or dy > reach.y or field.sees(map, x, y, lead.x, lead.y) == false)) then
            return -crew.brave * (2 + (aura and 1 or 0) + (far / range) ^ 2) * worth
        end
        return -(math.min(far, range) / (range + 1) + crew.brave * (bound * (1 - (math.min(edge, combat.adjacent) / combat.adjacent) ^ 2) + (rooms[y * map.width + x] or 0))) * worth
    end, order.exposed, order)
    me.cornered            = (blows or 0) > 0 and danger.threat(view, me.x, me.y, 2) or nil
    if direction == nil then
        return nil, fine and limit or now + crew.pace
    end
    return direction, now + crew.pace
end

function M.range(crew, me, order)
    local prey = M.quarry(crew, me)
    if prey == nil or (crew.blast ~= nil and crew.blaster == me.name) then
        return M.engage(crew, me, order)
    end
    return M.follow(crew, me, { anchor = prey, reach = order.reach, exposed = order.exposed, pile = order.pile })
end

function M.rise(crew, me)
    local raiser = crew.members[crew.rising[me.name] or ""]
    if raiser == nil then
        return nil, nil
    end
    local hands = require("crew.hands")
    local map   = crew.field
    local mend  = hands.mending(raiser, crew.orders[raiser.name])
    local function ready(x, y)
        return (raiser == me or field.sees(map, raiser.x, raiser.y, x, y)) and hands.doomed(crew, { name = me.name, x = x, y = y }, mend, raiser.name) == false
    end
    if ready(me.x, me.y) then
        return nil, nil
    end
    local here         = me.y * map.width + me.x
    local first, depth = { [here] = 0 }, { [here] = 0 }
    local queue, head  = { here }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        if at ~= here and ready(at % map.width, at // map.width) then
            return first[at], crew.now + crew.pace
        end
        for direction = 1, 4 do
            local tx, _, key = walk(map, at % map.width, at // map.width, direction)
            if tx ~= nil and first[key] == nil and crew.taken[key] == nil and depth[at] < field.RADIUS then
                first[key], depth[key] = at == here and direction or first[at], depth[at] + 1
                queue[#queue + 1]      = key
            end
        end
    end
    return nil, nil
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

function M.breakout(crew, me, order)
    local ambush = order.ambush
    if ambush == nil or me.mp < ambush.mp or (me.ready[ambush.spell] or 0) > crew.now then
        me.breakout = nil
        return huge
    end
    local map, goal = crew.field, me.breakout
    if goal ~= nil and (goal.map ~= map or crew.taken[goal.y * map.width + goal.x] ~= nil) then
        goal = nil
    end
    local covered = drawn(crew, me)
    local worth   = covered
    if goal ~= nil then
        worth = function(x, y, weight)
            return covered(x, y, weight) - weight * (abs(x - goal.x) + abs(y - goal.y)) / (map.width + map.height)
        end
    end
    local _, _, gx, gy = M.plan(crew, danger.view(crew, me.name), me, worth, 1, order)
    if me.leap == nil then
        me.breakout = nil
        return huge
    end
    me.breakout = goal or { map = map, x = gx, y = gy }
    return crew.now + crew.pace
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
        me.boxed   = true
        me.want    = nil
        me.engaged = beside(crew, me.x, me.y) ~= nil and crew.now or me.engaged
        return nil, M.breakout(crew, me, order), nil
    end
    me.breakout           = nil
    local shared          = crew.taken
    local view            = nil
    local direction, wake = nil, nil
    crew.solid            = shared
    me.going, me.jammed   = nil, nil
    for _, mode in ipairs(order.modes) do
        view       = M.view(crew, me, shared, mode ~= "follow")
        crew.taken = view
        if mode == "retreat" or mode == "gather" or mode == "perch" then
            direction, wake = M[mode](crew, me, order)
            if wake ~= nil then
                break
            end
        else
            if mode == "advance" and order.swings then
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
        for side = 1, 4 do
            local tx, ty, key = walk(map, me.x, me.y, side)
            if tx ~= nil and view[key] == nil then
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
