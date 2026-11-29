local data     = require("brain.data.combat")
local combat   = require("brain.policies.combat")
local escort   = require("brain.policies.escort")
local recovery = require("brain.policies.recovery")
local thirst   = require("brain.policies.thirst")
local tree     = require("brain.tree")
local rest     = require("brain.tasks.rest")
local guard    = require("brain.tasks.guard")

local choose, when, act, pick = tree.select, tree.when, tree.act, tree.pick

local function healing(snap, facts, action)
    return rest.worth(snap, facts, action, true)
end

local function refueling(snap, facts, action)
    return math.max(0, rest.worth(snap, facts, action, false))
end

local function alive(snap)
    return snap.self.ghost == false
end

local function below_shrine_limit(snap)
    return snap.self.hp <= data.shrine.limit
end

local function wounded(snap)
    return snap.self.hp < snap.self.max_hp
end

local function near_shrine(snap, facts)
    return rest.shrine_near(snap, facts)
end

local function has_charge(snap)
    return recovery.spells(snap).charge ~= nil
end

local function can_cast_mana(snap)
    return recovery.least(snap) ~= nil and (snap.self.mp or 0) < recovery.ceiling(snap)
end

local function below_charge_cost(snap)
    return (snap.self.mp or 0) < recovery.spells(snap).charge.mp
end

local function lacks_prime(snap, facts)
    return recovery.free(snap) < recovery.prime(snap) + escort.margin(snap, facts)
end

local function guarding(snap, facts)
    return guard.charging(snap, facts)
end

local function guard_pays(snap, facts)
    local value = guarding(snap, facts, nil)
    return value ~= nil and value > 0
end

-- Every 공력증강 goes through here, whichever need casts it: first the 금강불체 that pays at the hp it leaves, then the
-- charge. Guarded only where the bar was refuelled to heal (refuel), a 진선 that emptied its bar into 백호의희원'첨
-- charged it back (refill) at full hp to 38% with a 흉노 coming for it from three tiles off, was struck for 20s and
-- died (online 20261122-131356, 13:17:05-25; user 11-21: the guard before the charge that leaves the hp low).
-- The guard is the first step of the charge, so it is weighed as the charge is: weighed as a guard alone, a 진선 whose
-- 백호의희원'첨 emptied its bar healed its dying warrior a little at a time instead (brain unit test; user 11-21: a bar
-- emptied by a heal is charged at once).
-- After the guard and before the charge goes the pour of what is left in my bar into a crewmate (aid.pour): the
-- charge throws that mana away, so the pour is a step of the charge and is weighed as the charge is.
-- The charge goes in beside the mobs too, its blows priced where it is weighed (rest.worth): held for a tile out of
-- their reach, a 도사 among the 일본밀정 of 부여비밀세작의집 cast a 금강불체 it failed from its last 949 mana, could
-- neither cast it again nor charge, and fled at 79% of its bar with three beside it (online 20261128-132449,
-- 13:28:26-28; user 11-28: 공력증강 with mobs about all the same).
local function charge_worth(snap)
    return snap.given.worth
end

local guard_first = act("GUARD", guard.cast, "guard_charge", charge_worth)
local pour_first  = act("AID", function(snap, facts)
    return require("brain.tasks.aid").pour(snap, facts)
end, "pour_charge", charge_worth)

local function guarded(charge)
    return tree.given(charge, choose({
        when(guard_pays, guard_first, "guard_pays"),
        choose({ pour_first, tree.source("cast") }),
    }), charge.name or "charge")
end

local function can_heal(snap)
    return recovery.heal(snap) ~= nil
end

local function has_mana_dose(snap)
    return #recovery.doses(snap, "mp") > 0
end

local function under_spend(snap, facts)
    return (snap.self.mp or 0) < rest.mana_need(snap, facts)
end

local refuel = when(can_cast_mana, choose({
    when(has_charge, choose({
        when(below_charge_cost, when(has_mana_dose, act("REST", rest.sip, "drink", refueling))),
        when(lacks_prime, choose({
            when(combat.can_cast, guarded(choose({
                when(can_heal, act("REST", rest.charge, "charge_to_heal", refueling)),
                act("REST", rest.charge, "charge", refueling),
            }))),
        })),

    }), "charging"),
    when(function(snap)
        return has_charge(snap) == false
    end, when(under_spend, choose({
        when(combat.can_cast, when(rest.surge_ready, act("REST", rest.cast_surge, "surge", refueling))),
        when(has_mana_dose, act("REST", rest.drink, "drink", refueling)),
    })), "drinking"),
}), "refuel")

local function has_edible(snap, facts)
    return #rest.edible(snap, facts) > 0
end

local function no_death_record(snap)
    return snap.record.death == nil
end

local function go_shrine(snap, facts)
    return rest.go_shrine(snap, facts)
end

local function healer_beside(snap, facts)
    return rest.mending(snap, facts) > 0
end

local function await_heal()
    return { kind = ACTION.HOLD }
end

local cure = when(combat.can_cast,
    when(rest.cure_helps, when(rest.cure_beats_food, act("REST", rest.cast_cure, "cure", healing))))
local food = when(has_edible, act("REST", rest.eat, "eat", healing))
-- The walk to the shrine leaves where I stand for a town, so it is mine only with no crew hunting with me: alone, or
-- off the hunting floors while my crew services in town. Taken on the hunt, a 진선 its 공력증강 had left at 100 hp
-- jumped to town by 귀환 in the middle of a fight, and its 검성 died beside the other 진선 alone (online
-- 20261128-162703, 16:29:52-16:30:35, and 20261128-171951, 17:22:01-30; user 11-29: a member never leaves its crew on
-- the hunt, least of all to heal itself).
local function crewless(snap)
    return #(snap.party or {}) == 0 or
        (snap.record.memory.servicing ~= nil and require("brain.policies.ground").floor_at(snap.world.map) == nil)
end

local shrine = when(below_shrine_limit, when(no_death_record, when(crewless,
    act("REST", go_shrine, "to_shrine", healing))))

-- The ways to recover are weighed against each other instead of taken in a fixed order, and the walk to the
-- shrine costs its time like anything else (job gather_offering: 135s for 6 hp). Natural regeneration is
-- never one of them: it is a bonus of the server, and waiting for it stalled bots for minutes.
local mend = pick({
    cure,
    food,
    shrine,
    -- No walking to a crewmate to be healed: outside the ground each member recovers on its own (its
    -- cure or food), and inside the group is already together.
    when(healer_beside, act("REST", await_heal, "await_heal", healing)),
}, tree.compared, "mend")

-- Where I can strike back, the heal comes while I strike and waiting for it adds nothing: a warrior at 1,414 of
-- 4,769 hp stood still for 7s under four skeletons, valuing the wait at the whole hp it missed, while its poet
-- cast 공력증강 for the mana to heal it, and died (offline profile 63+65 stage supply seed 5, 701-708s, run 03:20).
local self_mend = pick({ cure, food, shrine }, tree.compared, "mend")

-- With nothing else left to do, the best way to recover is taken even when it would not pay on its own, since
-- the other choice is standing still: a 1 hp level-5 bot 20 tiles from the shrine stood for good because its
-- cheap death made the 5s walk look too dear (state pure 10).
local function best(_, _, found)
    return found.worth
end

local M = {}

M.guarded = guarded

M.recuperate = when(alive, when(rest.low, pick({ cure, food, shrine }, best, "recuperate")), "recuperate")

function M.mendable(snap, facts)
    return rest.holds(snap, facts) and tree.run(mend, snap, facts) ~= nil
end

function M.awaiting(snap, facts)
    return rest.low(snap, facts) and healer_beside(snap, facts)
end

local function restoring(mending)
    return when(alive, choose({
        when(below_shrine_limit, when(wounded, when(near_shrine, act("REST", rest.thank, "thank", healing)))),
        when(rest.holds, choose({
            when(combat.can_cast,
                when(rest.cure_helps,
                    when(rest.cure_beats_food,
                        when(rest.cure_leaves_prime, act("REST", rest.cast_cure, "cure_first", healing))))),
            when(has_edible, act("REST", rest.eat, "eat_first", healing)),
            -- A cure that would leave less mana than the strongest attack needs is still weighed against a charge
            -- first, not skipped for it: a poet keeping 597 mp for 지진 charged under three skeletons instead of
            -- healing itself, and the failed charges left it at 918 hp (WA+PO 세작 seed 0, 282-283s). Only a charge
            -- is weighed so, as it is paid in hp; weighed against a drink, a warrior under four 흑령 cast a 50 hp
            -- cure and drank 동동주 for its mana by turns instead of fighting (offline solo seed 101, 641s).
            when(combat.can_cast, when(has_charge, when(rest.cure_helps,
                pick({ act("REST", rest.cast_cure, "cure_over_refuel", healing), refuel }, tree.compared, "replenish")))),
        })),
        refuel,
        when(rest.holds, mending),
    }), "restore")
end

M.restore = restoring(mend)

-- A 공력증강 cast before the bar runs out, for the skills that wait on the bar (thirst): weighed against what else I
-- would do now, as the empty bar's charge (refuel) is not.
local function thirsty(snap, facts)
    local found = thirst.charge(snap, facts)
    return found ~= nil and found > 0
end

local function quenching(snap, facts, action)
    return thirst.charge(snap, facts) or 0
end

M.thirst = when(combat.can_cast, when(thirsty, guarded(act("REST", rest.charge, "charge_thirst", quenching))), "thirst")

local function refilling(snap, facts)
    return thirst.refill(snap, facts) ~= nil
end

local function refilled(snap, facts, action)
    return thirst.refill(snap, facts)
end

M.refill = when(combat.can_cast, when(refilling, guarded(act("REST", rest.charge, "refill", refilled))), "refill")

M.recover = restoring(self_mend)

return M
