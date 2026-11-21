local data   = require("brain.data.combat")
local magic  = require("brain.data.spells")
local combat = require("brain.policies.combat")
local danger = require("brain.policies.danger")
local party  = require("brain.policies.party")
local value  = require("brain.policies.value")

local M = {}

local NEUTRAL = { defense = 0, ward = 0, resists = {}, size = "SMALL" }

local function known(member)
    for _, learned in ipairs(member.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "REVIVE" then
            return learned, spell
        end
    end
    return nil, nil
end

-- A crewmate raised where it fell (부활) is back at once beside its own pile: what it saves is the walk to the shrine
-- and back for it and for the crew that hunts without it meanwhile (user 11-15: raise on the spot). Raised it has 50
-- hp on the tile it fell on, so the mobs beside that tile weigh as its death again within two casts, as a heal weighs
-- the death it keeps off (aid); with mobs on its corpse that death outweighs the trip and the poet waits for the tile
-- to clear. The death itself is priced by the wait for the raise (party.death; user 11-20, over 11-15's "the death
-- cost is not lowered").
-- The heal that can land on a crewmate raised with 50 hp before the blows beside it end it again: the raiser's own
-- heal from the mana the 부활 leaves it, as a poet raising a crewmate heals it next (user 11-18: raise where the mana
-- to heal it right after is there).
local function mending(snap, member, left)
    local best = 0
    for _, choice in ipairs(combat.options(snap, NEUTRAL).heal) do
        local data = magic.spells[choice.name]
        if (choice.others or member.self.name == snap.self.name) and data ~= nil and combat.ready(snap, choice.name) then
            local me     = { mp = left, hp = snap.self.hp, crew = 1 }
            local amount = type(data.hp) == "function" and data.hp(me) or data.hp or 0
            local cost   = type(data.mp) == "function" and data.mp(me) or data.mp or 0
            best         = cost <= left and math.max(best, amount) or best
        end
    end
    return best
end

-- A raise is worth the walk to the shrine and back it saves only if the raised one lives on: a 진인 raising itself with
-- 50 hp among 흉노 died again within the second, seven times in six seconds, the walk it saved counted every time
-- (online 16:18 and 04:59, user 11-18).
local function worth(snap, query, member, at)
    local _, spell = known(snap)
    local rates    = value.baseline(snap, query)
    local seconds  = danger.revival(member, query, member.world.map)
    local mate     = { self = member.self, world = { map = snap.world.map, x = at.x, y = at.y } }
    local blows    = combat.pressure(snap, mate, 2 * combat.cast(snap))
    local cover    = data.penalty.revive_hp + mending(snap, member, (snap.self.mp or 0) - (spell.mp or 0))
    local risk     = blows > 0 and math.exp(-cover / blows) or 0
    return (1 - risk) * (party.alone(snap, member, seconds, rates) + seconds * rates.value) -
        (spell.mp or 0) * value.spend(snap, query, nil) - risk * party.death(snap, query, member, rates)
end

function M.cast(snap, query)
    local learned, spell = known(snap)
    if learned == nil or snap.self.ghost or combat.can_cast(snap) == false or (snap.self.mp or 0) < (spell.mp or 0) then
        return nil
    end
    local best, found = nil, nil
    for _, member in ipairs(party.members(snap)) do
        local ally = member.self.ghost and query.ally(member.self.name) or nil
        if ally ~= nil and ally.x ~= nil and ally.oid ~= nil then
            local gain = worth(snap, query, member, ally)
            if best == nil or gain > best then
                best  = gain
                found = {
                    kind = ACTION.CAST,
                    slot = learned.slot,
                    oid = ally.oid,
                    x = ally.x,
                    y = ally.y,
                    raise = member
                        .self.name
                }
            end
        end
    end
    return found
end

-- A crewmate on my ground that can raise me where I fall and heal me right after: alive, with 부활 and the mana for
-- both, the heal covering what the mobs beside me deal in two casts.
function M.reviver(snap)
    local blows = combat.pressure(snap, snap, 2 * combat.cast(snap))
    for _, member in ipairs(party.members(snap)) do
        local learned, spell = known(member)
        if learned ~= nil and member.self.ghost == false and member.world.map == snap.world.map then
            local left = (member.self.mp or 0) - (spell.mp or 0)
            if left >= 0 and data.penalty.revive_hp + mending(member, snap, left) >= blows then
                return member
            end
        end
    end
    return nil
end

-- How soon a member that falls here is back where it fell and alive: raised at once by a crewmate on its floor with the
-- mana for 부활, or by itself as a ghost with the mana it kept, and healed at once past the blows the mobs beside it
-- strike before that heal lands (battle.burst), with the heals ready on every crewmate there (user 11-20: raise at once
-- and fill the hp at once; a member whose crew can raise it and keep it from dying again at once does not flee but
-- fights). Where the heals ready cannot hold those blows there is no raise to count on: waiting instead for the crew
-- left to end the mobs on the corpse, a 검황 under three 흉노 counted 681s for its raise against 264s to the shrine and
-- fled (offline profile wppp seed 2, 96.9s, run 20261120-111353), though its poets, with 백호의희원 on its delay,
-- could only heal 10k past a 30k blow either way.
function M.soonest(snap, member)
    local battle = require("brain.policies.battle")
    local world  = member.world
    if world.x == nil then
        return nil
    end
    local beside = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - world.x) + math.abs(mob.y - world.y) == 1 and
            battle.aim(snap, mob, member) ~= "OTHER" then
            table.insert(beside, { mob = mob, count = 1 })
        end
    end
    local blows = #beside > 0 and combat.imminent(member, beside) or 0
    local crew  = { snap }
    for _, other in ipairs(party.members(snap)) do
        table.insert(crew, other)
    end
    local healers = {}
    for _, other in ipairs(crew) do
        if other.self.ghost ~= true and other.world.map == world.map and other.world.x ~= nil then
            table.insert(healers, other)
        end
    end
    local best = nil
    for _, raiser in ipairs(healers) do
        local learned, spell = known(raiser)
        local left           = (raiser.self.mp or 0) - (learned ~= nil and spell.mp or 0)
        if learned ~= nil and left >= 0 then
            local cover = data.penalty.revive_hp + mending(raiser, member, left)
            for _, other in ipairs(healers) do
                if other ~= raiser and other.self.name ~= member.self.name then
                    cover = cover + mending(other, member, other.self.mp or 0)
                end
            end
            if cover > blows then
                local steps = raiser.self.name == member.self.name and 0 or
                    math.max(0, math.abs(raiser.world.x - world.x) + math.abs(raiser.world.y - world.y) - 1)
                local time  = (steps * ((raiser.pace or {}).step or data.walk) + combat.cast(raiser)) / 1000
                best        = math.min(best or time, time)
            end
        end
    end
    return best
end

function M.raised(snap, query, action)
    for _, member in ipairs(party.members(snap)) do
        if member.self.name == action.raise then
            return worth(snap, query, member, query.ally(member.self.name))
        end
    end
    return nil
end

-- The answer a poet posts for a fallen crewmate: a promise with the time it takes to reach it, or a refusal when it
-- cannot raise it (another floor, no way there, no mana and none to come). The crew holds its ground on a promise and
-- leaves on a refusal (abandoned), and the fallen waits for the promise as long as it beats the shrine (wait).
function M.promise(snap, query)
    local learned, spell = known(snap)
    if learned == nil or snap.self.ghost then
        return nil
    end
    for _, member in ipairs(party.members(snap)) do
        local fallen = member.fallen
        if member.self.ghost and fallen ~= nil then
            local mana  = (snap.self.mp or 0) >= (spell.mp or 0) or require("brain.policies.recovery").sustains(snap)
            local able  = mana and fallen.map == snap.world.map and member.world.x ~= nil and snap.world.x ~= nil
            local steps = able and query ~= nil and query.steps ~= nil and
                query.steps(snap.world.map, snap.world.x, snap.world.y,
                    { { x = member.world.x, y = member.world.y, range = 1 } })[1] or nil
            able        = able and (steps == nil or (type(steps) == "number" and steps < math.huge))
            return {
                name    = member.self.name,
                at      = snap.now,
                eta     = able and type(steps) == "number" and steps * (snap.pace.step or data.walk) + combat.cast(snap) or
                    nil,
                refused = able == false or nil,
            }
        end
    end
    return nil
end

-- A fallen crewmate sends the crew off its ground only when no poet of the crew will raise it: with one alive that
-- knows 부활 the crew holds its ground until that poet refuses, and holds while its answer has not come, as the
-- profile comes two seconds late (user 11-15). Left as it was, every death sent the crew running and the corpse was
-- walked back to from the shrine.
function M.abandoned(snap, member, fallen)
    local crew = { snap }
    for _, other in ipairs(party.members(snap)) do
        table.insert(crew, other)
    end
    for _, other in ipairs(crew) do
        if other.self.name ~= member.self.name and other.self.ghost == false and known(other) ~= nil then
            local raising = other == snap and M.promise(snap, nil) or other.raising
            if raising == nil or raising.name ~= member.self.name or raising.at < fallen.at or raising.refused ~= true then
                return false
            end
        end
    end
    return true
end

-- Fallen, I wait on my corpse for the poet that promised to raise me while the wait so far and the time it says it
-- needs stay under the walk to the shrine and back: a poet that does not come closer keeps its time while my wait
-- grows, so the wait ends by itself and I walk to the shrine.
function M.wait(snap, query)
    local death = snap.record.death
    if snap.self.ghost == false or death == nil then
        return nil
    end
    local waited = death.age or 0
    local died   = snap.now - waited * 1000
    local shrine = danger.revival(snap, query)
    for _, member in ipairs(party.members(snap)) do
        local raising = member.raising
        if member.self.ghost == false and raising ~= nil and raising.name == snap.self.name and raising.refused ~= true and
            raising.at >= died and raising.eta ~= nil and waited + raising.eta / 1000 < shrine then
            return { kind = ACTION.HOLD }
        end
    end
    return nil
end

-- A poet fallen itself raises itself on its corpse when that beats the shrine (the server lets a ghost cast 부활 on
-- itself only), weighed as it would raise a crewmate.
function M.self_cast(snap, query)
    local learned, spell = known(snap)
    if learned == nil or snap.self.ghost == false or (snap.self.mp or 0) < (spell.mp or 0) or snap.world.x == nil then
        return nil
    end
    return worth(snap, query, snap, snap.world) > 0 and { kind = ACTION.CAST, slot = learned.slot } or nil
end

return M
