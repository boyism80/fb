local tree     = require("brain.tree")
local defend   = require("brain.tasks.defend")
local chores   = require("brain.trees.chores")
local fight    = require("brain.trees.fight")
local hunt     = require("brain.trees.hunt")
local restore  = require("brain.trees.restore")
local revive   = require("brain.trees.revive")
local support  = require("brain.trees.support")
local survive  = require("brain.trees.survive")
local together = require("brain.trees.together")
local traffic  = require("brain.policies.traffic")

local choose, when, must, pick = tree.select, tree.when, tree.must, tree.pick

return choose({
    revive,
    when(function(snap)
        return snap.world.dialog == true
    end, must("DIALOG"), "dialog"),
    when(together.grouped, survive.notified),
    survive.danger,
    fight,
    -- My own step of a plan comes first unless a crewmate or I could die meanwhile: it is one step, and every bot of the
    -- plan waits on it. Weighed beside poisoning and resting, a mage put its step off for 38s while its rogue stood
    -- waiting (online 20261115-120942, 12:13:31-12:14:09; user 11-15). Waiting on another's step I do what is worth
    -- most from where I stand: ordered first, a poet waited 14s without one heal and its vanguard died (online 180725).
    when(traffic.planned, choose({
        when(traffic.stepping, pick({
            tree.act("TRAFFIC", traffic.follow, "traffic", traffic.worth),
            when(together.grouped, support.rescue),
            when(together.grouped, support.save),
            survive.flee,
        }, tree.compared, "step")),
        pick({
            tree.act("TRAFFIC", traffic.follow, "traffic", traffic.worth),
            when(together.grouped, support.rescue),
            when(together.grouped, support.tend),
            survive.steady,
        }, tree.compared, "traffic"),
    }), "planned"),
    when(together.grouped, support.urgent),
    -- A step a mob blocks is weighed among the ways on, not answered with a strike at once: struck at once, a 검황 that
    -- had just stepped onto a floor, its tile of arrival free behind it and its poets a second away, cast 동귀어진 at
    -- the 흉노 in its way and died (offline profile wmpp seed 2, 192.79s, run 20261119-190721; user 11-20: not shut in,
    -- it keeps alive until its crew comes, kiting or keeping its distance). With none worth taking the hunt goes on.
    when(defend.walled_in, when(defend.barred, pick({
        tree.act("DEFEND", defend.clear_path, "clear_path", defend.clear_worth),
        tree.act("FIELD", together.step_off, "step_off", together.close_worth),
        survive.guard,
    }, tree.compared, "walled_in")), "walled_in"),
    survive.steady,
    -- The step a crewmate needs me to make out of its way comes before my upkeep: a heal nobody is short of, a drink or
    -- a curse laid ahead (혼마술 425s) loses nothing by one step, while the crewmate waits for it. After the upkeep, the
    -- curse ahead was weighed only once every heal and ward had none left, and 48 of a poet's upkeep turns with its crew
    -- at 95% and more and a mob in sight went to them instead (online 20261122-175211); weighed beside them before the
    -- step, a poet standing in its rogue's way in a corridor cursed a 가재장 eight tiles off first (brain unit test,
    -- follower ahead of its leader; user 11-22: with room to spare a poet curses first, in a fight or not).
    when(together.grouped, together.make_way),
    chores.upkeep,
    -- Servicing is done by each member on its own: nobody follows another member's errand. Following
    -- made the leader walk 4.5 minutes behind a member buying gear while neither hunted (RO+PO, 408-680s).
    -- Members meet again in front of the ground's entrance (hunt.lead_gate / follow_entry).
    chores.errand,
    chores.duties,
    chores.crew,
    hunt,
    restore.recuperate,
}, "main")
