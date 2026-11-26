local data     = require("brain.data.combat")
local teleport = require("brain.data.teleport")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local danger   = require("brain.policies.danger")
local escort   = require("brain.policies.escort")
local ground   = require("brain.policies.ground")
local party    = require("brain.policies.party")
local raise    = require("brain.policies.raise")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")
local survival = require("brain.policies.survival")
local value    = require("brain.policies.value")

local M = {}

local pressed = setmetatable({}, { __mode = "k" })

local function pressing(snap, query)
    if pressed[snap] == nil then
        local found = battle.target(snap, query, function(mob)
            return battle.attacking(snap, mob) and battle.struck(snap, mob)
        end)
        pressed[snap] = found ~= nil and (found.choice.value < 0 or found.choice.survives == false) and found or false
    end
    return pressed[snap] or nil
end

local function teleports(snap)
    local known = {}
    for _, learned in ipairs(snap.spells or {}) do
        known[learned.name] = true
    end
    for _, spell in ipairs(teleport.spells) do
        if known[spell.name] and (spell.ghost == true) == false and (spell.mp or 0) <= (snap.self.mp or 0) and
            spell.via ~= "CARDINAL" then
            return true
        end
    end
    local held = {}
    for _, item in ipairs(snap.bag.items or {}) do
        held[item.name] = true
    end
    for _, item in ipairs(teleport.items) do
        if held[item.name] then
            return true
        end
    end
    return false
end

local function detours(snap, query, plan)
    local back = query.route(teleport.returns[snap.self.nation] or {})
    if back == nil or plan == nil then
        return back ~= nil
    end
    return query.path({ maps = { plan.floors[1].map } }, party.perilous(snap, query), { snap.world.map },
        { map = back.dest, x = back.x, y = back.y, level = snap.self.level }) ~= nil
end

local function hemmed(snap, query)
    local blocked = snap.record.memory.blocked
    if type(blocked) ~= "table" or teleports(snap) == false then
        return nil
    end
    if blocked.walls and blocked.map == snap.world.map and snap.now - blocked.at < combat.cast(snap) + (snap.pace.swing or data.swing) then
        return { name = "walls" }
    end
    local plan = party.plan(snap, query)
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        if floor.map == snap.world.map then
            return nil
        end
    end
    -- Hemmed in is not a jump out for sure (user 11-18): a mob I break out past by killing it alone costs its fight's
    -- time and the death it may deal, and is cleared when that costs less than the jump's cast and transfer among
    -- the mobs beside me; one I jump past by the ambush toward where the walk was going is jumped by the walk.
    local worth = value.baseline(snap, query)
    local death = party.raised_death(snap, query, snap, worth)
    local leap  = (combat.cast(snap) + data.transfer) / 1000 * worth.value +
        value.stay(snap, query, combat.cast(snap), worth)
    local aim   = type(blocked.dest) == "table" and blocked.dest.x ~= nil and blocked.dest or nil
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
            local fight   = combat.outcome(snap, query, mob)
            local through = fight.time / 1000 * worth.value + fight.p_die * death
            local over    = aim ~= nil and battle.vault_toward(snap, query, mob.x, mob.y, aim.x, aim.y) or nil
            if snap.now - blocked.at < fight.time and over == nil and through > leap and detours(snap, query, plan) then
                return mob
            end
        end
    end
    return nil
end

local function lifted(snap)
    local best = snap.self.hp
    local heal = recovery.heal(snap)
    if heal ~= nil and heal.mp <= (snap.self.mp or 0) then
        best = math.max(best, math.min(snap.self.max_hp, snap.self.hp + heal.hp))
    end
    for _, dose in ipairs(recovery.doses(snap, "hp")) do
        best = math.max(best, math.min(snap.self.max_hp, snap.self.hp + dose.amount))
    end
    return best
end

local function incoming(snap)
    local total = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if battle.attacking(snap, mob) and (mob.speed or 0) > 0 then
            total = total + combat.blow(snap, mob) / mob.speed
        end
    end
    return total * combat.cast(snap)
end

local function charged(snap)
    local mp, hp = snap.self.mp or 0, snap.self.hp
    local buffs  = combat.buffs(snap)
    local spells = recovery.spells(snap)
    if buffs.charge ~= nil and spells.charge ~= nil and mp >= spells.charge.mp then
        local paid = buffs.charge.chance * (hp - recovery.charged(snap))
        mp, hp     = math.max(mp, (snap.self.max_mp or 0) * buffs.charge.chance), hp - paid
    end
    for _, dose in ipairs(recovery.doses(snap, "mp")) do
        local after = math.min(snap.self.max_mp or 0, (snap.self.mp or 0) + dose.amount)
        if after > mp then
            mp, hp = after, snap.self.hp
        end
    end
    return mp, hp
end

local function state(snap, hp, mp)
    return setmetatable({ self = setmetatable({ hp = hp, mp = mp }, { __index = snap.self }) }, { __index = snap })
end

local function restored(snap)
    local heal = recovery.heal(snap)
    local hp   = snap.self.hp
    local mp   = snap.self.mp or 0
    while heal ~= nil and heal.hp > 0 and heal.mp > 0 and mp >= heal.mp and hp < snap.self.max_hp do
        hp = math.min(snap.self.max_hp, hp + heal.hp)
        mp = mp - heal.mp
    end
    return hp, mp
end

local function recoverable(snap, query, mob)
    local hp = lifted(snap)
    if hp > snap.self.hp and danger.winnable(state(snap, hp, snap.self.mp or 0), query, mob) then
        return true
    end
    local full, rest = restored(snap)
    if full > hp and danger.winnable(state(snap, full, rest), query, mob) then
        return true
    end
    local mp, left = charged(snap)
    if mp > (snap.self.mp or 0) and danger.winnable(state(snap, left, mp), query, mob) then
        return true
    end
    local after        = state(snap, full, rest)
    local topped, kept = charged(after)
    return topped > rest and danger.winnable(state(snap, kept, topped), query, mob)
end

local function planned(snap, query, mob)
    local plan = party.plan(snap, query)
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        if floor.map == snap.world.map and snap.self.hp > (floor.need or 0) then
            for _, name in ipairs(floor.targets or {}) do
                if name == mob.name then
                    return true
                end
            end
        end
    end
    return false
end

local function passing(snap, query, mob)
    local dest = value.objective(snap, query).dest
    if dest == nil or (mob.speed or 0) <= 0 then
        return false
    end
    for _, map in ipairs(dest.maps or { dest.map }) do
        if map == snap.world.map then
            return false
        end
    end
    local window = 2 * data.sight.x * (snap.pace.step or data.walk)
    return snap.self.hp > battle.burst(snap) + combat.blow(snap, mob) / mob.speed * window
end

function M.adjacent_hitter(snap)
    for _, mob in ipairs(snap.world.mobs or {}) do
        if battle.attacking(snap, mob) then
            return mob
        end
    end
    return nil
end

function M.fleeing_here(snap)
    local fleeing = snap.record.memory.fleeing
    return fleeing ~= nil and snap.now < fleeing.ends and fleeing.map == snap.world.map and fleeing or nil
end

-- A crewmate's flight concerns me when it left the ground I stand on after I entered it. The notice
-- used to expire after a fixed window (ends), so a member busy with a long move or blocked when it
-- arrived never saw it and stayed behind alone (trio rooted, 754s: the leader and the rogue were
-- crossing a portal for 9s while the 4s notice ran out). Comparing the flight time with my own entry
-- time does not depend on when I decide: a later entry means I came in after the flight and it is old.
-- "The same ground" means one hunting bundle lists both floors: the first version compared per-floor
-- rosters, so a member one floor away ignored the flight.
-- A crewmate that fell there counts the same as one that fled: the ground was chosen for the whole group,
-- and a poet left on it stayed alone among the skeletons until it had to flee itself (online group, 14:15).
function M.crew_notice(snap)
    local entry = snap.record.memory.entry
    if entry == nil then
        return nil
    end
    for _, member in ipairs(party.members(snap)) do
        local notice = member.fleeing
        if notice ~= nil and notice.at ~= nil and notice.at > entry.at and
            ground.same_ground(notice.map, snap.world.map) and member.self.ghost == false then
            return notice
        end
        local fallen = member.fallen
        if fallen ~= nil and fallen.at > entry.at and ground.same_ground(fallen.map, snap.world.map) and
            raise.abandoned(snap, member, fallen) then
            return fallen
        end
    end
    return nil
end

function M.can_lift(snap)
    local burst = battle.burst(snap)
    local lift  = lifted(snap)
    local hurt  = incoming(snap)
    return lift - hurt > burst and lift - snap.self.hp > hurt
end

function M.outrun_need(snap, query)
    local need = math.max(ground.need(snap, query), battle.burst(snap))
    local out  = incoming(snap) / combat.cast(snap) * 2 * data.sight.x * (snap.pace.step or data.walk)
    return math.max(need, out)
end

M.recoverable = recoverable
M.planned     = planned
M.passing     = passing
M.hemmed      = hemmed

local function rally(snap, query, mob)
    local flow  = incoming(snap) / combat.cast(snap)
    local range = math.min(data.sight.x, data.sight.y)
    local step  = snap.pace.step or data.walk
    local found = nil
    local best  = math.huge
    for _, member in ipairs(party.members(snap)) do
        local world   = member.world
        local staying = member.heading == nil
        for _, map in ipairs(member.heading or {}) do
            staying = staying or map == snap.world.map
        end
        if member.self.ghost == false and world.map == snap.world.map and world.x ~= nil and staying and
            member.task ~= "ESCAPE" then
            local distance = math.abs(world.x - snap.world.x) + math.abs(world.y - snap.world.y)
            local after    = snap.self.hp - flow * math.max(0, distance - range) * step
            if distance > range and distance < best and after > 0 and
                danger.winnable(state(snap, after // 1 | 0, snap.self.mp or 0), query, mob, escort.crew({ member }, query)) then
                found = { map = world.map, x = world.x, y = world.y, range = range }
                best  = distance
            end
        end
    end
    return found
end

local function regroup(snap, query)
    local plan = #(snap.party or {}) > 0 and party.plan(snap, query) or nil
    if plan == nil or plan.gate == nil or plan.gate == snap.world.map then
        return nil
    end
    return { maps = { plan.gate } }
end

function M.able(snap)
    return snap.self.ghost == false and teleport.returns[snap.self.nation] ~= nil
end

function M.flee(snap, query, mob, cause)
    if data.journal then
        local crew = escort.present(snap, query)
        log("debug",
            string.format(
                "[brain:escape] bot=%s map=%s hp=%s/%s mp=%s cause=%s mob=%s dmg=%s adjacent=%.0f crew=%d party=%d",
                snap.self.name or "", tostring(snap.world.map), tostring(snap.self.hp), tostring(snap.self.max_hp),
                tostring(snap.self.mp), tostring(cause), tostring(mob ~= nil and mob.name),
                tostring(mob ~= nil and mob.damage),
                battle.burst(snap), crew ~= nil and #crew.members or 0, #(snap.party or {})))
    end
    local meet = cause ~= nil and cause ~= "IMMINENT" and cause ~= "HEMMED" and cause ~= "CREW" and cause ~= "DOOMED" and
        rally(snap, query, mob) or nil
    local last = snap.record.memory.fleeing
    local going = M.fleeing_here(snap) ~= nil
    local again = last ~= nil and last.map == snap.world.map and going == false and cause ~= "CREW" and
        (snap.now or 0) - last.ends < survival.respawn(mob)
    return {
        kind = ACTION.MOVE,
        cause = cause ~= nil and (cause .. ":" .. tostring(mob.name)) or nil,
        fleeing = meet == nil and going == false and {
            map = snap.world.map,
            name = mob.name,
            at = snap.now or 0,
            ends = (snap.now or 0) + 2 * data.sight.x * (snap.pace.step or data.walk),
        } or nil,
        proven = meet == nil and ((cause == "FATAL" and
            danger.winnable(score.rested(snap, "REFILL"), query, mob, danger.company(snap, query)) == false) or cause == "HEMMED" or again),
        hemmed = cause == "HEMMED" or again,
        revive = survival.respawn(mob),
        -- A crewmate's flight sends me out to where the group meets, the entrance (party.regrouping), as my own does:
        -- sent to any town of my nation in haste, the crew took 귀환 to towns of their own and walked back from
        -- each, and a crew one step from the door leapt instead of walking out (offline 131343 seed 1).
        dest = meet or (cause ~= "HEMMED" and cause ~= "DOOMED" and regroup(snap, query)) or
            {
                maps = teleport.returns[snap.self.nation],
                urgent = cause == "IMMINENT" or cause == "HEMMED" or cause == "DOOMED" or cause == "CREW" or
                    escort.present(snap, query) == nil
            },
        forget = snap.record.death ~= nil
    }
end

function M.worth(snap, query, mob, chance, cause)
    local blocked = snap.record.memory.blocked
    if cause ~= "HEMMED" and type(blocked) == "table" and blocked.map == snap.world.map and
        snap.now - blocked.at < combat.cast(snap) then
        return -math.huge
    end
    if cause == "CREW" then
        return math.huge
    end
    local worth = value.baseline(snap, query)
    local stay  = chance * party.raised_death(snap, query, snap, worth)
    if cause == "HEMMED" then
        stay = math.max(0, snap.now - (snap.record.memory.blocked.since or snap.now)) / 1000 * worth.value
    end
    local dest = M.flee(snap, query, mob, cause).dest
    local trip = value.trip(snap, query, dest, worth)
    if trip == nil then
        return -math.huge
    end
    local there = 0
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map then
            there = there + 1
        end
    end
    -- A raise I can count on (raise.soonest) turns my death into a short wait on the floor, while my flight takes me
    -- and every crewmate there off it for the way out and the way back, a leap walked back from where it lands (a
    -- fleeing crewmate sends the crew after it, user 11-06; user 11-26: a flight loses the whole time back, so a crew
    -- with a raise to count on stays and is raised where it falls). Priced by the way out alone and for me alone, a
    -- warrior seven in ten to die, that death 26.9M with the raise 1.8s away, took a 4.8s leap at 10.2M against the
    -- 19.5M of staying, and its rogue and two 진선 left after it (offline staged scene profile wrpp seed 7, 18.5s, run
    -- 20261126-152836). A flight off a tile I am walled in on weighs the time lost there, no death, and keeps its
    -- price, as does a stranded member's, priced by its trip's risk.
    if cause ~= "HEMMED" and cause ~= "STRANDED" and raise.soonest(snap, snap) ~= nil then
        local back = trip.time
        if trip.leap then
            local route = query.route(dest.maps)
            back        = route ~= nil and route.cost * (snap.pace.step or data.walk) / 1000 or back
        end
        return stay - (trip.cost + back * worth.value) * (1 + there)
    end
    -- A crewmate that can raise me where I fall and heal me right after turns my death into a short wait on the
    -- ground, while my flight takes the whole crew off it (a fleeing crewmate sends the crew after it, user 11-06):
    -- counted as mine alone, a raised 진인 fled with 50 hp and its warrior and rogue at full hp ran with it (online
    -- 04:59, user 11-18: with a raiser near the crew does not flee unless it lacks the mana to heal the raised).
    local crew = raise.reviver(snap) ~= nil and there or 0
    local cost = (cause == "STRANDED" and trip.risk or trip.cost) * (1 + crew)
    return stay - cost - party.alone(snap, snap, trip.time or 0, worth)
end

return M
