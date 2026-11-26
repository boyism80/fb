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

-- A fallen member that raises itself: it knows 부활 and kept the mana for it, and the server lets a ghost cast it on
-- itself. It picks its own time, so no crewmate spends a 부활 on it or answers for it, and its crew stays on the floor
-- for it (user 11-26: poets that know 부활 do not raise each other; the fallen one times its own raise and joins
-- again).
local function rises(member)
    local learned, spell = known(member)
    return learned ~= nil and (member.self.mp or 0) >= (spell.mp or 0)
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

-- Whether a mob farther off comes for the one raised at a tile: one none of the crew has struck goes for the nearest
-- it sees (party.chaser), and the raised one is that nearest where it is no farther than the crewmate the mob is on.
local function coming(snap, mob, at, gap)
    if math.abs(mob.x - at.x) > data.sight.x or math.abs(mob.y - at.y) > data.sight.y then
        return false
    end
    local chaser = party.chaser(snap, mob, snap.world)
    if chaser == nil then
        return true
    end
    local struck = (chaser.dealt[tostring(mob.oid)] or {}).damage or 0
    return struck <= 0 and gap <= math.abs(mob.x - chaser.world.x) + math.abs(mob.y - chaser.world.y)
end

-- The chance a blow lands on the raised one before it can stand one: it comes up with 50 hp and stands a blow once the
-- heals of its raiser, a cast each after the 부활, have brought it past that blow. A mob beside the tile or on it
-- strikes within that time as its action falls, and one that comes for it strikes once it has walked to its side.
-- Counted by the mobs beside it alone, a 진선 fallen among the 흉노 raised itself whenever none stood beside its corpse,
-- the 흉노평민 two tiles off striking 75,381 against the 30,000 of each heal of its, and died again 1.6s after, three
-- raises in 10s (offline staged scene profile wmpp seed 7, 33.6-43.3s, run 20261126-214004).
local function caught(snap, mate, window, mend)
    local open   = math.max(0, window - combat.invincible(mate))
    local spared = 1
    local slow   = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
            local gap = math.abs(mob.x - mate.world.x) + math.abs(mob.y - mate.world.y)
            if gap <= 1 or coming(snap, mob, mate.world, gap) then
                local _, high = combat.spread(mate, mob)
                if high >= data.penalty.revive_hp then
                    local casts = mend > 0 and math.ceil((high - data.penalty.revive_hp) / mend) or math.huge
                    local ready = open + math.max(0, casts - 1) * window
                    local lead  = math.max(0, gap - 1) * mob.speed
                    local hit   = math.min(1, math.max(0, ready - lead) / mob.speed)
                    spared      = spared * (1 - hit)
                    slow        = hit > 0 and math.max(slow, mob.speed) or slow
                end
            end
        end
    end
    return 1 - spared, slow
end

-- A raise is worth the walk to the shrine and back it saves only if the raised one lives on: a 진인 raising itself with
-- 50 hp among 흉노 died again within the second, seven times in six seconds, the walk it saved counted every time
-- (online 16:18 and 04:59, user 11-18). It lives on if no blow lands before its heal does and the heal then holds the
-- blows that follow: weighed by the heal alone, a 진선 fallen beside a 흉노평민 counted the 1.5M its heal would give
-- against 33k of blows, raised itself 0.4s after its death and was struck dead 0.4s later with its 50 hp, the heal a
-- cast away (offline staged scene profile w4pp seed 8, run 20261126-150017; user 11-26: the only failure of a raise
-- is a death again right after it). A raise at risk is weighed against the raise held for an action of the mobs that
-- put it at risk, the fallen and its crew going without it meanwhile, and is worth no more than that hold where the
-- hold is worth more (user 11-26: wait until the raised one will not be struck down at once): weighed against the
-- shrine alone, a 검황 raised at a third of a chance of a blow before its heal was struck down 0.5s later and again
-- 0.7s after its next raise (offline staged scene profile wrpp seed 8, 29.9-32.1s, run 20261126-215529).
local function worth(snap, query, member, at)
    local _, spell    = known(snap)
    local rates       = value.baseline(snap, query)
    local seconds     = danger.revival(member, query, member.world.map)
    local mate        = { self = member.self, world = { map = snap.world.map, x = at.x, y = at.y } }
    local window      = combat.cast(snap)
    local blows       = combat.pressure(snap, mate, 2 * window)
    local mend        = mending(snap, member, (snap.self.mp or 0) - (spell.mp or 0))
    local cover       = data.penalty.revive_hp + mend
    local early, slow = caught(snap, mate, window, mend)
    local late        = blows > 0 and math.exp(-cover / blows) or 0
    local risk        = 1 - (1 - early) * (1 - late)
    local gain        = party.alone(snap, member, seconds, rates) + seconds * rates.value
    local cost        = (spell.mp or 0) * value.spend(snap, query, nil)
    local now         = (1 - risk) * gain - cost - risk * party.death(snap, query, member, rates)
    if risk <= 0 then
        return now
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if late > 0 and mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - at.x) + math.abs(mob.y - at.y) <= 1 then
            slow = math.max(slow, mob.speed or 0)
        end
    end
    local later = gain - cost - slow / 1000 * (party.alone(snap, member, 1, rates) + rates.value)
    return later > now and now - later or now
end

function M.cast(snap, query)
    local learned, spell = known(snap)
    if learned == nil or snap.self.ghost or combat.can_cast(snap) == false or (snap.self.mp or 0) < (spell.mp or 0) then
        return nil
    end
    local best, found = nil, nil
    for _, member in ipairs(party.members(snap)) do
        local ally = member.self.ghost and rises(member) == false and query.ally(member.self.name) or nil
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

-- How long the mobs beside a tile take to step off it: an action of the slowest of them.
local function leaving(snap, world)
    local slowest = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - world.x) + math.abs(mob.y - world.y) == 1 then
            slowest = math.max(slowest, mob.speed or 0)
        end
    end
    return slowest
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
    -- A poet fallen on this floor that raises itself is a raiser to come: up again once the mobs beside its corpse
    -- have stepped off and it has cast, and struck by nobody until then. Left out, a warrior whose two poets had just
    -- fallen counted no raise, priced its death by the walk from the shrine at 911M against a flight at 254M and left
    -- the floor at its first decision, its poets up again 0.1s later (offline staged scene profile wrpp seed 7, run
    -- 20261126-151947; user 11-26: with its poets fallen the striker stays, and if it falls too they raise themselves
    -- and then it).
    local healers = {}
    for _, other in ipairs(crew) do
        if (other.self.ghost ~= true or rises(other)) and other.world.map == world.map and other.world.x ~= nil then
            table.insert(healers, other)
        end
    end
    -- Where the heals ready cannot hold those blows the raise comes once the mobs beside the fallen have left it: a
    -- mob turns to the next of us and steps off within an action of its own, and the raiser comes and casts then, if
    -- it has the mana to heal the raised after it and outlasts those mobs coming for it meanwhile (user 11-26: not
    -- raised at once but once the mobs about have let go, the 도사 keeping alive meanwhile; a flight only where the
    -- 도사 cannot raise and heal). Counted as no raise, a 검성 at 13% of its bar with four 흉노 beside it, their blows
    -- to come 280,851 against the 60,050 its two 진선 could heal at once, priced its death by the walk from the shrine
    -- at 560M against a flight at 3.05M and fled (offline profile w4pp, 445.8s, run 20261125-234018), and nine of 54
    -- 8-minute seeds of four crews of 흉노 ended in a flight (runs 20261126-102459 and 20261126-112950).
    -- A raiser that will not outlast them raises itself first and comes then, where it keeps the mana for its own
    -- 부활, the member's and the heal after, as one already fallen does (user 11-26: a poet's death is no failure where
    -- it raises itself). Held to outlasting them, a 검성 at 7% of its bar beside two 진선 at 100 hp with a million mana
    -- each counted no raise and leapt from the floor, as a rogue did beside a 진선 at 68,856 hp with 970,000 mana
    -- (offline staged scenes profile w4pp seed 17, 9.9s, and wrpp seed 14, 14.0s, run 20261126-161834).
    local best = nil
    local late = nil
    for _, raiser in ipairs(healers) do
        local learned, spell = known(raiser)
        local own            = raiser.self.name == member.self.name
        local up             = raiser.self.ghost ~= true
        local cost           = learned ~= nil and spell.mp or 0
        local left           = (raiser.self.mp or 0) - ((up or own) and cost or 2 * cost)
        if learned ~= nil and left >= 0 then
            local mend  = mending(raiser, member, left)
            local cover = data.penalty.revive_hp + mend
            for _, other in ipairs(healers) do
                if other ~= raiser and other.self.name ~= member.self.name then
                    cover = cover + mending(other, member, other.self.mp or 0)
                end
            end
            local steps = own and 0 or
                math.max(0, math.abs(raiser.world.x - world.x) + math.abs(raiser.world.y - world.y) - 1)
            local rise  = (leaving(snap, raiser.world) + combat.cast(raiser)) / 1000
            local time  = (steps * ((raiser.pace or {}).step or data.walk) + combat.cast(raiser)) / 1000 +
                (up and 0 or rise)
            if cover > blows then
                best = math.min(best or time, time)
            elseif mend > 0 then
                local leave, dealt = 0, 0
                for _, entry in ipairs(beside) do
                    leave = math.max(leave, entry.mob.speed or 0)
                end
                local wait = leave / 1000 + time
                for _, entry in ipairs(beside) do
                    local _, high = combat.spread(raiser, entry.mob)
                    dealt         = dealt + ((entry.mob.speed or 0) > 0 and high * wait * 1000 / entry.mob.speed or 0)
                end
                if own or up == false or dealt < (raiser.self.hp or 0) then
                    late = math.min(late or wait, wait)
                elseif mending(raiser, member, left - cost) > 0 then
                    late = math.min(late or wait + rise, wait + rise)
                end
            end
        end
    end
    return best or late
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
        if member.self.ghost and fallen ~= nil and rises(member) == false then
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

-- The poet whose promise comes soonest walks to where it sees the corpse, as a raise is cast only on a corpse in sight
-- (cast): kept from out of sight, a promise would hold the fallen on its corpse for as long as the walk from the
-- shrine, its time never shrinking (wait). It stops three steps off, past the tiles where a mob that follows it would
-- stand beside the corpse (spacing holding).
local SIGHTED = 3

local function sooner(snap, mine)
    for _, other in ipairs(party.members(snap)) do
        local raising = other.raising
        if other.self.ghost == false and raising ~= nil and raising.name == mine.name and raising.refused ~= true and
            raising.eta ~= nil and (raising.eta < mine.eta or (raising.eta == mine.eta and other.self.name < snap.self.name)) then
            return true
        end
    end
    return false
end

local function unseen(snap, query)
    local learned, spell = known(snap)
    if learned == nil or snap.self.ghost or (snap.self.mp or 0) < (spell.mp or 0) then
        return nil
    end
    local mine = M.promise(snap, query)
    if mine == nil or mine.refused or mine.eta == nil or sooner(snap, mine) then
        return nil
    end
    for _, member in ipairs(party.members(snap)) do
        if member.self.name == mine.name and member.world.x ~= nil then
            local ally = query.ally(member.self.name)
            return (ally == nil or ally.x == nil) and member or nil, mine
        end
    end
    return nil
end

function M.approach(snap, query)
    local member = unseen(snap, query)
    if member == nil then
        return nil
    end
    return {
        kind = ACTION.MOVE,
        dest = { map = member.world.map, x = member.world.x, y = member.world.y, range = SIGHTED },
        raise = member.self.name,
    }
end

function M.approached(snap, query)
    local member, mine = unseen(snap, query)
    if member == nil then
        return nil
    end
    local rates = value.baseline(snap, query)
    local walk  = mine.eta / 1000
    return worth(snap, query, member, member.world) - walk * (party.alone(snap, member, 1, rates) + rates.value)
end

-- A fallen crewmate sends the crew off its ground only when no poet of the crew will raise it: with one alive that
-- knows 부활 the crew holds its ground until that poet refuses, and holds while its answer has not come, as the
-- profile comes two seconds late (user 11-15). Left as it was, every death sent the crew running and the corpse was
-- walked back to from the shrine. A fallen poet that raises itself needs no poet of the crew, while it stays on the
-- floor it fell on: counted as left by all, two 진선 fallen with their 검성 alive sent it off the floor 1.2s later
-- while both were raising themselves (offline staged scene profile w4pp seed 8, run 20261126-150017).
function M.abandoned(snap, member, fallen)
    if rises(member) and member.world.map == fallen.map then
        return false
    end
    local crew = { snap }
    for _, other in ipairs(party.members(snap)) do
        table.insert(crew, other)
    end
    -- A poet fallen on that floor too that raises itself is a raiser to come (soonest): counted out, a rogue left the
    -- floor 0.5s after its 검성 fell beside a 진선 that raised itself 1.6s later, its other 진선 being on the floor
    -- before (offline staged scene profile wrpp seed 7, run 20261126-181511).
    for _, other in ipairs(crew) do
        if other.self.name ~= member.self.name and other.self.ghost == false and known(other) ~= nil then
            local raising = other == snap and M.promise(snap, nil) or other.raising
            if raising == nil or raising.name ~= member.self.name or raising.at < fallen.at or raising.refused ~= true then
                return false
            end
        elseif other.self.name ~= member.self.name and other.self.ghost and rises(other) and other.world.map == fallen.map then
            return false
        end
    end
    return true
end

-- Fallen, I wait on my corpse for the poet that promised to raise me while the wait so far and the time it says it
-- needs stay under the walk to the shrine and back: a poet that does not come closer keeps its time while my wait
-- grows, so the wait ends by itself and I walk to the shrine. With my own 부활 and the mana for it I wait the same way
-- for the tile to be safe to raise myself on (self_cast), as the step after this one is the walk to the shrine (user
-- 11-26: a fallen poet times its own raise). A crewmate there that knows 부활 and has not answered yet is waited for
-- the same way, as the crew holds its ground for that answer (abandoned): its profile comes late, and decided at once,
-- a 검성 struck down on 흉노족5 took the way to the shrine 0.02s after it fell, before its two 진선 could promise, and
-- the 진선 left the floor after it (online 20261126-174600, 17:56:26-50). Short of a refusal, a promise with no
-- time to it yet is waited for the same way: a 검황 fallen on 흉노족3 held 0.08s, then cast 성황령 while its five 진선
-- stood two to four tiles from the corpse and the crew held its ground for 37s more, so none had refused (online
-- 20261126-201425, 20:22:55-20:23:32).
function M.wait(snap, query)
    local death = snap.record.death
    if snap.self.ghost == false or death == nil then
        return nil
    end
    local waited = death.age or 0
    local died   = snap.now - waited * 1000
    local shrine = danger.revival(snap, query)
    if rises(snap) and waited < shrine then
        return { kind = ACTION.HOLD }
    end
    for _, member in ipairs(party.members(snap)) do
        local raising = member.raising
        local answer  = raising ~= nil and raising.name == snap.self.name and raising.at >= died and raising or nil
        if member.self.ghost == false and answer ~= nil and answer.refused ~= true and answer.eta ~= nil and
            waited + answer.eta / 1000 < shrine then
            return { kind = ACTION.HOLD }
        elseif member.self.ghost == false and (answer == nil or (answer.refused ~= true and answer.eta == nil)) and
            known(member) ~= nil and member.world.map == death.map and waited < shrine then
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
