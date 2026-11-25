local combat  = require("brain.policies.combat")
local tree    = require("brain.tree")
local buff    = require("brain.tasks.buff")
local equip   = require("brain.tasks.equip")
local loot    = require("brain.tasks.loot")
local recover = require("brain.trees.recover")
local restore = require("brain.trees.restore")
local support = require("brain.trees.support")
local survive = require("brain.trees.survive")

local choose, when, act, pick = tree.select, tree.when, tree.act, tree.pick

local M = {}

local function alive(snap)
    return snap.self.ghost == false
end

local function has_class(snap)
    return snap.self.class ~= "NONE"
end

local function has_buff(snap, facts)
    return buff.best(snap, facts) ~= nil
end

local function buff_pays(snap, facts)
    return buff.value(snap, facts) >= 0
end

local function has_upgrade(snap, facts)
    return equip.best(snap, facts) ~= nil
end

local function upgrade_pays(snap, facts)
    return equip.value(snap, facts) >= 0
end

local function has_pile(snap, facts)
    return loot.pile(snap, facts) ~= nil
end

local function pile_pays(snap, facts)
    return loot.value(snap, facts) >= 0
end

local pickup = choose({
    when(loot.on_pile, act("LOOT", loot.pick, "pick_up")),
    tree.pick({
        act("LOOT", loot.seize, "seize", loot.seized),
        act("LOOT", loot.walk, "to_pile", loot.walked),
    }, tree.compared, "reach_pile"),
}, "pickup")

M.loot = when(alive, when(has_pile, pickup), "loot")

-- A pile under my feet is picked up before I close on my crew: it takes one action and no walk, and put off for the
-- walk to the vanguard it had to be walked back to. A poet stood on a fox pelt 60 times and walked off each time
-- while its rogue, held to its walking reach, never got there, and the two went back and forth for 8 minutes
-- (offline profile 50+65 form seed 2, 300-780s, run 23:41).
M.tree = when(alive, choose({
    recover,
    when(has_pile, when(loot.on_pile, when(pile_pays, act("LOOT", loot.pick, "pick_up")))),
    when(combat.can_cast, choose({
        when(buff.hunting, when(has_buff, when(buff_pays, act("BUFF", buff.cast, "self_buff")))),
        pick({ support.tend, restore.thirst, restore.refill, survive.cover }, tree.compared, "sustain"),
    })),
    when(has_pile, when(pile_pays, pickup)),
    when(has_class, when(has_upgrade, when(upgrade_pays, act("EQUIP", equip.propose, "equip")))),
}), "upkeep")

return M
