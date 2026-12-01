local tree     = require("brain.tree")
local defend   = require("brain.tasks.defend")
local restore  = require("brain.trees.restore")
local support  = require("brain.trees.support")
local survive  = require("brain.trees.survive")
local gather   = require("brain.tasks.gather")
local kite     = require("brain.tasks.kite")
local sweeping = require("brain.tasks.sweep")
local together = require("brain.trees.together")
local rest     = require("brain.tasks.rest")
local traffic  = require("brain.policies.traffic")

local choose, when, act, pick = tree.select, tree.when, tree.act, tree.pick

local function steady(snap, facts)
    return rest.low(snap, facts) == false
end

local function hold()
    return { kind = ACTION.HOLD }
end

return when(defend.attacked, when(defend.holds_ground, choose({
    when(gather.grouped, choose({
        tree.only(support.urgent, sweeping.spares),
        when(steady, when(gather.parted, when(gather.on_ground, when(gather.can_move, together.rejoin)))),
    })),
    -- Under blows the one that plans an area cast answers them by its plan, with no strike of its hp among the
    -- answers: its life, its bar and its crew are weighed against the plan as against any fight. With none of them
    -- to take it waits rather than fight on: let through to the fight while a step of the plan a mob had barred kept
    -- the plan's task off, a 검성 that had drawn 16 흉노 cast 포효검황 from the fight at once, with no 진백호령, 파력무참
    -- or curse laid, and ended two of them (online 20261130-081231, 08:13:48).
    when(sweeping.planned, choose({
        pick({
            pick({ survive.flee, survive.guard, survive.cover }, tree.compared, "survive"),
            pick({ restore.recover, restore.thirst, restore.refill }, tree.compared, "mend"),
            tree.only(support.care, sweeping.spares),
            act("FIELD", tree.fought(sweeping.step), "sweep", sweeping.worth),
        }, tree.compared, "sweep"),
        act("REST", hold, "await_plan"),
    }), "sweep"),
    pick({
        pick({ survive.flee, survive.guard, survive.cover }, tree.compared, "survive"),
        pick({ restore.recover, restore.thirst, restore.refill }, tree.compared, "mend"),
        support.care,
        pick({
            when(kite.none, act("FIELD", gather.step_off, "step_off", gather.step_worth)),
            -- My step of a plan is one of my answers to the blows: every bot of the plan waits on it. Left to the
            -- plan's own turn after this fight, a poet struck by the 칼든해골 beside it swung back on its turn to step
            -- out of its rogue's way, and a struck bot kept its crew waiting on its step for up to 18% of a poet's
            -- time (brain unit test; online runs of 20261116).
            when(traffic.planned,
                when(traffic.stepping, act("TRAFFIC", traffic.follow, "plan_step", gather.plan_worth))),
        }, tree.compared, "place"),
        act("DEFEND", tree.fought(defend.strike_back), "attack", defend.value),
    }, tree.compared, "weigh"),
    -- With nothing above worth doing, what is left for a hurt bot beside its healer is the wait for a heal, and the
    -- blows land whether it strikes back or stands: a warrior at 1,884 of 5,607 hp, whose own fight with one fox
    -- weighed as a loss beside its stronger mage, stood under three for 28s (offline WA+MA seed 5, 580-610s, run
    -- 04:58; user: struck and doing nothing is a bug).
    when(restore.awaiting, act("DEFEND", tree.fought(defend.strike_back), "strike_awaiting")),
})), "attacked")
