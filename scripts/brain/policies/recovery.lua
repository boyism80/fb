local balance = require("brain.data.balance")
local data    = require("brain.data.combat")
local items   = require("brain.data.items")
local shops   = require("brain.data.shops")
local magic   = require("brain.data.spells")
local bag     = require("brain.policies.bag")
local fight   = require("brain.policies.combat")

local M = {}

local NEUTRAL = { defense = 0, ward = 0, resists = {}, size = "SMALL" }

local FIELDS = {
    hp = { full = "hp_full", ratio = "hp_ratio", top = "max_hp" },
    mp = { full = "mp_full", ratio = "mp_ratio", top = "max_mp" },
}

function M.restored(snap, effect, kind)
    local field = FIELDS[kind]
    if effect[field.full] then
        return snap.self[field.top] or 0
    end
    return (effect[field.ratio] or 0) * (snap.self[field.top] or 0) + (effect[kind] or 0)
end

local dosing = setmetatable({}, { __mode = "k" })

function M.doses(snap, kind)
    local usable = bag.usable(snap)
    local known  = dosing[usable]
    if known == nil then
        known = {}
        dosing[usable] = known
    end
    local key = kind .. "|" .. tostring(snap.self.max_hp) .. "|" .. tostring(snap.self.max_mp)
    if known[key] ~= nil then
        return known[key]
    end
    local found = {}
    for name, count in pairs(bag.usable(snap)) do
        local effect = items[name]
        if effect ~= nil and count > 0 then
            local amount = M.restored(snap, effect, kind)
            if amount > 0 then
                table.insert(found, { name = name, amount = amount, count = count })
            end
        end
    end
    table.sort(found, function(left, right)
        return left.amount < right.amount
    end)
    known[key] = found
    return found
end

function M.heal(snap)
    local options = fight.options(snap, NEUTRAL)
    if options.strongest ~= nil then
        return options.strongest or nil
    end
    local slots = {}
    for _, learned in ipairs(snap.spells or {}) do
        slots[learned.name] = learned.slot
    end
    local found = nil
    for _, choice in ipairs(options.heal) do
        if choice.hp > 0 and (found == nil or choice.hp > found.hp) then
            found = { slot = slots[choice.name], hp = choice.hp, mp = choice.mp }
        end
    end
    options.strongest = found or false
    return found
end

function M.spendable(snap)
    local charge = M.spells(snap).charge
    return math.max(0, (snap.self.mp or 0) - (charge ~= nil and charge.mp or 0))
end

local freed = setmetatable({}, { __mode = "k" })

function M.free(snap)
    local known = freed[snap]
    if known ~= nil then
        return known
    end
    local left   = M.spendable(snap)
    local charge = fight.buffs(snap).charge
    local heal   = M.heal(snap)
    if charge ~= nil and heal ~= nil and heal.hp > 0 then
        local attackers = {}
        for _, other in ipairs(snap.world.mobs or {}) do
            if other.x ~= nil and fight.hits(other) and math.abs(other.x - snap.world.x) + math.abs(other.y - snap.world.y) == 1 then
                table.insert(attackers, { mob = other, count = 1 })
            end
        end
        local burst = #attackers > 0 and fight.imminent(snap, attackers) or 0
        left = math.max(0, left - math.max(0, charge.cost + 2 * burst - snap.self.hp) / heal.hp * heal.mp)
    end
    freed[snap] = left
    return left
end

-- A heal that holds a delay of its own (백호의희원) is cast once a delay, and a crewmate that strikes with its hp turns
-- it into damage (aid withheld), so it is not mine to mend myself with while one stands with me: picked as the heal
-- that covers my deficit, two 진선 at full mana cast it on themselves between fights five times in a run while their
-- 검성 fought on (online 20261202-050404).
local function stoking(snap)
    for _, member in ipairs(require("brain.policies.party").members(snap)) do
        if member.world.map == snap.world.map then
            for _, choice in ipairs(fight.options(member, NEUTRAL).strike) do
                if (choice.hp or 0) > 0 and (choice.damage or 0) > 0 then
                    return true
                end
            end
        end
    end
    return false
end

function M.mending(snap, deficit)
    local slots = {}
    for _, learned in ipairs(snap.spells or {}) do
        slots[learned.name] = learned.slot
    end
    local found  = nil
    local stoked = stoking(snap)
    for _, choice in ipairs(fight.options(snap, NEUTRAL).heal) do
        if choice.hp > 0 and slots[choice.name] ~= nil and choice.mp <= M.spendable(snap) and fight.ready(snap, choice.name) and
            ((choice.delay or 0) <= 0 or stoked == false) then
            local enough = choice.hp >= deficit
            local better = found == nil or (enough and (found.hp < deficit or choice.mp < found.mp)) or (enough == false and found.hp < deficit and choice.hp > found.hp)
            if better then
                found = { slot = slots[choice.name], hp = choice.hp, mp = choice.mp }
            end
        end
    end
    return found
end

function M.opening(snap)
    local dry   = setmetatable({ self = setmetatable({ mp = 0 }, { __index = snap.self }) }, { __index = snap })
    local least = nil
    for _, choice in ipairs(fight.options(dry, NEUTRAL).strike) do
        if choice.damage > 0 and choice.mp > 0 then
            least = math.min(least or math.huge, choice.mp)
        end
    end
    return least
end

function M.least(snap)
    local least = M.opening(snap)
    for _, choice in ipairs(fight.options(snap, NEUTRAL).offense) do
        if choice.damage > 0 and choice.mp > 0 then
            least = math.min(least or math.huge, choice.mp)
        end
    end
    return least
end

-- A spell that spends all the mana there is (헬파이어) has no mana it needs: it is cast with what there is. Taken for
-- the strongest, its need was all the mana and the spare on top, never met, and two mages at 99 charged 308 times in
-- ten minutes at their start without a kill (offline 20261115-104514).
function M.prime(snap)
    local best = nil
    for _, choice in ipairs(fight.options(snap, NEUTRAL).offense) do
        local spell = magic.spells[choice.name]
        if choice.damage > 0 and choice.mp > 0 and choice.mp <= (snap.self.max_mp or 0) and (spell == nil or spell.drain ~= true) and (best == nil or choice.damage > best.damage) then
            best = choice
        end
    end
    return best ~= nil and best.mp + M.spare(snap) or 0
end

function M.spells(snap)
    local slots = {}
    for _, learned in ipairs(snap.spells or {}) do
        slots[learned.name] = learned.slot
    end
    local found = {}
    for name, slot in pairs(slots) do
        local data = magic.spells[name]
        if data ~= nil and data.role == "CHARGE" then
            found.charge = { slot = slot, mp = data.mp or 0, name = name }
        elseif data ~= nil and data.trigger == "MANA" and data.surge ~= nil then
            found.surge = { slot = slot, mp = data.mp or 0, name = name }
        end
    end
    return found
end

function M.charged(snap)
    local charge = fight.buffs(snap).charge
    return math.max(charge.floor, snap.self.hp - charge.cost)
end

-- The heals my crew gives come to me in my share of the blows they answer: the blows a cast brings me against those
-- each crewmate beside me takes (its posted peril). Counted as all mine, 진선 at the gate of 흉노족4- whose bars had
-- run dry charged beside the 흉노 on them, each counting on the heals of four poets struck as it was, down to a fifth
-- of their bars, and three died within 40s (online 20261120-221925, 22:22:14-52).
local function shared(snap, crew, burst)
    if crew == nil or burst <= 0 then
        return 0
    end
    local mine  = burst * 1000 / fight.cast(snap)
    local total = mine
    for _, member in ipairs(crew.members or {}) do
        total = total + (type(member.peril) == "table" and (member.peril.drain or 0) or 0)
    end
    return mine / total
end

-- The share of my death the blows bring before my next heal lands: the most the mobs that reach me by then deal within
-- a cast (battle.closing) past the hp given and what my crew's heals give back by then, and nothing while those hold
-- it. The mobs on someone else count where they strike whoever stands beside them (coming): left out, two 진선 among
-- five 흉노 that came for their 검황 charged at 47% and 54% of their bars, down to 100 hp, and the next blows ended them
-- (online 20261120-203417, 20:38:06-20:38:13). Weighed by exp(-cover/blows), a guard (금강불체) still bought a share of
-- death at hp five times the blows, for 600 mana a 3rd promotion poet does not miss (user 11-20: 금강불체 is the last
-- resort, cast first only where a blow after the charge could end me; otherwise a poet keeps its distance and charges).
-- The blows are counted as the flight counts them (flee DOOMED, two volleys past the hp and the heals ready), so a
-- charge never leaves me where the flight sends me off: weighed by one volley, a 진인 beside three 흉노 charged from
-- 751,200 to 351,200 hp, its 403,479 with the heals ready over their 304,115, and fled DOOMED to its home town 4.8s
-- later, its crew after it, five flights where there had been none (offline profile wmpp seed 2, 372-377s, run
-- 20261120-135048).
-- My next heal lands a cast after the charge and the wait to my next decision after a cast (measured, turn), never
-- sooner than the two casts the flight counts. Two casts alone (666ms) left out a 흉노 two tiles off, 750ms away, and
-- a 진선 charged to 100 hp with it coming; its next decision came 1.1s later, after the blow (online 20261121-035602,
-- 03:58:57).
local function mending(snap)
    local cast = fight.cast(snap)
    return math.max(2 * cast, cast + ((snap.pace or {}).turn or 0))
end

-- The heals my crew beside me can cast now, with the mana each holds: one heal each and the pace of them. Counted at
-- the pace each keeps up refilling with 공력증강, five poets of seven looked to heal each other 441,028 a second while
-- all of them were dry or charging, and one charged to 100 hp beside the 흉노 on it (online 20261121-035602 and
-- 045404; user 11-21). A heal on its delay is not one it can cast now: counted, two poets' 백호의희원 on their delays
-- covered a third at 84,784 hp for 2,217,000 (offline profile wppp seed 0, 245.9s, run 20261122-072527).
local function pace(member, choice)
    return choice.hp * 1000 / math.max(fight.cast(member), (choice.delay or 0) * 1000)
end

local function handy(crew, steady)
    local hp   = 0
    local rate = 0
    for _, member in ipairs(crew ~= nil and crew.members or {}) do
        local best = nil
        for _, choice in ipairs(fight.options(member, NEUTRAL).heal) do
            if choice.others and choice.hp > 0 and choice.mp <= (member.self.mp or 0) and fight.ready(member, choice.name) and
                (best == nil or (steady and pace(member, choice) > pace(member, best)) or (steady ~= true and choice.hp > best.hp)) then
                best = choice
            end
        end
        if best ~= nil then
            hp   = hp + best.hp
            rate = rate + best.hp * 1000 / math.max(fight.cast(member), (best.delay or 0) * 1000)
        end
    end
    return hp, rate
end

-- The mobs that come for me, as a tile counts them (spacing.besets): one that comes for me, one beside me that
-- cannot step toward the crewmate it comes for, and for a bot that keeps off the mobs any that strikes beside me. Weighed by every mob that seeks, a 3rd promotion poet counted the three
-- 흉노 on its warrior three tiles off as its own and charged on no tile within four of it (brain unit test; user
-- 11-20 and 11-21: a mob near me is not mine for being near).
local comings = setmetatable({}, { __mode = "k" })

local function coming(snap, query)
    if comings[snap] ~= nil then
        return comings[snap]
    end
    local taken = {}
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
        end
    end
    for _, member in ipairs(require("brain.policies.party").members(snap)) do
        if member.world.map == snap.world.map and member.world.x ~= nil then
            taken[member.world.x .. "," .. member.world.y] = true
        end
    end
    local spacing = require("brain.policies.spacing")
    local found   = {}
    for _, arrival in ipairs(require("brain.policies.battle").arrivals(snap, true)) do
        if spacing.besets(snap, query, arrival.mob, snap.world, taken) then
            table.insert(found, arrival)
        end
    end
    comings[snap] = found
    return found
end

-- The crew's heal that covers me before the blows land is the one each crewmate keeps up, its best heal by pace: a heal
-- held on a long delay of its own (백호의희원) goes to the striker that turns it into damage, not to me. Counted at its
-- whole amount, a 진선 at 4% of its bar beside a 흉노 had its death covered by its crewmate's 백호의희원 and its
-- 금강불체 priced at nothing, offered 433 times under 50% hp and cast 32 (online 20261202-020914).
local function windowed(snap, query, hp)
    local window    = mending(snap)
    local attackers = {}
    for _, arrival in ipairs(coming(snap, query)) do
        if arrival.at <= window then
            table.insert(attackers, { mob = arrival.mob, count = 1 })
        end
    end
    local burst = #attackers > 0 and fight.imminent(snap, attackers) or 0
    if burst <= 0 then
        return 0, hp
    end
    local crew = require("brain.policies.escort").present(snap, query)
    return burst, hp + handy(crew, true) * shared(snap, crew, burst)
end

function M.peril(snap, query, hp)
    local burst, cover = windowed(snap, query, hp)
    return burst > 0 and math.max(0, math.min(1, (2 * burst - cover) / burst)) or 0
end

-- A 공력증강 leaves me exposed where a blow before my next heal could end me at the hp it leaves (peril): a poet at
-- 2,052 hp and 87 mana charged beside its skeletons and died at once (offline WA+PO 세작 seed 1, 357s, user 11-18).
-- The hp it leaves climbs back at the pace my crew and I bring it back (party.regained, the crew's part shared), so
-- a mob that comes for me before it is back where it stands now meets less of it: exposed too where the blows of the
-- mobs come by then take two volleys past what is back by then, as peril weighs them. Weighed by the next heal alone,
-- a 진선 at 287,264 hp and 82% of its bar charged with three 흉노 four and five steps off, down to 100 hp, and the
-- three ended it 11s later (online 20261120-214242, 21:46:12-24). The hp climbs back only once my next heal lands
-- (mending), and the crew's part is what its mana in hand heals (handy): climbing from the charge at the pace the
-- crew keeps up refilling, a 진선 at 571,491 hp charged with a 흉노 beside it and five more within 2.25s, down to
-- 14%, and was ended 17s later (online 20261121-045404, 04:58:16).
local measured = setmetatable({}, { __mode = "k" })

-- Me as I stand once the 금강불체 on me has run out.
local function unguarded(snap)
    local left = {}
    for name, ms in pairs(snap.buff_left or {}) do
        local data = magic.spells[name]
        if data == nil or data.trigger ~= "EMERGENCY" then
            left[name] = ms
        end
    end
    return setmetatable({ buff_left = left }, { __index = snap })
end

M.unguarded = unguarded

-- The moments a 공력증강 cast now meets: the window before my next heal lands and each mob that comes for me before my
-- hp is back, each with the blows of a cast of the mobs come by then and the hp held then. Under 금강불체 no blow lands
-- until it has run out, so each moment comes no sooner than that, with the hp back by then: taken for no moment at all
-- while any of it was left, a 진선 charged under a 금강불체 with 2.7s to go and was ended at 7% of its bar as it ran out
-- (offline profile wrpp, run 20261127-033836; user 11-27: the guard's time left against the time the hp takes back).
local function moments(snap, query)
    if measured[snap] ~= nil then
        return measured[snap]
    end
    local found = {}
    if fight.buffs(snap).charge ~= nil then
        local guard    = fight.invincible(snap)
        local bare     = guard > 0 and unguarded(snap) or snap
        local left     = M.charged(snap)
        local escort   = require("brain.policies.escort")
        local crew     = escort.present(snap, query)
        local own      = math.max(0,
            require("brain.policies.party").regained(snap, query) - (crew ~= nil and crew.heal or 0))
        local _, heal  = handy(crew)
        local start    = mending(snap)
        local arrivals = coming(snap, query)
        local all      = {}
        for _, arrival in ipairs(arrivals) do
            table.insert(all, { mob = arrival.mob, count = 1 })
        end
        local regen        = own + heal * shared(snap, crew, #all > 0 and fight.imminent(snap, all) or 0)
        local back         = regen > 0 and start + (snap.self.hp - left) / regen * 1000 or math.huge
        local come         = {}
        local burst, cover = windowed(snap, query, left)
        if burst > 0 then
            table.insert(found, { burst = burst, held = cover })
        end
        for _, arrival in ipairs(arrivals) do
            local at = math.max(arrival.at, guard)
            if at > back then
                break
            end
            table.insert(come, { mob = arrival.mob, count = 1 })
            local blows = fight.imminent(bare, come)
            local part  = shared(snap, crew, blows)
            if blows > 0 then
                table.insert(found, { burst = blows, held = left + (own + heal * part) * math.max(0, at - start) / 1000 })
            end
        end
    end
    measured[snap] = found
    return found
end

-- The share of my death a 공력증강 cast now brings: the most any of those moments leaves short of two volleys.
-- A moment is a death as well where the blows outlast the hp it holds before a guard (금강불체) tried each cast takes:
-- every try failing until a cast's blows have taken the rest. With no guard to try, the fight, a heal or a flight is
-- weighed as before. Weighed by two volleys
-- alone, a 진선 left at 286,000 by a charge under four 흉노 that dealt 138,607 a cast was exposed to nothing, charged
-- twice so as its guard ran out and died (online 20261202-142509, 463.7-470.7s).
local function odds(snap)
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        if data ~= nil and data.role == "BUFF" and data.trigger == "EMERGENCY" and data.self ~= false then
            return fight.rolled(snap, learned.name, data.chance or 1)
        end
    end
    return 0
end

function M.exposure(snap, query)
    local worst = 0
    local odd   = odds(snap)
    for _, moment in ipairs(moments(snap, query)) do
        worst = math.max(worst, math.min(1, (2 * moment.burst - moment.held) / moment.burst))
        if odd > 0 then
            worst = math.max(worst, math.min(1, (1 - odd) ^ (math.max(0, moment.held - moment.burst) / moment.burst)))
        end
    end
    return worst
end

function M.cornered(snap, query)
    local worst = 0
    local odd   = odds(snap)
    for _, moment in ipairs(odd > 0 and moments(snap, query) or {}) do
        worst = math.max(worst, math.min(1, (1 - odd) ^ (math.max(0, moment.held - moment.burst) / moment.burst)))
    end
    return worst
end

function M.exposed(snap, query)
    return M.exposure(snap, query) > 0
end

-- How near a 공력증강 cast now comes to my death, for the price of a tile (spacing): each volley the hp held past the
-- first leaves it e-fold less. Priced by the share short of two volleys alone, a 진선 beside the 흉노 that came for it,
-- 186 hp past two of its volleys, saw its tile as safe as one out of reach and charged there (online 20261121-045404,
-- 04:58:16; user 11-21: a poet keeps out of danger, the thinner the margin the more it weighs).
function M.strain(snap, query)
    local worst = 0
    for _, moment in ipairs(moments(snap, query)) do
        worst = math.max(worst, math.exp(-math.max(0, moment.held - moment.burst) / moment.burst))
    end
    return worst
end

local rated = setmetatable({}, { __mode = "k" })

-- Asked of one snapshot dozens of times a decision: every fight worked out asks what comes back meanwhile.
function M.rates(snap)
    local known = rated[snap]
    if known ~= nil then
        return known
    end
    local buffs = fight.buffs(snap)
    local max   = snap.self.max_mp or 0
    local mp    = 0
    local cast  = fight.cast(snap) / 1000
    if buffs.charge ~= nil then
        local gain   = buffs.charge.chance * max - buffs.charge.mp
        local mend   = M.heal(snap)
        local eating = M.bite(snap, "hp") / cast
        local paid   = buffs.charge.chance * buffs.charge.cost
        local back   = 0
        local time   = cast
        if mend ~= nil and mend.hp > 0 then
            back = paid / mend.hp * mend.mp
            time = cast * (1 + paid / mend.hp)
        elseif eating > 0 then
            time = cast + paid / eating
        end
        mp = math.max(mp, math.max(0, gain - back) / time)
    end
    if buffs.surge ~= nil then
        mp = math.max(mp, buffs.surge.rate * max)
    end
    -- Each heal comes back at its cast or the delay before it comes back, whichever is longer, as its price counts it
    -- (value.vigor), and the one that brings back the most a second is the pace. Taken from the strongest heal at
    -- every cast, a 진선 with 백호의희원 on its delay saw its hp come back 5,656,667 a second, charged from 99% and 95% of
    -- its bar down to 100 and 4,087 hp with 흉노 two tiles off, and was ended by them; it healed itself with
    -- 봉황의기원 30,000 at a time (online 20261121-075256, 07:56:38-48).
    local hp = 0
    for _, heal in ipairs(fight.options(snap, NEUTRAL).heal) do
        if heal.hp > 0 then
            local time = math.max(fight.cast(snap), (heal.delay or 0) * 1000)
            local pace = heal.mp <= 0 and heal.hp * 1000 / time or heal.hp * math.min(1000 / time, mp / heal.mp)
            hp         = math.max(hp, pace)
        end
    end
    known       = { hp = hp, mp = mp }
    rated[snap] = known
    return known
end

-- A strike drains the bar only while it is the one I cast: a 귀검 knows 필살검무 still, casts 백호검무 in its place
-- (60 mana, the more damage the more mana it holds) and was counted as draining its bar, so nothing was poured into it
-- (brain unit probe, rogue3; user 11-25: only a rogue whose strike is 필살검무 is left out of 공력주입).
local function draining(snap)
    local replaced = {}
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        for _, name in ipairs(data ~= nil and data.replaces or {}) do
            replaced[name] = true
        end
    end
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        if data ~= nil and data.role == "STRIKE" and (data.damage_mp or 0) > 0 and replaced[learned.name] ~= true then
            return true
        end
    end
    return false
end

M.draining = draining

-- The crewmates on my map that pour their mana into mine (공력주입) and fill their own again (공력증강). A bot that
-- charges its own bar is poured nothing (user 11-21).
function M.pourers(snap)
    local found = {}
    if M.spells(snap).charge ~= nil then
        return found
    end
    for _, member in ipairs(require("brain.policies.party").members(snap)) do
        local charge = member.self.ghost == false and member.world.map == snap.world.map and fight.buffs(member).charge or nil
        for _, learned in ipairs(charge ~= nil and charge.chance > 0 and member.spells or {}) do
            local spell = magic.spells[learned.name]
            if spell ~= nil and spell.role == "TRANSFER" then
                table.insert(found, member)
                break
            end
        end
    end
    return found
end

-- Beside a crewmate that pours, I keep my bar at the least, as a strike that drains it does: a pour fills only the
-- room the bar has, and when the next one comes is not mine to tell (user 11-25). Kept full with doses, a 검황 drank 131
-- of them in 72 minutes at a median 1,486 of its 1,516 mana while its three 진선 threw away a median 56,923 mana at each
-- of their eight 공력증강 a minute (offline profile wppp, run 20261124-114421).
function M.frugal(snap)
    return draining(snap) or #M.pourers(snap) > 0
end

-- The mana kept back is what lands a 공력증강 and what heals me first to where its cost leaves me above its floor: a
-- landed 공력증강 fills the mana and only then takes the hp (spell 4002), so the hp it costs is healed from the mana it
-- gave, and only the hp I lack now is mine to heal before it. Kept for the whole cost at any hp, a 진인 at full hp
-- never cast 백호의희원'첨' on three crewmates, which leaves it an eighth of its mana (user 11-17). Asked at an hp, it
-- is the mana kept back at that hp.
function M.spare(snap, hp)
    local buffs   = fight.buffs(snap)
    local opening = M.opening(snap) or 0
    if opening > 0 and draining(snap) then
        opening = math.max(opening, snap.self.mp or 0)
    end
    if buffs.charge == nil or buffs.charge.chance <= 0 then
        return opening
    end
    local mend  = M.heal(snap)
    local back  = 0
    local short = math.max(0, math.min(snap.self.max_hp, buffs.charge.cost + buffs.charge.floor) - (hp or snap.self.hp))
    if mend ~= nil and mend.hp > 0 then
        back = short / mend.hp * mend.mp
    end
    return math.max(opening, buffs.charge.mp / buffs.charge.chance + back)
end

function M.ceiling(snap)
    if draining(snap) then
        return math.min(snap.self.max_mp or 0, M.opening(snap) or 0)
    end
    return snap.self.max_mp or 0
end

function M.ignition(snap)
    local buffs = fight.buffs(snap)
    if buffs.charge == nil or buffs.charge.chance <= 0 then
        return M.opening(snap) or 0
    end
    return math.max(M.opening(snap) or 0, buffs.charge.mp)
end

function M.stranded(snap)
    local heal = M.heal(snap)
    if heal ~= nil and heal.hp > 0 and heal.mp <= (snap.self.mp or 0) then
        return false
    end
    local charge = fight.buffs(snap).charge
    if heal ~= nil and heal.hp > 0 and charge ~= nil and charge.mp <= (snap.self.mp or 0) and charge.cost < snap.self.hp then
        return false
    end
    if heal ~= nil and heal.hp > 0 and #M.doses(snap, "mp") > 0 then
        return false
    end
    local blow = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and fight.hits(mob) and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
            blow = math.max(blow, fight.blow(snap, mob))
        end
    end
    for _, dose in ipairs(M.doses(snap, "hp")) do
        if dose.amount > blow then
            return false
        end
    end
    return true
end

function M.sustains(snap)
    return M.rates(snap).mp > 0 or #M.doses(snap, "mp") > 0
end

function M.potable(snap)
    if M.rates(snap).mp > 0 then
        return false
    end
    local options = fight.options(snap, NEUTRAL)
    local needed  = false
    for _, kind in ipairs({ "offense", "strike" }) do
        for _, choice in ipairs(options[kind]) do
            needed = needed or (choice.damage > 0 and choice.mp > 0)
        end
    end
    if needed == false then
        return false
    end
    for name, shop in pairs(shops) do
        local effect = items[name]
        if effect ~= nil and M.restored(snap, effect, "mp") > 0 and shop.price <= (snap.self.money or 0) then
            return true
        end
    end
    return false
end

function M.bite(snap, kind)
    local doses = M.doses(snap, kind)
    return math.max(#doses > 0 and doses[#doses].amount or 0, M.purchasable(snap, kind))
end

-- Points got back per second by eating or drinking the best dose in the bag, one dose a cast; the server's own
-- recovery is counted apart (natural). Over a
-- horizon (a lap, which the bag is stocked for and nothing refills before) the bag gives no more than all it holds
-- spread across it: counted a dose a cast, 100 빨간시약 a 검황 carries for a 68-minute lap came out 0.5M hp a second,
-- dwarfed the 78k its two 진인 heal, and it drank them all in its first two minutes to strike at full hp (offline
-- profile wrpp, user 11-17: no 백호참 once they were gone). The horizon is the whole lap whatever of it has passed, so
-- what it gives falls with what is left in the bag: counted as the lap left, a crew still hunting past the lap its
-- plan foresaw had no horizon left and drank as freely as before (online 192020, laps of 80s and less).
function M.refilling(snap, kind, horizon)
    local doses = M.doses(snap, kind)
    local rate  = (#doses > 0 and doses[#doses].amount or 0) * 1000 / fight.cast(snap)
    if (horizon or 0) <= 0 then
        return rate
    end
    local stock = 0
    for _, dose in ipairs(doses) do
        stock = stock + dose.amount * dose.count
    end
    return math.min(rate, stock / horizon)
end

-- The hp the server gives back by itself a second (stat::recover). With no hp sold to bots it is the way back left to
-- one with no heal of its own or of a crewmate's, so its hp is priced by the wait for it. It was never counted while
-- shops sold hp, as waiting for it stalled bots for minutes when a bite was a walk away.
function M.natural(snap)
    local rule = balance.recovery.hp
    return (snap.self.max_hp or 0) * rule.rate * (100 + (snap.self.regen or 0)) / 100 * 1000 / rule.every
end

function M.useful(amount, deficit, top)
    local restored = math.min(deficit, amount)
    return restored - (math.min(amount, top) - restored)
end

local sold = nil

-- What shops sell that restores, cheapest first: the best a purse affords is asked for every fight worked out,
-- and most of what shops sell restores nothing.
local function wares()
    if sold == nil then
        sold = {}
        for name, shop in pairs(shops) do
            local effect = items[name]
            if effect ~= nil then
                table.insert(sold,
                    { price = shop.price, effect = effect, uses = shop.uses or 1, capacity = shop.capacity or 1 })
            end
        end
        table.sort(sold, function(left, right)
            return left.price < right.price
        end)
    end
    return sold
end

-- Shops sell a bot only the points it restocks (data.restocked): hp is not one of them, as hunting goes on without
-- hp supplies (user 11-19), and a bot that weighed the hp a shop sells bought 빨간시약 for every strike it struck.
function M.purchasable(snap, kind)
    local best  = 0
    local money = snap.self.money or 0
    for _, ware in ipairs(data.restocked[kind] and wares() or {}) do
        if ware.price > money then
            break
        end
        best = math.max(best, M.restored(snap, ware.effect, kind))
    end
    return best
end

function M.carriable(snap, kind)
    local best  = 0
    local money = snap.self.money or 0
    for _, ware in ipairs(data.restocked[kind] and wares() or {}) do
        if ware.price > money then
            break
        end
        best = math.max(best, M.restored(snap, ware.effect, kind) * ware.uses * ware.capacity)
    end
    return best
end

function M.reserve(snap)
    return (M.sustains(snap) or M.purchasable(snap, "mp") > 0) and "REFILL" or "DRY"
end

-- The self buffs a fight model counts as kept up, cheapest first, with the mana a second each costs to keep: of
-- buffs that exclude one another only the strongest is kept, as the bot casts (buff.best). Counted free, they made a
-- rogue's plan the same with its mana refilled or dry, and no plan ever priced the 이중공격 it kept up.
function M.upkeeps(snap)
    local learned = {}
    for _, spell in ipairs(snap.spells or {}) do
        learned[spell.name] = true
    end
    local found = {}
    for _, spell in ipairs(snap.spells or {}) do
        local data = magic.spells[spell.name]
        if data ~= nil and data.role == "BUFF" and data.self ~= false and data.trigger == nil and fight.valued(spell.name) and type(data.mp) == "number" and data.mp > 0 and (data.buff_time or 0) > 0 then
            local rate    = (data.boost or {}).damage_rate or 0
            local blocked = false
            for _, other in ipairs(data.excludes or {}) do
                local rival = magic.spells[other]
                blocked     = blocked or (learned[other] == true and rival ~= nil and ((rival.boost or {}).damage_rate or 0) > rate)
            end
            if blocked == false then
                table.insert(found, { name = spell.name, cost = data.mp / data.buff_time })
            end
        end
    end
    table.sort(found, function(left, right)
        return left.cost < right.cost or (left.cost == right.cost and left.name < right.name)
    end)
    return found
end

function M.upkeep(snap)
    local total = 0
    for _, entry in ipairs(M.upkeeps(snap)) do
        total = total + entry.cost
    end
    return total
end

return M
