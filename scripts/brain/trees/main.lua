local tree     = require("brain.tree")
local defend   = require("brain.tasks.defend")
local chores   = require("brain.trees.chores")
local corpse   = require("brain.trees.corpse")
local fight    = require("brain.trees.fight")
local hunt     = require("brain.trees.hunt")
local restore  = require("brain.trees.restore")
local revive   = require("brain.trees.revive")
local support  = require("brain.trees.support")
local survive  = require("brain.trees.survive")
local gather   = require("brain.tasks.gather")
local kite     = require("brain.tasks.kite")
local sweeping = require("brain.tasks.sweep")
local together = require("brain.trees.together")
local traffic  = require("brain.policies.traffic")

local choose, when, must, pick = tree.select, tree.when, tree.must, tree.pick

return choose({
    revive,
    corpse.pick,
    -- Raised with 50 hp, a cast that makes me safe (a heal, 금강불체, 차폐, a 공력증강) comes before my gear, and the
    -- gear goes on in its cooldown (gap) and where no cast is worth it; a step off the mobs comes after the gear, as a
    -- walk leaves no cooldown to put it on in. With the gear first, a 진선 raised among 11 흉노 put a piece on, stood
    -- through the plans that piece set off, and was struck down 15s after its raise without one heal cast (online
    -- 20261128-202850, 20:34:54-20:35:09; user 11-29: the gear back on while keeping safe, the 도사 healing in between).
    tree.only(survive.risen, function(_, _, found)
        return found.action.kind == ACTION.CAST
    end),
    corpse.wear,
    survive.risen,
    survive.bide,
    when(function(snap)
        return snap.world.dialog == true
    end, must("DIALOG"), "dialog"),
    when(gather.grouped, survive.notified),
    survive.danger,
    when(gather.grouped, survive.evade),
    -- A crewmate to be raised comes before the fight I am in, unless a crewmate's life hangs on my heal now: I strike
    -- the mobs beside its corpse that none of us has struck, so each is on the one that struck it (floor.claim), and
    -- with none left to strike I step off the corpse so the mobs on me leave it (raise.make_room). A life hangs on my
    -- heal wherever the heal spares a death (aid.save), not only within the next blows: held to those, a 진선 struck
    -- the mobs about its fallen crewmate's corpse and stepped about it for 15s, its mana down to 2%, while its 검성
    -- went from 66% of its bar to none (online 20261201-160315, 16:09:12-16:09:44).
    when(gather.grouped, when(function(snap, facts)
        return require("brain.tasks.aid").save(snap, facts) == nil
    end, choose({ hunt.claim, support.make_room }))),
    -- A striker answers the clocks of the mobs beside it before the rest of its fight (tasks.kite; user 12-01: kiting,
    -- it is not struck, never shut in and never out of its healers' reach), after what its life, its raise and its
    -- crew's flight ask of it above. On a tile a crewmate lands on it makes way first, as ever.
    -- The one that plans an area cast goes by its plan before the rest of its fight, after what its life, its raise
    -- and its crew's flight ask of it above (tasks.sweep): left below the fight, the way out of a wall struck with
    -- 백호참 in the plan's hp (online 20261130-145608). It draws mobs only once its upkeep is done, as it is ready before
    -- it draws one (user 12-01).
    when(sweeping.planned, choose({
        tree.act("FIELD", tree.fought(sweeping.step), "sweep"),
        when(sweeping.gathering, choose({ chores.upkeep, tree.act("FIELD", tree.fought(sweeping.gather), "gather") })),
    }), "sweep"),
    when(function(snap, facts)
        return gather.clear_way(snap, facts) == nil
    end, when(kite.pressed, tree.act("DEFEND", tree.fought(kite.answer), "evade"), "pressed")),
    fight,
    -- My own step of a plan comes first unless a crewmate or I could die meanwhile: it is one step, and every bot of the
    -- plan waits on it. Weighed beside poisoning and resting, a mage put its step off for 38s while its rogue stood
    -- waiting (online 20261115-120942, 12:13:31-12:14:09; user 11-15). Waiting on another's step I do what is worth
    -- most from where I stand: ordered first, a poet waited 14s without one heal and its vanguard died (online 180725).
    -- Waiting or keeping my tile for the plan, only my walks are off (walk.held) and everything else goes on as it
    -- would, heals, strikes and buffs alike (user 11-26: as under 차폐, the plan stops my steps and nothing else).
    when(traffic.planned, when(traffic.stepping, pick({
        tree.act("TRAFFIC", traffic.follow, "traffic", traffic.worth),
        when(gather.grouped, support.rescue),
        when(gather.grouped, support.save),
        survive.flee,
    }, tree.compared, "step")), "planned"),
    when(gather.grouped, support.urgent),
    -- A step a mob blocks is weighed among the ways on, not answered with a strike at once: struck at once, a 검황 that
    -- had just stepped onto a floor, its tile of arrival free behind it and its poets a second away, cast 동귀어진 at
    -- the 흉노 in its way and died (offline profile wmpp seed 2, 192.79s, run 20261119-190721; user 11-20: not shut in,
    -- it keeps alive until its crew comes, kiting or keeping its distance). With none worth taking the hunt goes on.
    when(defend.walled_in, when(defend.barred, pick({
        tree.act("DEFEND", tree.fought(defend.clear_path), "clear_path", defend.clear_worth),
        tree.act("FIELD", gather.step_off, "step_off", gather.close_worth),
        survive.guard,
    }, tree.compared, "walled_in")), "walled_in"),
    -- With no mob in sight I recover on my way to the next floor, never standing for it short of the warp: a heal I cast
    -- goes in with the walk in its cooldown (gap), and what holds me still, a bite, a drink or a wait for a heal, waits
    -- for the warp. Recovering first, a 검성 at 23% of its bar that had set off for the exit stood 6s casting 누리의기원
    -- where it was, its two 진선 healing it there (online 20261128-153653, 15:39:08-16; user 11-29: not standing to
    -- recover short of the warp, recovering on the move is fine).
    when(gather.grouped, corpse.escort),
    when(hunt.done, choose({ tree.only(survive.steady, function(snap, facts, found)
        return found.action.kind ~= ACTION.USE and found.action.kind ~= ACTION.HOLD
    end), hunt.onward }), "floor_done"),
    survive.steady,
    -- The step a crewmate needs me to make out of its way comes before my upkeep: a heal nobody is short of, a drink or
    -- a curse laid ahead (혼마술 425s) loses nothing by one step, while the crewmate waits for it. After the upkeep, the
    -- curse ahead was weighed only once every heal and ward had none left, and 48 of a poet's upkeep turns with its crew
    -- at 95% and more and a mob in sight went to them instead (online 20261122-175211); weighed beside them before the
    -- step, a poet standing in its rogue's way in a corridor cursed a 가재장 eight tiles off first (brain unit test,
    -- follower ahead of its leader; user 11-22: with room to spare a poet curses first, in a fight or not).
    when(gather.grouped, together.make_way),
    chores.upkeep,
    -- Servicing is done by each member on its own: nobody follows another member's errand. Following
    -- made the leader walk 4.5 minutes behind a member buying gear while neither hunted (RO+PO, 408-680s).
    -- Members meet again in front of the ground's entrance (hunt.lead_gate / follow_entry).
    chores.errand,
    chores.duties,
    chores.crew,
    hunt.tree,
    restore.recuperate,
}, "main")
