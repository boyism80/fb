local data     = require("brain.data.combat")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local escort   = require("brain.policies.escort")
local ground   = require("brain.policies.ground")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local thirst   = require("brain.policies.thirst")
local aid      = require("brain.tasks.aid")
local field    = require("brain.tasks.field")
local gather   = require("brain.tasks.gather")

local function position(snap, floors)
    for index, floor in ipairs(floors) do
        if floor.map == snap.world.map then
            return index
        end
    end
    return nil
end

local function occupy(snap, plan)
    local floor = plan.floors[position(snap, plan.floors)]
    return {
        map = floor.map,
        rate = floor.kills,
        load = (floor.kills or 0) / (#(snap.party or {}) + 1),
        exp = floor.rate,
        deaths = floor.deaths,
        margin = floor.margin,
        wear = floor.wear,
        extra = floor.crowd,
        name = plan.name,
        crew = #(snap.party or {})
    }
end

local function occupied(propose)
    return function(snap, facts)
        local action = propose(snap, facts)
        if action ~= nil then
            action.occupy = occupy(snap, party.plan(snap, facts))
        end
        return action
    end
end

local function stride(snap, x, y, range)
    return math.max(range, math.abs(x - snap.world.x) + math.abs(y - snap.world.y) - escort.leg())
end

-- A prey I must walk round a wall for is walked to the whole way round, not to the tiles nearest it in a straight
-- line: those stood by the wall, the swing found no way and the next walk went round anyway (offline profile pair
-- rooted striker seed 1, 34-45s, run 13:15).
local function close_on(snap, found)
    local range = stride(snap, found.mob.x, found.mob.y, 1)
    local round = found.steps ~= nil and found.distance ~= nil and found.steps > found.distance - 1
    if found.choice.approach and found.via == nil and (round or range > 1) then
        return {
            kind = ACTION.MOVE,
            dest = { map = snap.world.map, x = found.mob.x, y = found.mob.y, range = round and 1 or range, mob = found.mob.oid }
        }
    end
    return battle.propose(found)
end

-- A crewmate walled in is freed by striking the mobs on it: nobody struck the foxes round a poet on 흉가 91
-- that were no prey of the floor, and the group waited for good (offline RO+PO 흉가 seed 2, 300s). The strike
-- is worth what any strike is (below): freeing its warrior, a poet cast 화염주 that a heal was worth more than
-- (online team, 20:26 and 21:00).
local function free_member(snap, facts)
    for _, member in ipairs(party.members(snap)) do
        local world = member.world
        if (member.pinned or member.walled) and member.self.ghost == false and world.map == snap.world.map and
            world.x ~= nil then
            local found = battle.target(snap, facts, function(mob)
                return math.abs(mob.x - world.x) + math.abs(mob.y - world.y) <= 1 and combat.hits(mob) and
                    field.castable(snap, facts, mob)
            end)
            if found ~= nil and aid.net(snap, facts, found) >= 0 then
                return battle.propose(found)
            end
        end
    end
    return nil
end

-- A mob beside the corpse of a crewmate that is to be raised goes for the one that stands up there while none of us
-- has struck it, and is on the one that struck it once one has (the server's mob takes the strongest of its attackers,
-- and the nearest it sees only with none; raise.coming). So it is struck before the raise: left unstruck, two 진선 two
-- tiles from their 검성's corpse cast 지진 at the same two 흉노 of 13 for 271s, the raise held all that time for the
-- others beside the corpse, until the 검성 left by 성황령 (online 20261128-225252, 22:57:17-23:01:48).
local function claim(snap, facts)
    local raise = require("brain.policies.raise")
    for _, member in ipairs(party.members(snap)) do
        local world = member.world
        if member.self.ghost and world.map == snap.world.map and world.x ~= nil and raise.soonest(snap, member) ~= nil then
            local found = battle.target(snap, facts, function(mob)
                if math.abs(mob.x - world.x) + math.abs(mob.y - world.y) > 1 or combat.hits(mob) == false or
                    field.castable(snap, facts, mob) == false then
                    return false
                end
                local chaser = party.chaser(snap, mob, snap.world, member.self.name)
                return chaser == nil or ((chaser.dealt[tostring(mob.oid)] or {}).damage or 0) <= 0
            end)
            if found ~= nil then
                return battle.propose(found)
            end
        end
    end
    return nil
end

local function aim(snap, facts)
    local plan  = party.plan(snap, facts)
    local found = field.target(snap, facts, plan.floors[position(snap, plan.floors)].targets)
    return found ~= nil and { prey = found, net = aid.net(snap, facts, found) } or nil
end

local function pays(snap)
    return (snap.given.net < 0) == false
end

local function close(snap)
    return close_on(snap, snap.given.prey)
end

local function several(snap, facts)
    return #party.plan(snap, facts).floors > 1
end

local function left_floors(snap, leg)
    local left = {}
    for map, at in pairs(leg ~= nil and leg.left or {}) do
        left[map] = at
    end
    left[snap.world.map] = snap.now
    return left
end

local function regrown(snap, floor)
    local leg = snap.record.memory.leg
    return leg == nil or leg.left == nil or leg.left[floor.map] == nil
end

local function other_floor_ready(snap, facts)
    local plan = party.plan(snap, facts)
    for _, floor in ipairs(plan.floors) do
        if floor.map ~= snap.world.map and regrown(snap, floor) then
            return true
        end
    end
    return false
end

local function onward_floor(snap, facts)
    local plan = party.plan(snap, facts)
    local nxt  = plan.floors[position(snap, plan.floors) % #plan.floors + 1]
    local leg  = snap.record.memory.leg
    for offset = 1, #plan.floors do
        local floor = plan.floors[(position(snap, plan.floors) + offset - 1) % #plan.floors + 1]
        if floor.map ~= snap.world.map and regrown(snap, floor) then
            nxt = floor
            break
        end
    end
    if leg ~= nil and leg.name == plan.name and leg.map ~= snap.world.map then
        for _, entry in ipairs(plan.floors) do
            if entry.map == leg.map then
                nxt = entry
            end
        end
    end
    return nxt
end

local function legged(propose)
    return function(snap, facts)
        local plan   = party.plan(snap, facts)
        local action = propose(snap, facts)
        action.leg   = {
            name = plan.name,
            map = onward_floor(snap, facts).map,
            left = left_floors(snap, snap.record.memory.leg)
        }
        return action
    end
end

local function onward_maps(snap, facts)
    return { onward_floor(snap, facts).map }
end

local function nearest(snap, list)
    local range = math.min(data.sight.x, data.sight.y)
    local found = nil
    local best  = nil
    for _, entry in ipairs(list) do
        local cost = math.abs(entry.x - snap.world.x) + math.abs(entry.y - snap.world.y)
        if cost > range and (best == nil or cost < best) then
            found = entry
            best  = cost
        end
    end
    return found
end

local function roam_to(snap, spot)
    return {
        kind = ACTION.MOVE,
        dest = {
            map = snap.world.map,
            x = spot.x,
            y = spot.y,
            range = math.min(data.sight.x, data.sight.y),
            steps = escort.leg()
        },
    }
end

local function waypoints(snap, facts)
    local plan   = party.plan(snap, facts)
    local width  = 2 * data.sight.x + 1
    local height = 2 * data.sight.y + 1
    local found  = {}
    local known  = {}
    for _, area in ipairs(facts.spawns(snap.world.map, plan.floors[position(snap, plan.floors)].targets) or {}) do
        for y = area.top + data.sight.y, area.bottom + data.sight.y, height do
            for x = area.left + data.sight.x, area.right + data.sight.x, width do
                local spot = { x = math.min(x, area.right), y = math.min(y, area.bottom) }
                spot.key   = spot.x .. "," .. spot.y
                if known[spot.key] == nil then
                    known[spot.key] = true
                    table.insert(found, spot)
                end
            end
        end
    end
    return found
end

local function unseen(snap, facts)
    local roam  = snap.record.memory.roam
    local keys  = roam ~= nil and roam.map == snap.world.map and roam.keys or {}
    local list  = {}
    local goals = {}
    for _, spot in ipairs(waypoints(snap, facts)) do
        if keys[spot.key] == nil then
            table.insert(list, spot)
            table.insert(goals, { x = spot.x, y = spot.y, range = math.min(data.sight.x, data.sight.y) })
        end
    end
    local paths = #goals > 0 and facts.steps ~= nil and facts.steps(snap.world.map, snap.world.x, snap.world.y, goals) or
        {}
    local open  = {}
    for index, spot in ipairs(list) do
        if paths[index] ~= false then
            table.insert(open, spot)
        end
    end
    return open
end

local function spawn_area(snap, facts)
    local list    = unseen(snap, facts)
    local viewed  = {}
    local best    = nil
    local closest = nil
    for _, spot in ipairs(list) do
        local dx = math.abs(spot.x - snap.world.x)
        local dy = math.abs(spot.y - snap.world.y)
        if dx <= data.sight.x and dy <= data.sight.y then
            table.insert(viewed, spot.key)
        elseif closest == nil or dx + dy < closest then
            best    = spot
            closest = dx + dy
        end
    end
    if best == nil then
        return #viewed > 0 and { kind = ACTION.HOLD, viewed = viewed } or nil
    end
    local action  = roam_to(snap, best)
    action.viewed = viewed
    return action
end

local function searching(propose)
    return function(snap, facts)
        local action = propose(snap, facts)
        if action ~= nil then
            action.searching = true
        end
        return action
    end
end

-- How long the search of this floor has left: its mobs spread at its density, swept a sight wide at a walk, from when
-- the search began here (now if it begins with this decision).
local function sweep_left(snap, facts)
    local plan  = party.plan(snap, facts)
    local floor = plan.floors[position(snap, plan.floors)]
    if (floor.density or 0) <= 0 or (floor.mobs or 0) <= 0 then
        return nil
    end
    local search = snap.record.memory.search
    local from   = search ~= nil and search.map == snap.world.map and search.from or snap.now
    local swath  = 2 * data.sight.y + 1
    return from + floor.mobs / floor.density / swath * (snap.pace.step or data.walk) - snap.now
end

local function lap_finished(snap, facts)
    local search = snap.record.memory.search
    if search == nil or search.map ~= snap.world.map or other_floor_ready(snap, facts) then
        return false
    end
    local left = sweep_left(snap, facts)
    return left ~= nil and (#unseen(snap, facts) == 0 or left <= 0)
end

local function finish_lap(snap, facts)
    local plan = party.plan(snap, facts)
    local maps = {}
    for _, floor in ipairs(plan.floors) do
        table.insert(maps, floor.map)
    end
    return { kind = ACTION.HOLD, revisit = 1, lap_done = { name = plan.name, maps = maps } }
end

local function seen_prey(snap, facts)
    local plan   = party.plan(snap, facts)
    local wanted = {}
    for _, name in ipairs(plan.floors[position(snap, plan.floors)].targets) do
        wanted[name] = true
    end
    local list = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and wanted[mob.name] ~= nil then
            table.insert(list, mob)
        end
    end
    local spot = nearest(snap, list)
    return spot ~= nil and roam_to(snap, spot) or nil
end

-- A floor with nothing on it sends nothing to decide on, so the hold looks again when its search is over (lap_finished):
-- held without that, a mage on the empty last floor of 천상계제이계 decided again only as its buffs ran out, every three
-- minutes, and stood there for six (online 20261118-183846). A search already over waits for what comes, as before.
local function idle(snap, facts)
    local left = sweep_left(snap, facts)
    return { kind = ACTION.HOLD, revisit = left ~= nil and left > 0 and left or nil }
end

-- On a floor the bar is charged back while no blow after the charge could end me (recovery.exposed), whenever its mana
-- comes cheaper than what a point of it is worth, spent on a strike or on the heals it turns into a crewmate's (as a
-- cure weighs it, restore), before I walk on with the crew: the walk waits a cast, and the crew
-- waits for a healer resting (party.gathered). Left to the empty bar's charge after the hunt (restore.recuperate), three
-- 진선 at 1-2% of their bars walked 18s behind their 검황 to the next floor with no mob about, came onto fourteen 흉노
-- where a charge would have ended them, and two died (online 20261121-021747, 02:26:14-02:26:48; user 11-21: a 공력증강
-- can be cast at any time).
local function recharge(snap, facts)
    local value = require("brain.policies.value")
    local mana  = math.max(value.spend(snap, facts, nil), value.held(snap, facts, nil))
    if thirst.price(snap, facts) >= mana then
        return nil
    end
    return { kind = ACTION.CAST, slot = recovery.spells(snap).charge.slot }
end

local function recharges(snap, facts)
    return recharge(snap, facts) ~= nil
end

local function walks(_snap, _facts, found)
    return found.action == nil or found.action.kind ~= ACTION.HOLD
end

local function stands(_snap, _facts, found)
    local action   = found.action
    local maneuver = action ~= nil and action.kind == ACTION.ATTACK and action.maneuver or nil
    return maneuver ~= nil and (maneuver.steps or 0) == 0
end

-- Servicing is decided for the whole group (decide.lap): a member still on a hunting floor first walks
-- out to the entrance, then services on its own outside. Staying on the floor kept it hunting alone
-- while the others serviced (WA+PO 세작, 656s).
-- A crewmate still fighting on this floor is not left behind: the group leaves once its fight is over
-- (walking out first split the group on the floor, RO+PO and WA+PO, 610-660s).
local function servicing_on_floor(snap, facts)
    local servicing = snap.record.memory.servicing
    if gather.grouped(snap) == false or servicing == nil or servicing.leave ~= true or
        ground.floor_at(snap.world.map) == nil or party.returned(snap, facts) then
        return false
    end
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and party.held(member) then
            return false
        end
    end
    return true
end

local function head_out(snap, facts)
    local plan = party.plan(snap, facts)
    if plan == nil then
        return nil
    end
    return { kind = ACTION.MOVE, dest = { maps = { party.entry_gate(snap, facts, plan) } } }
end

return {
    occupied = occupied,
    free_member = free_member,
    claim = claim,
    aim = aim,
    pays = pays,
    close = close,
    several = several,
    other_floor_ready = other_floor_ready,
    legged = legged,
    onward_maps = onward_maps,
    spawn_area = spawn_area,
    searching = searching,
    lap_finished = lap_finished,
    finish_lap = finish_lap,
    seen_prey = seen_prey,
    idle = idle,
    recharge = recharge,
    recharges = recharges,
    walks = walks,
    stands = stands,
    servicing_on_floor = servicing_on_floor,
    head_out = head_out,
}
