local magic    = require("brain.data.spells")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local value    = require("brain.policies.value")

local M = {}

local function guard(snap)
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        if data ~= nil and data.role == "BUFF" and data.trigger == "EMERGENCY" and data.self ~= false then
            return learned, data
        end
    end
    return nil, nil
end

function M.cast(snap, query)
    local learned, data = guard(snap)
    if learned == nil or combat.can_cast(snap) == false or (snap.self.mp or 0) < (data.mp or 0) or combat.invincible(snap) > 0 then
        return nil
    end
    return { kind = ACTION.CAST, slot = learned.slot, roll = learned.name }
end

-- A guard (금강불체) spares me every blow while it lasts, so it is worth, at its odds, the death it keeps off, the
-- share of my death a blow brings before my next heal (recovery.peril), and the hp the mobs beside me would take
-- meanwhile at what that hp costs to win back, less the mana it spends hit or miss. Priced by the death alone, a 진선
-- with two 흉노평민 beside it and no tile to step to healed on at 64% and charged to 14%, its guard worth nothing
-- (offline profile wppp seed 0, 244.6-245.9s, run 20261122-072527; user 11-22: a poet that cannot keep its distance
-- guards). With no blow on me it is worth nothing.
function M.worth(snap, query, action)
    local learned, data = guard(snap)
    if learned == nil then
        return nil
    end
    local peril   = recovery.peril(snap, query, snap.self.hp)
    local spacing = require("brain.policies.spacing")
    local open    = math.max(0, (data.buff_time or 0) * 1000 - combat.invincible(snap))
    local blows   = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and (mob.speed or 0) > 0 and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 and spacing.besets(snap, query, mob, snap.world, {}) then
            local _, high = combat.spread(snap, mob)
            blows         = blows + high * open / mob.speed
        end
    end
    -- A mob that comes for me lands its blows for what is left of the guard once it is beside me: counted only once
    -- beside me, the 흉노 three tiles off coming for a 진선 about to charge to 38% left its guard worth nothing, and the
    -- 흉노 struck it for 20s once it came (online 20261122-131356, 13:17:05-25).
    for _, arrival in ipairs(require("brain.policies.battle").arrivals(snap, true)) do
        local mob = arrival.mob
        if (mob.speed or 0) > 0 and arrival.at < open and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) > 1 and spacing.comes(snap, query, mob, snap.world, {}) then
            local _, high = combat.spread(snap, mob)
            blows         = blows + high * (open - arrival.at) / mob.speed
        end
    end
    if peril <= 0 and blows <= 0 then
        return -math.huge
    end
    local worth  = value.baseline(snap, query)
    local mana   = value.spend(snap, query, nil)
    local chance = combat.rolled(snap, learned.name, data.chance or 1)
    -- Put off a cast, the blows of the mobs beside me take a cast's worth of my hp, and every try after it may fail
    -- until they have taken the rest: that is the share of my death a try now keeps off when it lands. Weighed by the
    -- blows of two volleys alone, a 진선 at 38% under four 흉노 that dealt 138,607 a cast saw no death in its guard,
    -- cursed a mob instead and died within seconds of its guard running out, twice in a run (online 20261202-073451,
    -- 405.8-408.8s and 485.7-487.5s; brain unit probe, profile poet4; user 12-02: a guard run out is cast again at once).
    local burst  = require("brain.policies.battle").burst(snap)
    local later  = 0
    if burst > 0 then
        later = math.min(1, (1 - chance) ^ (math.max(0, snap.self.hp - burst) / burst))
    end
    return chance * (math.max(peril, later) * party.death(snap, query, snap, worth) + blows * value.vigor(snap, query, worth, mana)) - (data.mp or 0) * mana
end

-- A 공력증강 is cast under a 금강불체 when the guard is worth the death and the blows it keeps off at the hp the charge
-- leaves (user 11-18: the poet knows the charge is dangerous before it casts it; user 11-21: the guard first where the
-- charge leaves the hp low). Every charge asks it here, whichever need casts it.
function M.charging(snap, query)
    local left = setmetatable({ self = setmetatable({ hp = recovery.charged(snap) }, { __index = snap.self }) },
        { __index = snap })
    return M.worth(left, query, nil)
end

return M
