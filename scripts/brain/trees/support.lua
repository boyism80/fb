local tree    = require("brain.tree")
local raise   = require("brain.policies.raise")
local aid     = require("brain.tasks.aid")
local restore = require("brain.trees.restore")

local act, pick = tree.act, tree.pick

local M = {}

M.rescue = act("AID", aid.urgent, "rescue", aid.worth("urgent"))

M.raise = act("AID", raise.cast, "raise", raise.raised)

-- A heal a crewmate cannot wait for is weighed against the 공력증강 that fills the bar it would come from
-- (restore.refill): put first, three 진선 at 3,000-30,000 mana with no mob beside them healed their dying 검황 1,000 at a
-- time for 15s and never charged (online 20261121-030327, 03:08:35-50; user 11-21: a bar emptied by 백호의희원 is
-- charged at once). A crewmate fallen meanwhile is one more answer there: left out, the raise went unweighed in the 20
-- decisions of 887 that 진선 made here while their 검성 lay dead (offline staged scenes, run 20261126-164259).
local function wanted(snap, facts)
    return aid.urgent(snap, facts) ~= nil
end

M.urgent = tree.when(wanted, pick({ M.rescue, restore.refill, M.raise }, tree.compared, "urgent"), "urgent")

M.save = act("AID", aid.save, "save", aid.saved)

M.approach = act("AID", raise.approach, "raise_walk", raise.approached)

M.make_room = act("FIELD", raise.make_room, "make_room")

-- A heal comes before a walk: the walk toward the crew is walked in the gap between casts (trees/gap), and when
-- nothing is left to heal, after the leader (hunt). Weighed as one more answer beside the heals, the walk took the cast,
-- and five 진선 following their 검황 19 tiles across 흉노족4 healed 0 to 5 times in 20s each while two of them stood at
-- 21% and 46% of their bars (online 20261120-203417, 20:37:45-20:38:05; user 11-21: healing comes before walking).
M.care = pick({
    M.raise,
    M.approach,
    act("AID", aid.offer("heal"), "heal", aid.worth("heal")),
    act("AID", aid.offer("debuff"), "debuff", aid.valued("debuff")),
    act("AID", aid.first("debuff"), "debuff_first", aid.led("debuff")),
    act("AID", aid.offer("curse"), "curse", aid.worth("curse")),
    act("AID", aid.offer("ward"), "ward", aid.worth("ward")),
    act("AID", aid.offer("aura"), "aura", aid.worth("aura")),
    tree.when(raise.holding, act("AID", aid.offer("shelter"), "shelter", aid.worth("shelter")), "holding"),
    act("AID", aid.offer("taunt"), "taunt", aid.worth("taunt")),
    act("AID", aid.offer("transfer"), "transfer", aid.worth("transfer")),
}, tree.compared, "care")

M.tend = pick({
    M.raise,
    M.approach,
    act("AID", aid.offer("heal"), "heal", aid.spared("heal")),
    act("AID", aid.offer("debuff"), "debuff", aid.spared("debuff", aid.valued("debuff"))),
    act("AID", aid.first("debuff"), "debuff_first", aid.spared("debuff", aid.led("debuff"))),
    act("AID", aid.offer("curse"), "curse", aid.spared("curse")),
    act("AID", aid.offer("ward"), "ward", aid.spared("ward")),
    act("AID", aid.offer("aura"), "aura", aid.spared("aura")),
    tree.when(raise.holding, act("AID", aid.offer("shelter"), "shelter", aid.spared("shelter")), "holding"),
    act("AID", aid.offer("taunt"), "taunt", aid.spared("taunt")),
    act("AID", aid.offer("transfer"), "transfer", aid.spared("transfer")),
}, tree.compared, "tend")

return M
