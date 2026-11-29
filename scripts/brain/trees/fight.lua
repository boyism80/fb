local tree     = require("brain.tree")
local defend   = require("brain.tasks.defend")
local restore  = require("brain.trees.restore")
local support  = require("brain.trees.support")
local survive  = require("brain.trees.survive")
local gather   = require("brain.tasks.gather")
local kite     = require("brain.tasks.kite")
local together = require("brain.trees.together")
local rest     = require("brain.tasks.rest")
local traffic  = require("brain.policies.traffic")

local choose, when, act, pick = tree.select, tree.when, tree.act, tree.pick

local function steady(snap, facts)
    return rest.low(snap, facts) == false
end

return when(defend.attacked, when(defend.holds_ground, choose({
    when(gather.grouped, choose({
        support.urgent,
        when(steady, when(gather.parted, when(gather.on_ground, when(gather.can_move, together.rejoin)))),
    })),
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
        act("DEFEND", tree.fought(kite.strike_step), "kite", kite.worth),
    }, tree.compared, "weigh"),
    -- With nothing above worth doing, what is left for a hurt bot beside its healer is the wait for a heal, and the
    -- blows land whether it strikes back or stands: a warrior at 1,884 of 5,607 hp, whose own fight with one fox
    -- weighed as a loss beside its stronger mage, stood under three for 28s (offline WA+MA seed 5, 580-610s, run
    -- 04:58; user: struck and doing nothing is a bug).
    when(restore.awaiting, act("DEFEND", tree.fought(defend.strike_back), "strike_awaiting")),
})), "attacked")
