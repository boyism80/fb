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

-- A crew with a 도사 on my floor that can cast 부활 now raises its fallen, so none of it flees for its own life or for a
-- fight it cannot win (flee): its death is a wait for the raise (user 11-28: with 부활 in the crew a flight is wrong in
-- itself; user 11-29: 부활 is there where a 도사 that learned it can use it now, alive with the mana or fallen with the
-- mana to raise itself, and no mana is kept back for it, as 공력주입 pours the bar out before a 공력증강). A 검황 among
-- 26 일본밀정 fled at 13% with its 도사 beside it, and that 도사 fled itself at 79% out of mana, three times in two runs
-- (online 20261128-113738 11:41:11, 20261128-131124 13:14:53, 20261128-132449 13:28:28); with its 검성 fallen, a 진선
-- at 58% and the mana for 부활 fled the floor for a fight it could not win alone, and the 검성 left by 성황령 (online
-- 20261128-171951, 17:22:31-44).
-- The 도사 is there on any floor of the ground the crew hunts: the one in front crosses to the next floor first and
-- its 도사 follow within seconds. Counted on my own floor alone, a 검성 that landed on 흉노족5-3 among six 흉노 at full
-- hp, its two 진선 still a floor behind, jumped to town by 노란비서 shut in on its landing, and the crew was off the
-- ground for the last four minutes of the run (online 20261128-205045, 20:58:56).
function M.covered(snap, query)
    if #(snap.party or {}) == 0 then
        return false
    end
    local function able(member)
        local learned, spell = known(member)
        return learned ~= nil and (member.self.mp or 0) >= (spell.mp or 0)
    end
    if able(snap) then
        return true
    end
    local plan   = party.plan(snap, query)
    local floors = { [snap.world.map] = true }
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        floors[floor.map] = true
    end
    for _, member in ipairs(party.members(snap)) do
        if floors[member.world.map] and able(member) then
            return true
        end
    end
    return false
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

-- Whether a mob farther off comes for the one raised at a tile: one a crewmate has struck stays on those that struck
-- it, as the server's mob takes the strongest of its attackers and only with none the nearest it sees (ai
-- strongest_attacker, find_target_in_sight), and one none of the crew has struck goes for the nearest (party.chaser),
-- the raised one where it is no farther than the crewmate the mob is on; what the raised one had dealt it went with
-- its death. A mob beside the tile strikes the raised one whoever it is on: the server's 흉노 strikes any character
-- beside it when it cannot step toward its own (aggressive find_adjacent_target, ai chase), as among a dozen of them
-- it mostly cannot. Told as one farther off is, a 검성 was raised beside 흉노 its 진선 had struck 32 times in ten
-- minutes and struck down within 15s of 26 of them, most within a second (online 20261128-231214).
local function coming(snap, mob, at, gap, raised)
    if math.abs(mob.x - at.x) > data.sight.x or math.abs(mob.y - at.y) > data.sight.y then
        return false
    end
    local chaser = party.chaser(snap, mob, snap.world, raised)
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
-- A mob beside the tile strikes the one raised there unless it is busy with its own: the server's mob strikes the
-- strongest of its attackers while that one stands beside it, and only when it can neither strike nor step toward it
-- whoever else is beside it (ai chase). So one a living crewmate has struck that stands beside that crewmate leaves the
-- raised one be. Counted all the same, a 진선 shut in by 12 흉노 on the tile its 검성 and the other 진선 had fallen
-- on, with no tile to step to, held both raises for the 7m22s the run still had (online 20261129-004624,
-- 00:50:35-00:57:57; and 20261128-215839, 22:03:28-22:11:00).
local function busy(snap, mob, raised)
    local chaser = party.chaser(snap, mob, snap.world, raised)
    return chaser ~= nil and ((chaser.dealt[tostring(mob.oid)] or {}).damage or 0) > 0 and math.abs(chaser.world.x - mob.x) + math.abs(chaser.world.y - mob.y) <= 1
end

-- The tiles about a fallen one that lie outside my sight may hold a mob like those I see, and one on the nearest of
-- them strikes the raised one as a mob that comes for it does: the chance of that blow, by the quickest step and the
-- hardest blow of the mobs in my sight. Weighed by the mobs in my sight alone, a 진선 eight tiles south of its 검성's
-- corpse, the 흉노 beside the corpse beyond its sight, raised it on a tile it took for clear, and the 검성 was struck
-- down 1.9s later (online 20261128-211139, 21:22:06.5-08.6).
local function veil(snap, mate, window, mend)
    local quick, hard = nil, 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
            local _, high = combat.spread(mate, mob)
            quick         = math.min(quick or mob.speed, mob.speed)
            hard          = math.max(hard, high)
        end
    end
    if quick == nil or hard < data.penalty.revive_hp then
        return 0, 0
    end
    local casts = mend > 0 and math.ceil((hard - data.penalty.revive_hp) / mend) or math.huge
    local ready = math.max(0, window - combat.invincible(mate)) + math.max(0, casts - 1) * window
    local gap   = math.min(data.sight.x - math.abs(mate.world.x - snap.world.x),
        data.sight.y - math.abs(mate.world.y - snap.world.y)) + 1
    return math.min(1, math.max(0, ready - math.max(0, gap - 1) * quick) / quick), quick
end

local function caught(snap, mate, window, mend, near)
    local open   = math.max(0, window - combat.invincible(mate))
    local spared = 1
    local slow   = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
            local gap = math.abs(mob.x - mate.world.x) + math.abs(mob.y - mate.world.y)
            if (gap <= 1 and busy(snap, mob, mate.self.name) == false) or (gap > 1 and coming(snap, mob, mate.world, gap, mate.self.name)) then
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
    if near ~= true then
        local hidden, quick = veil(snap, mate, window, mend)
        spared              = spared * (1 - hidden)
        slow                = hidden > 0 and math.max(slow, quick) or slow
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
local function worth(snap, query, member, at, near)
    local _, spell = known(snap)
    local rates    = value.baseline(snap, query)
    local seconds  = danger.revival(member, query, member.world.map)
    local mate     = { self = member.self, world = { map = snap.world.map, x = at.x, y = at.y } }
    local window   = combat.cast(snap)
    local blows    = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 and math.abs(mob.x - at.x) + math.abs(mob.y - at.y) == 1 and busy(snap, mob, member.self.name) == false then
            local _, high = combat.spread(mate, mob)
            blows         = blows + high * math.max(0, 2 * window - combat.invincible(mate)) / mob.speed
        end
    end
    local mend        = mending(snap, member, (snap.self.mp or 0) - (spell.mp or 0))
    local cover       = data.penalty.revive_hp + mend
    local early, slow = caught(snap, mate, window, mend, near)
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
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - world.x) + math.abs(mob.y - world.y) == 1 and battle.aim(snap, mob, member) ~= "OTHER" then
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
            local steps = own and 0 or math.max(0, math.abs(raiser.world.x - world.x) + math.abs(raiser.world.y - world.y) - 1)
            local rise  = (leaving(snap, raiser.world) + combat.cast(raiser)) / 1000
            local time  = (steps * ((raiser.pace or {}).step or data.walk) + combat.cast(raiser)) / 1000 + (up and 0 or rise)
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
-- cannot raise it (another floor, no way there, no mana and none to come, or no raise before the walk back from the
-- shrine would have it back). The crew holds its ground on a promise and leaves on a refusal (abandoned), and the
-- fallen waits for any answer but a refusal (wait), so the time a raise may take is the poet's to weigh: weighed by the
-- fallen, a 검황 fallen among 23 일본밀정 two tiles from its 도사 left by 성황령 before the 도사 had answered (online
-- 20261128-113738, 11:42:24; user 11-28: the fallen waits, and only the poet's word that it cannot sends it off).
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
            local steps = able and query ~= nil and query.steps ~= nil and query.steps(snap.world.map, snap.world.x, snap.world.y,
                { { x = member.world.x, y = member.world.y, range = 1 } })[1] or nil
            able        = able and (steps == nil or (type(steps) == "number" and steps < math.huge))
            local eta   = able and type(steps) == "number" and steps * (snap.pace.step or data.walk) + combat.cast(snap) or nil
            local back  = eta ~= nil and danger.revival(snap, query, fallen.map) or 0
            local late  = back > 0 and (snap.now - fallen.at + eta) / 1000 >= back
            return {
                name    = member.self.name,
                at      = snap.now,
                eta     = late == false and eta or nil,
                refused = (able == false or late) or nil,
            }
        end
    end
    return nil
end

-- The poet whose promise comes soonest walks to where it sees the corpse and the tiles a mob could strike the raised
-- one from (veil), as a raise is cast only on a corpse in sight (cast): kept from out of sight, a promise would hold the fallen on its corpse for as long as the walk from the
-- shrine, its time never shrinking (wait). It stops three steps off, past the tiles where a mob that follows it would
-- stand beside the corpse (spacing holding).
local SIGHTED = 3

local function sooner(snap, mine)
    for _, other in ipairs(party.members(snap)) do
        local raising = other.raising
        if other.self.ghost == false and raising ~= nil and raising.name == mine.name and raising.refused ~= true and raising.eta ~= nil and (raising.eta < mine.eta or (raising.eta == mine.eta and other.self.name < snap.self.name)) then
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
            local far  = ally == nil or ally.x == nil
            if far == false then
                local mate = { self = member.self, world = { map = snap.world.map, x = ally.x, y = ally.y } }
                local mend = mending(snap, member, (snap.self.mp or 0) - (spell.mp or 0))
                far        = veil(snap, mate, combat.cast(snap), mend) > 0
            end
            return far and member or nil, mine
        end
    end
    return nil
end

-- Within that reach of the corpse of a crewmate that is to be raised, the mobs on me stand beside it and hold its
-- raise for as long as I stay (caught), so I step out to where a mob beside me is not beside it: two 진선 two tiles
-- from their 검성's corpse stood there among 13 흉노 for 271s, the raise held for the 흉노 beside the corpse all that
-- time, until the 검성 left by 성황령 (online 20261128-225252, 22:57:17-23:01:48; user 11-26: the 도사 keeps its
-- distance while the mobs let go, and raises then). The mobs on me pack the tiles about me ring by ring, 2r(r+1) of
-- them within r steps, so the corpse is clear of them only past the ring they fill and one more: at three tiles a 진선
-- with 11 to 16 흉노 about it had the second ring of them beside its 검성's corpse for 93s, and the 검성 stood up 107s
-- after it fell (online 20261129-002603, 00:28:16-00:30:03).
function M.make_room(snap, query)
    if snap.self.ghost or snap.world.x == nil or combat.covered(snap) > 0 or require("brain.tasks.gather").can_move(snap) == false then
        return nil
    end
    local crowd = 0
    local taken = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
            crowd                        = crowd + (combat.hits(mob) and 1 or 0)
        end
    end
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    local ring = math.ceil((math.sqrt(1 + 2 * crowd) - 1) / 2)
    local need = math.max(SIGHTED, ring + 2)
    for _, member in ipairs(party.members(snap)) do
        local corpse = member.world
        local beset  = false
        if member.self.ghost and corpse.map == snap.world.map and corpse.x ~= nil and M.soonest(snap, member) ~= nil and math.abs(corpse.x - snap.world.x) + math.abs(corpse.y - snap.world.y) < need then
            for _, mob in ipairs(snap.world.mobs or {}) do
                beset = beset or (mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - corpse.x) + math.abs(mob.y - corpse.y) <= 1)
            end
        end
        if beset then
            -- The tile is one my walk reaches (steps): taken by the tiles between alone, two 진선 on the landing of
            -- 흉노족5-3 with seven 흉노 about them walked for a tile they had no way to 86 times in seven minutes, each
            -- walk turned back, and never came to strike the mobs beside their 검성's corpse (online 20261129-010326,
            -- 01:07:52-01:15:10).
            local tiles = {}
            for dx = -need, need do
                for dy = -(need - math.abs(dx)), need - math.abs(dx) do
                    local x, y = snap.world.x + dx, snap.world.y + dy
                    local off  = math.abs(x - corpse.x) + math.abs(y - corpse.y)
                    if off >= need and x >= 0 and y >= 0 and taken[x .. "," .. y] == nil and (query.floor == nil or query.floor(snap.world.map, x, y)) and (query.warp == nil or query.warp(snap.world.map, x, y) == false) then
                        table.insert(tiles, { x = x, y = y, range = 0, off = off, steps = math.abs(dx) + math.abs(dy) })
                    end
                end
            end
            local walks = #tiles > 0 and query.steps ~= nil and query.steps(snap.world.map, snap.world.x, snap.world.y, tiles) or nil
            local best, walk, far = nil, math.huge, 0
            for index, tile in ipairs(tiles) do
                local steps = walks == nil and tile.steps or walks[index]
                if type(steps) == "number" and (steps < walk or (steps == walk and tile.off > far)) then
                    best, walk, far = tile, steps, tile.off
                end
            end
            if best ~= nil and walk < math.huge then
                return { kind = ACTION.MOVE, dest = { map = snap.world.map, x = best.x, y = best.y, range = 0 } }
            end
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
    return worth(snap, query, member, member.world, true) - walk * (party.alone(snap, member, 1, rates) + rates.value)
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

-- From my fall until I first stand again at the hp that keeps me alive in the fight about me (rest.safe, or my whole
-- bar where that asks for more), I am rising: raised, I make myself safe before anything else, and only then raise
-- and mend my crew (user 11-28: the poet raises itself once the mobs about have let go, gets past the danger by a
-- heal, 금강불체, 차폐 or a 공력증강 first, whatever does it, and then raises its fallen crewmate). The raise is worth
-- its walk saved only if I live on: left to the crew's rescue first, a 도사 that raised itself 2s after it fell among
-- 12 일본밀정 healed its rogue at 10% instead and was struck down again 3s later (online 20261128-134908,
-- 13:53:15.9-18.9). Once steady it is over: the death is kept until my pile is picked up, after the fight, and below
-- my line in that fight I am weighed as at any other time.
-- With the death forgotten once the pile is picked up I am rising still while one blow of the mobs about would end me.
local function hardest(snap)
    local hard = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) then
            local _, high = combat.spread(snap, mob)
            hard          = math.max(hard, high)
        end
    end
    return hard
end

function M.rising(snap, query)
    if snap.self.ghost then
        return true
    end
    if snap.record.memory.rising == nil or (snap.record.death == nil and (snap.self.hp or 0) > hardest(snap)) then
        return nil
    end
    local steady = math.min(require("brain.tasks.rest").safe(snap, query), snap.self.max_hp or 0)
    return (snap.self.hp or 0) < steady or nil
end

function M.risen(snap)
    return snap.self.ghost == false and snap.record.memory.rising == true
end

-- My crew holds out where none of its strikers on my floor strikes: each fallen or raised and not yet steady again
-- (rising), the whole crew where it has no striker. An aura that halves the blows we take halves the blows the mobs
-- about me take as well, so it is for then alone: weighed in every fight, three 진선 cast 신령지익 4 times of 6 with
-- their 검성 at its full hp or walking on, and the mobs within three tiles of them took half its blows for 45s each
-- time (online 20261129-185305, 123s, 201s, 312s and 483s; user 11-30: only where we are struck and strike little,
-- as after a raise).
function M.holding(snap, query)
    local score    = require("brain.policies.score")
    local team     = { snap }
    local strikers = {}
    for _, member in ipairs(party.members(snap)) do
        if member.world.map == snap.world.map then
            table.insert(team, member)
        end
    end
    for _, member in ipairs(team) do
        if score.melee(member, query) then
            table.insert(strikers, member)
        end
    end
    for _, member in ipairs(#strikers > 0 and strikers or team) do
        local rising = member.rising
        if member == snap then
            rising = snap.record.memory.rising
        end
        if member.self.ghost == false and rising ~= true then
            return false
        end
    end
    return true
end

-- Every 도사 of my crew that raises lies fallen on my floor and one of them raises itself: until one stands no heal
-- comes, so I strike nothing and keep off the mobs (user 11-26: with the 도사 fallen the striker only keeps away, not
-- one blow taken if it can, no kiting, until a 도사 has raised itself; user 11-27: nothing new where there is no way
-- off, both strikers alike with two).
function M.orphaned(snap)
    if snap.self.ghost or known(snap) ~= nil then
        return false
    end
    local rising = false
    for _, member in ipairs(party.members(snap)) do
        if known(member) ~= nil and member.world.map == snap.world.map then
            if member.self.ghost == false then
                return false
            end
            rising = rising or rises(member)
        end
    end
    return rising
end

-- Raised, I strike nothing while one blow of the mobs about me would end me: a mob my crew has struck is on them and
-- leaves me be until I strike it (the server's mob takes the strongest of its attackers), and my blow makes me one.
-- Striking at once, a 검성 raised with 50 hp among 13 흉노 its 진선 held cast 백열장 at the one beside it 0.2s after it
-- stood and was struck down 0.2s later, four raises in 40s ending so (online 20261128-223026, 22:35:59.6-22:36:00.0;
-- user 11-27: a raised striker fights no one until it stands a blow).
function M.frail(snap)
    return M.risen(snap) and (snap.self.hp or 0) <= hardest(snap)
end

-- Fallen, I wait on my corpse while my crew can raise me: a crewmate that knows 부활 has given no refusal since I fell
-- (promise), or a poet fallen on my floor raises itself and comes then (soonest). Whether it can is its word, not my
-- reckoning of its time, and with no word yet I wait for it: its profile comes late, and decided at once, a 검성 struck
-- down on 흉노족5 took the way to the shrine 0.02s after it fell, before its two 진선 could promise (online
-- 20261126-174600, 17:56:26-50); a 검황 held 0.08s, then cast 성황령 while its five 진선 stood two to four tiles from
-- the corpse (online 20261126-201425, 20:22:55). With my own 부활 and the mana for it I wait for the tile to be safe to
-- raise myself on (self_cast) however long that takes, as I can raise myself: held to the walk from the shrine, a 도사
-- with 76% of its mana left its corpse among the 일본밀정 by 성황령 64s after it fell, and its rogue waiting for it
-- followed (online 20261128-134908, 13:54:23; user 11-26: a fallen poet times its own raise; user 11-28: no 성황령
-- while the crew can raise).
function M.wait(snap, query)
    local death = snap.record.death
    if snap.self.ghost == false or death == nil then
        return nil
    end
    local waited = death.age or 0
    if rises(snap) then
        return { kind = ACTION.HOLD }
    end
    local died = snap.now - waited * 1000
    for _, member in ipairs(party.members(snap)) do
        local raising = member.raising
        local answer  = raising ~= nil and raising.name == snap.self.name and raising.at >= died and raising or nil
        if known(member) ~= nil and ((member.self.ghost == false and (answer == nil or answer.refused ~= true)) or (member.self.ghost and rises(member) and member.world.map == death.map)) then
            return { kind = ACTION.HOLD }
        end
    end
    return nil
end

-- With all my crew fallen the mobs have no one to come for and walk at random (the server's ai takes its attackers, then
-- the nearest character it sees, never a ghost), and the one of us that stands up among them is the nearest to all of
-- them. So fallen with my own 부활 I walk once, from the tile I fell on, to the tile in sight of a fallen crewmate that
-- is farthest from the mobs, and raise myself there: the mobs then come to me off its corpse, as they do for a 도사
-- that lived. Raised where I fell, a 도사 of 99 among 23 일본밀정 raised itself three times in 51s and died again twice
-- while its 전사 lay 78s (online 20261129-135715, 14:02:20-14:03:24); staged offline with both fallen the 전사 was
-- raised in none of three seeds, and in two of three, with no death again, once the 도사 walked 9 to 15 steps first;
-- on 흉노족5 with all three fallen the 검성 died again after its raise in one of two seeds and in none (staged scenes
-- stage wp99 and profile w4pp; user 11-30: walk to a safe place as a ghost, raise there, draw the mobs, then raise the
-- striker; the farthest tile, chosen once). Chosen anew on arrival, the mobs had walked on and the 도사 crossed the floor
-- 26 to 29 times in two minutes.
function M.withdraw(snap, query)
    local learned, spell = known(snap)
    local death          = snap.record.death
    if learned == nil or snap.self.ghost == false or (snap.self.mp or 0) < (spell.mp or 0) or snap.world.x == nil or query.steps == nil or
        death == nil or death.x ~= snap.world.x or death.y ~= snap.world.y then
        return nil
    end
    local corpse = nil
    for _, member in ipairs(party.members(snap)) do
        if member.world.map == snap.world.map and member.world.x ~= nil then
            if member.self.ghost == false then
                return nil
            end
            corpse = corpse or member.world
        end
    end
    if corpse == nil then
        return nil
    end
    local function clear(x, y)
        local least = math.huge
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.x ~= nil and combat.hits(mob) then
                least = math.min(least, math.abs(mob.x - x) + math.abs(mob.y - y))
            end
        end
        return least
    end
    local taken = {}
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    local here        = clear(snap.world.x, snap.world.y)
    local goals, gaps = {}, {}
    for dx = -data.sight.x, data.sight.x do
        for dy = -data.sight.y, data.sight.y do
            local x, y = corpse.x + dx, corpse.y + dy
            if x >= 0 and y >= 0 and taken[x .. "," .. y] == nil and (query.floor == nil or query.floor(snap.world.map, x, y)) and
                (query.warp == nil or query.warp(snap.world.map, x, y) ~= true) and clear(x, y) > here then
                table.insert(goals, { x = x, y = y, range = 0 })
                table.insert(gaps, clear(x, y))
            end
        end
    end
    local steps            = #goals > 0 and query.steps(snap.world.map, snap.world.x, snap.world.y, goals) or {}
    local best, near, most = nil, nil, nil
    for index, goal in ipairs(goals) do
        if type(steps[index]) == "number" and (most == nil or gaps[index] > most or (gaps[index] == most and steps[index] < near)) then
            best, near, most = goal, steps[index], gaps[index]
        end
    end
    return best ~= nil and { kind = ACTION.MOVE, dest = { map = snap.world.map, x = best.x, y = best.y, range = 0 } } or nil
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
