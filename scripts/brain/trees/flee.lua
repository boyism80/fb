local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local danger   = require("brain.policies.danger")
local escort   = require("brain.policies.escort")
local recovery = require("brain.policies.recovery")
local tree     = require("brain.tree")
local escape   = require("brain.tasks.escape")

local choose, when, act = tree.select, tree.when, tree.act

local M = {}

local function flee(cause, mob_of, chance_of)
    return act("ESCAPE", function(snap, facts)
        return escape.flee(snap, facts, mob_of(snap, facts), cause)
    end, cause, function(snap, facts)
        return escape.worth(snap, facts, mob_of(snap, facts), chance_of(snap, facts), cause)
    end)
end

local function certain()
    return 1
end

-- Any member's flight makes the rest leave too: the ground was chosen for the whole group, so whoever
-- stays is alone on it. This used to apply only on floors of the current plan, so a group already
-- walking out toward a newly planned ground (trio rooted, 754s) let the fleer go alone while the other
-- two stayed. Whether the flight concerns me is decided by crew_notice (same ground, after my entry).
local function crew_notified(snap, _facts)
    return escape.crew_notice(snap) ~= nil
end

local function notice_mob(snap)
    return { name = escape.crew_notice(snap).name }
end

local function not_fleeing_myself(snap)
    return escape.fleeing_here(snap) == nil
end

local function can_walk_now(snap)
    local blocked = snap.record.memory.blocked
    return type(blocked) ~= "table" or blocked.map ~= snap.world.map or
        snap.now - blocked.at >= require("brain.policies.combat").cast(snap)
end

local function fatal_mob(snap, facts)
    return danger.fatal(snap, facts)
end

local function fatal_near(snap, facts)
    return fatal_mob(snap, facts) ~= nil
end

local function unrecoverable(snap, facts)
    return escape.recoverable(snap, facts, fatal_mob(snap, facts)) == false
end

local function off_plan(snap, facts)
    return escape.planned(snap, facts, fatal_mob(snap, facts)) == false
end

local function not_passing(snap, facts)
    return escape.passing(snap, facts, fatal_mob(snap, facts)) == false
end

local function fatal_chance(snap, facts)
    return danger.chance(snap, facts, fatal_mob(snap, facts), math.huge)
end

local function struck(snap)
    return battle.pressed(snap)
end

-- What the crew heals me within one cast stands with the hp I have, as it does when a fight is weighed
-- (battle.estimate). Told only whether a healer stood near, two mages healing each other 500 a cast never fled the
-- 일본밀정 that struck them for a thousand, and one of them died in every seed (offline watch mages, run 18:20).
local function cover(snap, facts)
    return snap.self.hp + escort.ready(escort.present(snap, facts), combat.cast(snap))
end

local function burst_lethal(snap, facts)
    local burst = battle.burst(snap)
    return burst > 0 and cover(snap, facts) <= burst
end

local function cannot_lift(snap)
    return escape.can_lift(snap) == false
end

local function hitter_near(snap)
    return escape.adjacent_hitter(snap) ~= nil
end

local function hemmed_in(snap, facts)
    return escape.hemmed(snap, facts) ~= nil
end

local function doom(snap, facts)
    local burst = battle.burst(snap)
    if burst <= 0 then
        return 0
    end
    local pick = battle.choose(snap, facts, escape.adjacent_hitter(snap), true)
    return (pick ~= nil and pick.safest or 0) * math.max(0, math.min(1, (2 * burst - cover(snap, facts)) / burst))
end

local function doomed(snap, facts)
    return doom(snap, facts) > 0
end

local function below_outrun(snap, facts)
    return cover(snap, facts) <= escape.outrun_need(snap, facts)
end

local function stranded(snap)
    return recovery.stranded(snap)
end

local function unraised(snap, facts)
    return require("brain.policies.raise").covered(snap, facts) == false
end

local beset = when(unraised, when(struck, when(hitter_near, choose({
    when(burst_lethal, when(cannot_lift, flee("IMMINENT", escape.adjacent_hitter, certain))),
    when(doomed, flee("DOOMED", escape.adjacent_hitter, doom)),
    when(stranded, when(below_outrun, flee("STRANDED", escape.adjacent_hitter, certain))),
}))))

-- A crewmate's flight calls me out to the entrance the group meets at (escape.flee), and my own life at stake under
-- the blows on me sends me out at once first, to any town, as the call did when it went to any town in haste: put
-- after the call, the walk to the entrance would stand for the flight that doom asks for.
local called = choose({ beset, flee("CREW", notice_mob, certain) })

M.notified = when(escape.able, when(crew_notified, when(not_fleeing_myself, when(can_walk_now, called))), "notified")

M.flee = when(escape.able, choose({
    when(crew_notified, called),
    when(fatal_near,
        when(unraised, when(unrecoverable, when(off_plan, when(not_passing, flee("FATAL", fatal_mob, fatal_chance)))))),
    beset,
    -- A jump out of a spot I am shut in at leaves the floor and my crew as a flight does, so it is held where the crew
    -- raises its fallen (unraised): a 진선 beside its 검성 just fallen among 13 흉노 jumped to town by 귀환 0.2s after
    -- the fall at full hp, the other 진선 followed 8s later, and the 검성 left its corpse by 성황령 (online
    -- 20261128-195831, 20:08:46-20:09:00; user 11-29: no member leaves its crew on the hunt, no flight with 부활).
    when(unraised, when(hemmed_in, flee("HEMMED", escape.hemmed, certain))),
}), "flee")

return M
