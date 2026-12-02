local data    = require("brain.data.combat")
local battle  = require("brain.policies.battle")
local combat  = require("brain.policies.combat")
local escort  = require("brain.policies.escort")
local failure = require("brain.policies.failure")
local party   = require("brain.policies.party")
local score   = require("brain.policies.score")
local aid     = require("brain.tasks.aid")
local field   = require("brain.tasks.field")
local value   = require("brain.policies.value")

local M = {}

local function attacker(snap, query)
    return battle.target(snap, query, function(mob)
        return battle.attacking(snap, mob) and battle.struck(snap, mob)
    end)
end

-- A mob beside me that aims at me is about to strike, struck yet or not, and where my guard (금강불체) can be cast it is
-- my fight already: a guard run out lets the next blows land before one of them has struck me. Taken for a fight only
-- once struck, two 진선 under three and four 흉노 healed their 검성 for the second after their guard ran out and died
-- within two seconds, at 38% and 52% of their bars (online 20261202-073451, 485.7-488.0s; user 12-02: a guard run out
-- is cast again at once).
local function beset(snap, query)
    if require("brain.tasks.guard").cast(snap, query) == nil then
        return nil
    end
    return battle.target(snap, query, function(mob)
        return battle.attacking(snap, mob)
    end)
end

local function fought(snap, query)
    return attacker(snap, query) or beset(snap, query)
end

function M.wanted(snap, query)
    return snap.self.ghost == false and attacker(snap, query) ~= nil
end

function M.propose(snap, query)
    return battle.propose(fought(snap, query))
end

local function barring(snap, query)
    return battle.target(snap, query, function(mob)
        return math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) <= 1
    end)
end

function M.walled_in(snap)
    local blocked = snap.record.memory.blocked
    return snap.self.ghost == false and type(blocked) == "table" and blocked.map == snap.world.map and snap.now - blocked.at < (snap.pace.swing or data.swing)
end

function M.barred(snap, query)
    return barring(snap, query) ~= nil
end

-- Clearing my way is a strike like any other: walled in beside a warrior that turns hp into damage, a poet cast
-- 화염주 to get out, spent the heal its mana was worth and drew the mob onto itself (261 of the 401 offline 화염주
-- of poets with 건곤대나이 warriors, run 21:08). It heals and is freed by its crew instead (hunt free_member).
function M.clear_path(snap, query)
    local found = barring(snap, query)
    if aid.net(snap, query, found) < 0 then
        return nil
    end
    return battle.propose(found)
end

function M.clear_worth(snap, query)
    local found = barring(snap, query)
    return found ~= nil and found.choice.value or nil
end

local function passing(snap, query, mob, fight)
    local plan = party.plan(snap, query)
    if plan == nil or failure.remaining(snap, "FIELD") ~= 0 or field.wanted(snap, query) == false then
        return false
    end
    local blocked = snap.record.memory.blocked
    if type(blocked) == "table" and snap.now - blocked.at < fight.time then
        return false
    end
    if plan.gate == snap.world.map then
        return false
    end
    for _, floor in ipairs(plan.floors) do
        if floor.map == snap.world.map then
            return false
        end
    end
    return fight.time > (mob.speed or 0) and combat.gain(mob, snap) / math.max(fight.time, 1) * 1000 < plan.rate
end

local function backed(snap, query)
    local blow = score.capability(snap, query).blow
    local mine = math.max(blow.adjacent, blow.ranged)
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil and math.abs(member.world.x - snap.world.x) <= data.sight.x and math.abs(member.world.y - snap.world.y) <= data.sight.y then
            local theirs = score.capability(member, query).blow
            if math.max(theirs.adjacent, theirs.ranged) > mine then
                return true
            end
        end
    end
    return false
end

function M.value(snap, query)
    local found = fought(snap, query)
    local worth = value.baseline(snap, query)
    local fight = combat.outcome(snap, query, found.mob)
    if passing(snap, query, found.mob, fight) then
        return -1
    end
    -- Striking back only removes the danger of an attacker it ends within the window, so the danger counts in the
    -- share of the fight one cast takes. Counted in full, a poet beside a 18000 hp skeleton cast 화염주 (320) over
    -- healing the warrior whenever it was hit (online group, 14:45, 36 화염주 to 28 heals).
    -- A stronger crewmate fighting beside me kills the attacker anyway, so the same holds with no crew work to
    -- do: counted as a lone 52s fight to the death, the strike was worth the whole kill plus a sure death and a
    -- poet cast 화염주 whenever its warrior was full (online group, 16:08, 66 of 397 weighings). Stronger means
    -- the harder single blow, hp strikes included, whether it fights this moment or rests: by sustained spell
    -- damage a poet refilling with 공력증강 outranked its warrior's 건곤대나이, a resting warrior counted as no
    -- help, and the poet struck back for the whole kill (online group, 05:57, 25 of 83 strikes). Crew work alone
    -- does not share the attacker, as nobody else ends it then: counted shared for a warrior ten tiles off and out of
    -- sight, a poet under blows neither struck back nor got away (offline stage supply seed 18, 818-823s).
    local shared  = backed(snap, query)
    local window  = shared and combat.cast(snap) or fight.time
    local ignored = combat.lethal(snap, found.mob, window, snap.self.hp)
    local ended   = shared and math.min(1, window / math.max(fight.time, 1e-9)) or 1
    -- With a crew, a strike back is worth only its own share of the kill, net of its mana, and the mana of a poet is
    -- also the warrior's next heal: priced by its refill alone (6.6 a point) 화염주 beat every small heal, priced by
    -- the 건곤대나이 it fuels (about 45) it costs more than its share (online group, 16:08, 39 weighings). The fuel is
    -- priced on the mob I fight while the warrior rests too: priced by refill whenever it ate, 화염주 came out at
    -- 1455 over heals of 122-2293 (online group, 05:57, 58 of 83 strikes).
    local gain    = found.choice.value
    if shared then
        gain = math.min(gain, aid.net(snap, query, found))
        return gain + ignored * ended * party.death(snap, query, snap, worth)
    end
    return math.max(0, gain + ignored * ended * party.death(snap, query, snap, worth))
end

function M.attacked(snap, query)
    return snap.self.ghost == false and fought(snap, query) ~= nil
end

function M.holds_ground(snap, query)
    local found = fought(snap, query)
    return passing(snap, query, found.mob, combat.outcome(snap, query, found.mob)) == false
end

-- Striking back picks from the mobs on me: the crewmates keep themselves off theirs (차폐, 금강불체, the step off) and
-- one shut in is freed (hunt free_member), so a walk to theirs is time out of my fight (user 11-28: the rescue the
-- leader named came before the poets could keep themselves alive, and the striker's steps cost more than it saved).
-- One not beside me is struck within the crew's reach, as any fight is (field.target): a warrior chased a mob that fled
-- its blows 35 tiles round a wall, out of sight of its poet that three others held (offline WA63+PO65 seed 1, 793-806s,
-- run 19:45).
-- A mob in my way comes first (hunt rescue): one I cannot walk to is struck from afar for its share of the rescue alone
-- while that strike is worth nothing of its own, and ending the mob beside me and then that one takes less time. Ringed
-- by three 불여우 it ends in one 필살검무 each, a rogue cast 백열장, 280 a cast, 187 times in two minutes at the mobs on
-- its poet, 34 kills against 56 (offline RO+PO seed 2, 360-480s, run 20261123-011017 against 012257).
function M.strike_back(snap, query)
    local found = battle.target(snap, query, function(mob)
        local beside = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) <= 1
        return battle.attacking(snap, mob) and battle.struck(snap, mob) and (beside or escort.tethered(snap, query, mob.x, mob.y, function()
            return field.walking(snap, query, mob)
        end))
    end) or beset(snap, query)
    if found == nil then
        return nil
    end
    local afar = found ~= nil and found.distance > 1 and found.choice.approach ~= true and found.choice.value < 0
    local gate = afar and barring(snap, query) or nil
    if gate ~= nil and aid.net(snap, query, gate) >= 0 then
        local left  = (found.mob.hp or 0) * (found.mob.ratio or 1)
        local dealt = found.choice.damage or 0
        local blows = dealt > 0 and left / dealt * found.choice.time or math.huge
        local close = combat.outcome(snap, query, gate.mob).time + (snap.pace.step or data.walk) + combat.outcome(snap, query, found.mob).time
        if close < blows then
            return battle.propose(gate)
        end
    end
    return battle.propose(found)
end

return M
