local data     = require("brain.data.combat")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")
local value    = require("brain.policies.value")
local tree     = require("brain.tree")
local rest     = require("brain.tasks.rest")

local M = {}

-- Where the crew stands before it goes on to its next floor it gathers and its healers make it ready, as at the
-- entrance of its ground: the one that leads it over waits there while a healer among us fills its own bar up to what
-- it is topped up to at the gate, and the hp of those of us it heals that a heal of its is at least half spent on
-- (user 11-25: going on to the next floor is as coming in, the vanguard first and ready for the floor). Gathered by
-- where its healers stood and what they did alone, a 검성 at 54% of its hp crossed to 흉노족5-4 with its two 진선 at
-- 0% and 2% of their mana, 18 mobs in sight where it landed, and was dead seven seconds on (online 20261124-194600,
-- 19:50:07-14).
-- Only the healers fill there, and only with their heals: with every bot filling its own bar and hp as at the gate,
-- two 현인 came onto their next floor 52s later, at 221s for 169s, casting cures that changed nothing and reaching for
-- doses they did not carry (offline profile mm sky seed 8, runs 20261124-210446 and 20261125-031605).
-- The healers are filled there as the others are, by one another and by themselves. Left as its 공력증강 at the exit
-- had left it, a 진선 came onto 흉노족5-3 at 74% of its hp among seven 흉노 and cured itself for 2.4s before it healed
-- its 검성 at 25%, and the 검성 fled 6s after it landed (online 20261125-072706, 07:34:22-32).

local function lead_of(snap, query)
    if #party.members(snap) == 0 then
        return snap
    end
    local name = party.vanguard_name(snap, query) or snap.leader
    if name == snap.self.name then
        return snap
    end
    for _, member in ipairs(party.members(snap)) do
        if member.self.name == name then
            return member
        end
    end
    return nil
end

local function exit_to(snap, query, map)
    local route = query.route ~= nil and query.route({ map }) or nil
    local exit  = route ~= nil and route.path ~= nil and route.path[1] or nil
    return exit ~= nil and exit.x ~= nil and exit or nil
end

-- The floor the one that leads us is about to cross to: mine by the leg I set off on (hunt next_floor), that of a
-- crewmate by the leg it posts, told from where I see it stand, as its post is as old as its last decision.
local function bound(snap, query, lead)
    local plan = party.plan(snap, query)
    local map  = nil
    if plan == nil then
        return nil
    elseif lead == snap then
        local leg = snap.record.memory.leg
        map       = leg ~= nil and leg.name == plan.name and leg.map or nil
    elseif lead.self.ghost == false and lead.world.map == snap.world.map then
        map = lead.leg
    end
    local here, there = false, false
    for _, floor in ipairs(plan.floors) do
        here  = here or floor.map == snap.world.map
        there = there or floor.map == map
    end
    return here and there and map ~= snap.world.map and map or nil
end

local stages  = setmetatable({}, { __mode = "k" })
local settled = {}

function M.staged(snap, query)
    if stages[snap] == nil then
        local found = false
        local lead  = snap.self.ghost == false and snap.world.x ~= nil and lead_of(snap, query) or nil
        local map   = lead ~= nil and bound(snap, query, lead) or nil
        local exit  = map ~= nil and exit_to(snap, query, map) or nil
        if exit ~= nil and lead == snap then
            found = party.walk(snap, query, snap, exit) <= data.adjacent
        elseif exit ~= nil then
            local seen = query.ally ~= nil and query.ally(lead.self.name) or nil
            local spot = seen ~= nil and seen.x ~= nil and seen or lead.world
            if spot.x ~= nil then
                local stood = { self = lead.self, world = { map = snap.world.map, x = spot.x, y = spot.y } }
                found       = party.walk(snap, query, stood, exit) <= data.adjacent and
                    party.walk(snap, query, snap, spot) <= 2 * data.adjacent
            end
        end
        stages[snap] = found
        if found == false then
            settled[snap.self.name] = nil
        end
    end
    return stages[snap]
end

-- The healers among us are short of mana there while what they hold heals less than the whole bar of the one that
-- leads us over (score.capability hps.stock), and then each of them under what it tops its bar up to at the entrance
-- (rest.gate_mana) fills it, while it has the mana of its 공력증강 or a dose to drink for it: one that cannot cast it
-- is as ready as it gets. Held each to the bar of the gate whatever the others held, three 진인 cast seven of their
-- heals that cost half a bar and more in 23s, each sending its caster to a 공력증강 and that one to the next heal, and
-- their 검황 stood 29s at the exit (offline profile wppp seed 6, 401-430s, run 20261125-034943).
local function short(crew, lead, query)
    local stock = 0
    for _, member in ipairs(crew) do
        if score.healer(member, query) then
            stock = stock + score.capability(member, query).hps.stock
        end
    end
    return stock < (lead.self.max_hp or 0)
end

local function thirsty(who, crew, lead, query)
    local charge = recovery.spells(who).charge
    local mp     = who.self.mp or 0
    return charge ~= nil and score.healer(who, query) and mp < rest.gate_mana(who) and
        (mp >= charge.mp or #recovery.doses(who, "mp") > 0) and short(crew, lead, query)
end

local function slots_of(who)
    local slots = {}
    for _, learned in ipairs(who.spells or {}) do
        slots[learned.name] = learned.slot
    end
    return slots
end

-- The heals a healer among us may fill one of us with there: those it can cast now on that one, at least half of
-- which is taken (recovery.useful, as a bot tops itself up at the entrance, rest toppable). A heal is half taken of the
-- strongest of them only, so the bar is not chased to its last point with ever smaller ones: counted each for itself,
-- the 30,000 hp 봉황의기원 of a 진선 is followed by the five smaller heals it knows, down to 200 hp, for the last
-- hundredth of a 검성 (data spells).
local function fills(healer, who)
    local deficit = (who.self.max_hp or 0) - (who.self.hp or 0)
    local slots   = slots_of(healer)
    local found   = {}
    local most    = 0
    for _, heal in ipairs(deficit > 0 and combat.options(healer, {}).heal or {}) do
        if slots[heal.name] ~= nil and (healer == who or heal.others) and heal.hp > 0 and
            heal.hp <= (who.self.max_hp or 0) and heal.mp <= (healer.self.mp or 0) and
            combat.ready(healer, heal.name) then
            table.insert(found, { slot = slots[heal.name], name = heal.name, mp = heal.mp, hp = heal.hp })
            most = math.max(most, heal.hp)
        end
    end
    return most > 0 and recovery.useful(most, deficit, who.self.max_hp) >= 0 and found or {}
end

local crews = setmetatable({}, { __mode = "k" })

-- Those of us that cross together: me and every living crewmate on my map as near me as the leader counts one
-- gathered (party.gathered).
local function crew_of(snap, query)
    if crews[snap] == nil then
        local found = { snap }
        for _, member in ipairs(party.members(snap)) do
            if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil and
                party.walk(snap, query, member, snap.world) <= 2 * data.adjacent then
                table.insert(found, member)
            end
        end
        crews[snap] = found
    end
    return crews[snap]
end

-- Whether hp of who is still to be brought back there by a healer among us (score.healer): counted by any heal a bot
-- knows for another, a 검성 with its 50 hp 대지의기원 was one, and was to fill its own 644,000 hp short with a 200 hp
-- 하늘의기원 (brain unit probe, 11-25).
local function hurt(who, crew, query)
    for _, healer in ipairs(crew) do
        if score.healer(healer, query) and #fills(healer, who) > 0 then
            return true
        end
    end
    return false
end

-- The one that leads us over goes once no healer among us there has anything left to fill, and has had none for a
-- cast of theirs: what I know of a crewmate is what it posted at its last decision, so the heal that has just filled me
-- is not yet in the mana its caster posts. Gone the moment it was full, a 검황 that a 백호의희원'첨 had filled 0.12s
-- before crossed on the post made before that heal, with its three 진인 at 5,650, 92,462 and under 4,525 mana
-- (offline profile wppp seed 6, 419.88-420.00s, run 20261125-040400).
function M.ready(snap, query)
    local crew = crew_of(snap, query)
    local name = snap.self.name
    local cast = 0
    for _, who in ipairs(crew) do
        if thirsty(who, crew, snap, query) or hurt(who, crew, query) then
            settled[name] = nil
            return false
        end
        if who ~= snap and score.healer(who, query) then
            cast = math.max(cast, combat.cast(who))
        end
    end
    local seen = settled[name]
    if seen == nil or seen.map ~= snap.world.map then
        seen          = { map = snap.world.map, at = snap.now }
        settled[name] = seen
    end
    local left = seen.at + cast - snap.now
    if left > 0 then
        tree.postpone(snap, left)
        return false
    end
    return true
end

-- From floor to floor of a ground the crew goes on as it comes in from outside, all together and ready (muster; user
-- 11-25). Waited for by where its healers stood alone, a striker left behind following on its own, a 검성 crossed at
-- 54% of its hp with its two 진선 at 0% and 2% of their mana and died on the floor it came onto (online
-- 20261124-194600, 19:50:07-14). Waiting for one and all at each exit once cost a 검황 among five 진선 27% of its time
-- on the floor (online 20261120-205544).
function M.gathered(snap, query, maps, spot, hunting)
    return party.gathered(snap, query, party.members(snap), maps, spot, hunting) and
        (hunting ~= true or M.ready(snap, query))
end

function M.forget()
    settled = {}
end

function M.thirsts(snap, query)
    local lead = M.staged(snap, query) and lead_of(snap, query) or nil
    return lead ~= nil and thirsty(snap, crew_of(snap, query), lead, query)
end

function M.dry(snap)
    return (snap.self.mp or 0) < recovery.spells(snap).charge.mp
end

function M.sip(snap)
    local short = recovery.spells(snap).charge.mp - (snap.self.mp or 0)
    return { kind = ACTION.USE, item = rest.dose(recovery.doses(snap, "mp"), short) }
end

-- My heal there goes to the one of us that lacks the most hp, the heal that brings a point of it back for the least
-- of my cast's time and the mana it spends (value.baseline, value.spend).
function M.heal(snap, query)
    if M.staged(snap, query) == false or score.healer(snap, query) == false then
        return nil
    end
    local crew                = crew_of(snap, query)
    local found, target, most = {}, nil, 0
    for _, who in ipairs(crew) do
        local ally  = who ~= snap and query.ally ~= nil and query.ally(who.self.name) or nil
        local lacks = (who.self.max_hp or 0) - (who.self.hp or 0)
        if (who == snap or (ally ~= nil and ally.oid ~= nil)) and lacks > most and #fills(snap, who) > 0 then
            found, target, most = fills(snap, who), ally, lacks
        end
    end
    local cast  = combat.cast(snap) / 1000 * value.baseline(snap, query).value
    local mana  = value.spend(snap, query, nil)
    local best  = nil
    local least = math.huge
    for _, heal in ipairs(found) do
        local each = (cast + heal.mp * mana) / math.min(heal.hp, most)
        if each < least then
            best, least = heal, each
        end
    end
    if best == nil then
        return nil
    elseif target == nil then
        return { kind = ACTION.CAST, slot = best.slot, key = best.name }
    end
    return {
        kind     = ACTION.ATTACK,
        oid      = target.oid,
        key      = best.name,
        maneuver = { kind = MANEUVER.CAST, slot = best.slot, self = false, cost = best.mp },
    }
end

return M
