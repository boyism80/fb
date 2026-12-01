local battle  = require("brain.policies.battle")
local tree    = require("brain.tree")
local aid     = require("brain.tasks.aid")
local cover   = require("brain.tasks.cover")
local guard   = require("brain.tasks.guard")
local flee    = require("brain.trees.flee")
local restore = require("brain.trees.restore")
local raise   = require("brain.policies.raise")
local gather  = require("brain.tasks.gather")

local when, pick = tree.when, tree.pick

local M = {}

M.flee = flee.flee

M.notified = flee.notified

-- The guard (금강불체) is weighed beside flight and my own heal wherever my life is at stake: offered nowhere, a poet
-- that knew it never cast it once in 20,352 fights over 30 hours, while the fight forecast counted on it.
M.guard = tree.act("GUARD", guard.cast, "guard", guard.worth)

M.cover = when(cover.staying, when(cover.off_way,
    when(cover.alone, tree.act("GUARD", cover.cast, "cover", cover.worth), "alone"), "off_way"), "staying")

M.aura = tree.act("AID", aid.offer("aura"), "aura", aid.worth("aura"))

M.shelter = when(raise.holding, tree.act("AID", aid.offer("shelter"), "shelter", aid.worth("shelter")), "holding")

M.steady = pick({ M.flee, restore.restore }, tree.compared, "steady")

local steady_self = pick({ M.flee, M.guard, M.cover, M.aura, M.shelter, restore.recover }, tree.compared, "steady")

-- Raised, a step off the mobs about me is one of the ways to be safe again, as is a guard or a heal (user 11-29: off
-- the mobs while the gear goes back on).
M.risen = when(raise.risen, pick({ M.flee, M.guard, M.cover, M.aura, M.shelter, restore.recover,
    tree.act("FIELD", gather.step_off, "step_off", gather.close_worth) }, tree.compared, "steady"), "risen")

-- With every 도사 fallen and one to raise itself I take the tile with the fewest blows, and with no blow on me I wait
-- where I stand; under blows with no tile to take, what I do is weighed as ever (raise.orphaned).
M.evade = when(raise.orphaned, tree.select({
    tree.act("FIELD", gather.step_off, "evade"),
    when(function(snap)
        return battle.pressed(snap) == false
    end, tree.act("REST", function()
        return { kind = ACTION.HOLD }
    end, "await_healers")),
}), "orphaned")

-- Too frail to strike, the gear goes on where it can and I wait for my crew's heals (raise.frail).
M.bide = when(raise.frail, tree.select({
    tree.act("RECOVER", function(snap, facts)
        return require("brain.trees.corpse").wear_now(snap, facts)
    end, "wear_lost"),
    tree.act("REST", function()
        return { kind = ACTION.HOLD }
    end, "bide"),
}), "frail")

M.danger = when(function(snap)
    return snap.self.hp <= battle.burst(snap, true)
end, steady_self, "danger")

return M
