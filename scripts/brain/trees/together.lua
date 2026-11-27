local tree   = require("brain.tree")
local gather = require("brain.tasks.gather")

local choose, when, act = tree.select, tree.when, tree.act

local M = {}

-- Moving while the group is scattered always goes through the rally point the leader chose
-- (party.rally). This is the only place that decides where scattered members meet; see party.rally
-- for why the per-branch choices it replaced bounced and deadlocked.
local function rally_of(leaf)
    local function wait(why)
        return leaf("wait_" .. why, function()
            return { kind = ACTION.HOLD, why = why }
        end)
    end
    return when(gather.rallying, choose({
        when(gather.awaiting, wait("awaiting")),
        when(gather.lead_passing, wait("passing")),
        when(gather.rally_mine, when(gather.unstuck, wait("rally_on_me"))),
        when(gather.at_rally, wait("at_rally")),
        leaf("rally_walk", gather.rally_walk),
    }), "rally")
end

local rally = rally_of(function(label, propose)
    return act("FIELD", propose, label)
end)

M.rally    = rally_of(tree.plain)
M.to_rally = tree.proposed(M.rally)

local front_rally = when(gather.fronted, rally, "to_front")

-- Regrouping first meets at the rally point; only a group already on one map tightens toward its centre.
M.regroup = choose({
    rally,
    act("FIELD", gather.to_center, "to_center"),
}, "regroup")

-- Under blows only a walk to the crew comes before the fight: a rally that kept me on my own spot made the
-- vanguard stand and take blows without striking back for 45s (offline stage supply seed 2, 165-210s).
M.rejoin = choose({
    when(gather.fetching, choose({
        tree.only(rally, gather.moves),
        act("FIELD", gather.to_center, "to_center"),
    })),
    tree.only(front_rally, gather.moves),
}, "rejoin")

M.keep = when(gather.apart, when(gather.on_ground, choose({
    act("FIELD", gather.close_in, "close_in"),
    act("FIELD", gather.cross_after, "cross_after"),
    when(gather.fetching, M.regroup),
    front_rally,
    when(gather.waits, tree.only(rally, gather.holds)),
    act("FIELD", gather.along, "along"),
    act("FIELD", gather.retry, "retry_walk"),
    when(gather.waits, act("FIELD", gather.wait, "wait_crew")),
})), "keep_together")

M.follow = choose({
    act("FIELD", gather.close_in, "close_in"),
    when(gather.fetching, M.regroup),
    front_rally,
    act("FIELD", gather.retry, "retry_walk"),
    act("FIELD", gather.wait, "wait_leader"),
}, "follow_crew")

M.make_way = act("FIELD", gather.clear_way, "make_way")

M.advance = choose({
    act("FIELD", gather.close_in, "close_in"),
    act("FIELD", gather.cross_after, "cross_after"),
    when(gather.fetching, rally),
    front_rally,
    act("FIELD", gather.along, "along"),
    when(gather.fetching, act("FIELD", gather.beside, "beside")),
    act("FIELD", gather.retry, "retry_walk"),
    act("FIELD", gather.wait, "wait_leader"),
}, "advance_crew")

return M
