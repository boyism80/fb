local castable = require("brain.policies.combat")
local recovery = require("brain.policies.recovery")
local combat   = require("brain.data.combat")
local teleport = require("brain.data.teleport")
local tree     = require("brain.tree")

local M = {}

-- A jump short of mana is drunk for as a spell is: the least dose that makes the mana up is drunk and the jump cast
-- next. Cast only with the mana already there, a rogue whose 필살검무 spends all of it never had the 30 for 비영사천문 when
-- its crew jumped out for servicing, walked into a poet standing in the way out and died among skeletons (online trio
-- 100815).
local function fuel(entry, ctx)
    local mp    = ctx.self.mp or 0
    local short = (entry.mp or 0) - mp
    if short <= 0 or ctx.self.ghost then
        return nil
    end
    for _, dose in ipairs(recovery.doses(ctx, "mp")) do
        if math.min(dose.amount, (ctx.self.max_mp or 0) - mp) >= short then
            return dose.name
        end
    end
    return nil
end

local function jump_of(entry, snap, urgent, leaving)
    local cost = (urgent or leaving or snap.self.ghost) and 1 or
        math.ceil(combat.transfer / ((snap.pace or {}).step or combat.walk))
    return {
        spell  = entry.spell ~= nil and entry.name or nil,
        item   = entry.spell == nil and entry.name or nil,
        via    = entry.via,
        to     = entry.returns and teleport.returns[snap.self.nation] or entry.to,
        inputs = entry.inputs,
        cost   = cost,
        fuel   = entry.spell ~= nil and fuel(entry, snap) or nil,
    }
end

local function learned(name)
    return function(ctx)
        for _, spell in ipairs(ctx.spells or {}) do
            if spell.name == name then
                return true
            end
        end
        return false
    end
end

local function held(name)
    return function(ctx)
        for _, item in ipairs(ctx.bag.items) do
            if item.name == name and item.count > 0 then
                return true
            end
        end
        return false
    end
end

-- A jump only a ghost may take is mine while no crewmate will raise me (raise.wait): taken whenever I was a ghost, a
-- walk to the shrine decided at 0 hp before the death came went on as a ghost, and the 검황 jumped to town by 성황령
-- 0.09s after it fell, the alarm of its death coming too late to stop the walk (online 20261128-113738, 11:42:24).
local function ghost_match(entry)
    return function(ctx, facts)
        return (entry.ghost == true) == ctx.self.ghost and
            (entry.ghost ~= true or facts == nil or require("brain.policies.raise").wait(ctx, facts) == nil)
    end
end

local function enough_mp(entry)
    return function(ctx)
        return (ctx.self.mp or 0) >= (entry.mp or 0) or fuel(entry, ctx) ~= nil
    end
end

local function alive(ctx)
    return ctx.self.ghost == false
end

local function unspent(name)
    return function(ctx)
        return ctx.go.spent[name] == nil
    end
end

-- Out of a ground a jump is taken when it costs less than the walk out, both priced the way a trip is (value.trip):
-- the time at the hunt's worth and the death the mobs that keep up with me may deal meanwhile. The jump is cast
-- among them, takes a map's transfer and then walks from where it lands; the walk out is walked among them, and when
-- they have me stuck it first fights the one of them it breaks out past at least cost. The leap is offered at one
-- step (jump_of) so that a stuck bot two steps from the door still has it, and is priced here at its transfer.
-- Taken first whatever the walk, 비영사천문 set a rogue two steps from its crew's spot down at 862 and the crew walked
-- 70s back to the door, again and again (offline trio3 seed 0, 132s and 201s, runs 081223 and 111300; user 11-18:
-- weigh the two, and a mob I kill alone is a way out).
local function preferred(ctx, jump, option)
    if ctx.go.walk == nil then
        return true
    end
    if ctx.go.leaving ~= true or ctx.go.urgent then
        return option.cost < ctx.go.walk + ctx.go.stuck
    end
    local leap = option.cost - jump.cost + ctx.go.transfer
    if ctx.go.worth <= 0 then
        return leap < ctx.go.walk + ctx.go.stuck
    end
    return ctx.go.priced(leap) + ctx.go.cast < ctx.go.priced(ctx.go.walk) + ctx.go.out
end

local function faster_option(name)
    return function(ctx)
        local best = nil
        for _, option in ipairs(ctx.go.options) do
            local jump = ctx.go.jumps[option.index]
            if (jump.spell == name or jump.item == name) and preferred(ctx, jump, option) and
                (best == nil or option.cost < best.cost) then
                best = option
            end
        end
        if best == nil then
            return nil
        end
        return {
            name = name,
            index = best.index,
            side = best.side,
            dest = best.dest,
            x = best.x,
            y = best.y,
            cost = best
                .cost
        }
    end
end

local entries = {}
local nodes   = {}
for _, spell in ipairs(teleport.spells) do
    local entry = setmetatable({ spell = true }, { __index = spell })
    entry.usable = function(ctx, facts)
        return castable.can_cast(ctx) and learned(spell.name)(ctx) and ghost_match(entry)(ctx, facts) and
            enough_mp(entry)(ctx)
    end
    table.insert(entries, entry)
    table.insert(nodes, tree.when(unspent(spell.name), tree.node(spell.name, faster_option(spell.name))))
end
for _, item in ipairs(teleport.items) do
    local entry = setmetatable({}, { __index = item })
    entry.usable = function(ctx)
        return alive(ctx) and held(item.name)(ctx)
    end
    table.insert(entries, entry)
    table.insert(nodes, tree.when(unspent(item.name), tree.node(item.name, faster_option(item.name))))
end

local choice = tree.pick(nodes, function(_, _, found)
    return -found.cost
end, "go_leap")

local function leaving(snap, facts, destination)
    if destination.leaving then
        return true
    end
    local plan = require("brain.policies.party").plan(snap, facts)
    if plan == nil then
        return false
    end
    local here = false
    local there = false
    local maps = destination.maps or { destination.map }
    local ground = require("brain.policies.ground").named(plan.name)
    local floors = {}
    for _, floor in ipairs(ground ~= nil and ground.floors or plan.floors) do
        floors[floor.map] = true
    end
    for _, floor in ipairs(plan.floors) do
        here = here or floor.map == snap.world.map
    end
    for _, map in ipairs(maps) do
        there = there or floors[map] == true
    end
    if here == false or there then
        return false
    end
    -- Leaving is the way out through the floor the crew came in by. A way that runs on through the ground and out
    -- of its far side is a walk like any other: the shop on map 929 lies past the last floor of its ground, and a
    -- warrior on the first floor, counted as leaving, took 노란비서 to the town, walked back in toward the shop and
    -- took it again, every 4s (offline WA40+PO40 seed 2, 820-845s, run 22:46). The ground is every floor it has, not
    -- only the ones the plan hunts: counted by the planned floor alone, the way on through 남양2 to 남양6 left 남양 at
    -- its first step and was leaving again (brain unit test, a way that runs on through the ground).
    local route = facts.route(maps)
    for _, hop in ipairs(route ~= nil and route.path or {}) do
        if floors[hop.map] and floors[hop.dest] == nil then
            return hop.map == plan.floors[1].map
        end
    end
    return true
end

function M.jumps(snap, urgent, leaving, facts)
    local jumps = {}
    for _, entry in ipairs(entries) do
        if entry.usable(snap, facts) then
            table.insert(jumps, jump_of(entry, snap, urgent, leaving))
        end
    end
    return jumps
end

-- The least a stuck walk costs to break out past one of the mobs beside me that hit: the fight's time at the hunt's
-- worth and the death it may deal. Nothing to break past (walls, characters) leaves the walk no way out.
local function breakout(snap, facts, worth, death)
    local best = { value = math.huge, time = math.huge }
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and castable.hits(mob) and
            math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
            local fight = castable.outcome(snap, facts, mob)
            local value = fight.time / 1000 * worth + fight.p_die * death
            if value < best.value or (worth <= 0 and fight.time < best.time) then
                best = { value = value, time = fight.time }
            end
        end
    end
    return best
end

-- A walk of a few steps is never a trip: a jump lands at its own spot, not the steps closer. Taken for the
-- one step a poet closed in between casts, it cast 비영사천문 twice (online group, 16:22). A walk counted in more steps
-- than a jump takes is one all the same: barred from jumps, every walk to the entrance of a ground went on foot, 136-281
-- steps across 졸본 and its fields that a 비영사천문 might have cut (online trio 100815; user 11-14).
local function trip(snap, destination)
    return destination.steps == nil or
        destination.steps > math.ceil(combat.transfer / ((snap.pace or {}).step or combat.walk))
end

function M.choose(snap, facts, destination, detour)
    detour.leaving = leaving(snap, facts, destination)
    detour.jumps   = trip(snap, destination) and M.jumps(snap, destination.urgent, detour.leaving, facts) or {}
    detour.spent   = detour.spent or {}
    detour.leap    = nil
    detour.side    = nil
    if #detour.jumps == 0 then
        return nil
    end
    local party   = require("brain.policies.party")
    local value   = require("brain.policies.value")
    local step    = (snap.pace or {}).step or combat.walk
    local trapped = party.stalled(snap, (snap.pace or {}).swing or combat.swing)
    local blocked = snap.record.memory.blocked
    -- A walk stuck behind a character since it failed goes round it or not at all, as no fight clears it: weighed
    -- as the step through it, a walk of one step was too short to offer any jump, and a warrior at 243 hp walked
    -- into its rooted crewmate in the door for 20s (brain unit test, dead member shown as a ghost).
    local around  = trapped and type(blocked) == "table" and blocked.map == snap.world.map and
        blocked.detail == "CHARACTER" and blocked.by ~= nil
    if around then
        detour.closed = detour.closed or {}
        table.insert(detour.closed, { map = blocked.map, x = blocked.by.x, y = blocked.by.y })
    end
    local from  = { map = snap.world.map, x = snap.world.x, y = snap.world.y, level = snap.self.level }
    local found = facts.leaps(destination, detour, from)
    if found == nil then
        return nil
    end
    local worth = { value = 0 }
    local death = 0
    if detour.leaving and snap.self.ghost ~= true then
        worth = value.baseline(snap, facts)
        death = party.death(snap, facts, snap, worth)
    end
    local out    = trapped and around == false and breakout(snap, facts, worth.value, death) or { value = 0, time = 0 }
    local ctx    = setmetatable({
        go = {
            spent = detour.spent,
            jumps = detour.jumps,
            options = found.options,
            walk = found.walk,
            leaving = detour.leaving,
            urgent = destination.urgent == true or snap.self.ghost == true,
            transfer = math.ceil(combat.transfer / step),
            worth = worth.value,
            stuck = out.time / step,
            priced = function(steps)
                return steps * step / 1000 * worth.value
            end,
            cast = worth.value > 0 and value.stay(snap, facts, castable.cast(snap), worth) or 0,
            out = worth.value > 0 and found.walk ~= nil and
                value.stay(snap, facts, found.walk * step, worth) + out.value or 0,
        },
    }, { __index = snap })
    local chosen = tree.run(choice, ctx, facts)
    if chosen ~= nil then
        detour.leap = chosen.index
        detour.side = chosen.side
    end
    return chosen
end

return M
