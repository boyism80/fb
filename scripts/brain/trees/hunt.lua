local party    = require("brain.policies.party")
local tree     = require("brain.tree")
local entry    = require("brain.tasks.entry")
local field    = require("brain.tasks.field")
local floor    = require("brain.tasks.floor")
local muster   = require("brain.tasks.muster")
local rest     = require("brain.tasks.rest")
local restore  = require("brain.trees.restore")
local gather   = require("brain.tasks.gather")
local kite     = require("brain.tasks.kite")
local sweeping = require("brain.tasks.sweep")
local together = require("brain.trees.together")

local choose, when, act, plain     = tree.select, tree.when, tree.act, tree.plain
local claimed, occupied, searching = entry.claimed, floor.occupied, floor.searching

local function hold()
    return { kind = ACTION.HOLD }
end

local function not_vanguard(snap, facts)
    return party.fronts(snap, facts) == false
end

local function at_exit(stage, hunting)
    local waits = { plain("wait_off_way", stage.off_way), plain("wait_gathering", stage.gather) }
    if hunting == true then
        table.insert(waits, 1, together.rally)
    end
    return choose({
        when(stage.no_exit, plain("walk_maps", stage.onward), "no_exit"),
        when(stage.far_off, plain("walk_to_exit", stage.to_exit), "far_off"),
        when(stage.unready, choose(waits), "unready"),
        plain("cross", stage.onward),
    })
end

-- Entering from outside always works the same way: the group decided the ground, every member walks to
-- its entrance on its own (after its own servicing, or after a flight), and they go in together from
-- there. Walking with crew or fetching by a rally pulled the leader back to wherever a member was, and
-- after a flight let the fleer walk back in alone.
local lead_gate = tree.proposed(choose({
    when(entry.off_gate, plain("to_gate", entry.to_gate), "off_gate"),
    at_exit(entry.stage(entry.first_floor, nil, entry.entry_ready)),
}))

-- The entrance is reached in walking steps, as the leader reaches it (at_exit): four tiles south of the
-- entrance and 62 steps round a wall from it, a poet waited there for a warrior that waited four steps
-- north of the entrance for the poet, each for good (offline WA+PO 세작 seed 0 from 729s and WA+PO 흉가
-- seed 2 from 754s, run 22:46). It is waited at off the way (gather.waiting).
local meet_outside = choose({
    when(entry.off_regate, plain("to_gate", entry.to_regate), "off_gate"),
    when(entry.lead_crossed, plain("wait_crossed", hold), "lead_crossed"),
    when(entry.doorless, choose({
        when(entry.lead_apart, plain("wait_outside", hold), "lead_apart"),
        plain("walk_to_lead", entry.to_lead_spot),
    }), "doorless"),
    plain("wait_off_way", entry.off_outer),
    when(entry.at_outer, plain("wait_at_door", hold), "at_door"),
    plain("walk_to_door", entry.to_outer),
})

-- While the leader is outside the ground a member never goes in on its own: it walks to the entrance of
-- the gate map, waits there, and follows only when the leader crosses from that gate. Following the
-- leader around made the fleer re-enter alone and flee again and again (trio rooted, 777-870s), and
-- walking to wherever the leader stood on the gate map sent a warrior already at the entrance across
-- 국내성 after a leader that had just left it (online group, 14:44:55); the leader waits at the same
-- entrance (at_exit), so both meet there whatever either did on the way. With the leader already inside,
-- the member goes to the leader, except right after a flight: the leader inside is about to leave too
-- (party.regrouping).
-- The member crosses once the one it follows, the vanguard, is over: crossing in the decision it set off in, the
-- crew landed with it in any order (online trio 085344).
-- While the group is scattered the member goes where the leader's rally point says, not to wherever
-- the leader happens to be: walking to the leader crossed the leader coming to fetch it.
local follow_entry = tree.proposed(choose({
    when(entry.no_lead, plain("wait_no_lead", hold), "no_lead"),
    when(entry.lead_outside, meet_outside, "lead_outside"),
    when(party.regrouping, meet_outside, "regrouping"),
    when(entry.outbound, meet_outside, "outbound"),
    when(entry.landing, choose({
        plain("wait_off_way", entry.off_inner),
        when(entry.off_inner_door, plain("walk_to_door", entry.to_inner), "off_door"),
        plain("wait_landing", hold),
    }), "landing"),
    together.rally,
    when(entry.lead_idle_elsewhere, plain("walk_to_lead_map", entry.to_lead_map), "lead_idle_elsewhere"),
    when(entry.heading_elsewhere, plain("walk_heading", entry.along_heading), "heading_elsewhere"),
    when(entry.lead_elsewhere, plain("wait_heading_here", hold), "lead_elsewhere"),
    when(entry.beside_lead, plain("wait_beside_lead", hold), "beside_lead"),
    plain("walk_to_lead", entry.to_lead),
}))

local enter = choose({
    when(entry.short_of_mana, choose({
        when(entry.tops_up, restore.guarded(act("REST", rest.charge, "top_up"))),
        act("REST", entry.drink_up, "top_up"),
    })),
    when(function(snap)
        return gather.grouped(snap) == false
    end, act("FIELD", claimed(entry.solo_entry), "solo_entry")),
    when(entry.leads_entry, choose({
        when(party.crossing, act("FIELD", claimed(entry.cross_on), "cross_on")),
        act("FIELD", claimed(lead_gate), "lead_gate"),
    })),
    act("FIELD", claimed(follow_entry), "follow_entry"),
}, "enter_ground")

-- Beside a crewmate that turns hp into damage, a strike is worth its share of the kill less what its mana
-- would heal that crewmate, and below that I keep with the crew instead of swinging. Counted free, as a
-- spell is beside a plain swing, a poet cast 화염주 at full mana and then had to charge for the warrior's
-- heal (online group, 16:23, 14 of 66 화염주). A vanguard that holds back still has prey here for its crew,
-- so it stays instead of moving on: falling through to the next floor, the one in front left its warrior
-- fighting on 국내해골굴1 (online group, 16:47).
local strike = tree.proposed(tree.given({ kind = "act", run = floor.aim }, choose({
    when(floor.pays, plain("close", tree.fought(floor.close)), "pays"),
    when(party.fronts, plain("hold_for_crew", hold), "holds_back"),
})))

local onward     = entry.stage(floor.onward_maps, true, muster.gathered)
local next_floor = floor.legged(tree.proposed(at_exit(onward, true)))

-- While the crew is apart I wait for it where it meets, and the mobs there are fought from where I wait: a crewmate
-- they hold is freed, a step off them is taken where the blows it spares are worth its walk (gather.step_first),
-- and a blow that needs no walk is struck, a walk taking me off the meeting point. Waited for standing, five poets and
-- a rogue that had crossed into 흉노족5 ahead of their warrior stood among the 흉노 at the entrance for 37s, and the
-- warrior that came in last was walled in by them (online 20261122-141701, 14:18:57-14:19:43; user 11-22: waiting,
-- keep off the mobs or strike the one in front).
local freeing  = act("FIELD", occupied(tree.fought(floor.free_member)), "free_member")
local claiming = act("FIELD", occupied(tree.fought(floor.claim)), "claim_corpse")
local stepping = act("FIELD", gather.step_first, "step_off")
local striking = act("FIELD", occupied(strike), "strike")

local kept = tree.given(together.keep, choose({
    tree.only(tree.source("walk"), floor.walks),
    freeing,
    stepping,
    tree.only(striking, floor.stands),
    tree.source("wait"),
}), "keep_together")

local mustering = choose({
    when(muster.thirsts, choose({
        when(muster.dry, act("REST", muster.sip, "muster_sip")),
        restore.guarded(act("REST", rest.charge, "muster_charge")),
    })),
    act("AID", muster.heal, "muster_heal"),
}, "muster")

-- The one that plans an area cast for its crew goes by the plan before it strikes: the mobs to draw, the walk for
-- more, the wait for its bar and its crew's aura, then its buff and the cast (tasks.sweep). The order is the plan's,
-- so it is the tree's and no strike is weighed against it.
local sweep = when(sweeping.planned, choose({
    act("FIELD", occupied(tree.fought(sweeping.step)), "step"),
    act("REST", hold, "await_plan"),
}), "sweep")

local on_ground = choose({
    when(floor.recharges, restore.guarded(act("REST", floor.recharge, "recharge"))),
    act("FIELD", occupied(tree.fought(floor.free_member)), "free_member"),
    sweep,
    act("FIELD", occupied(tree.fought(kite.await)), "await"),
    when(kite.armed, act("FIELD", occupied(tree.fought(kite.counter)), "counter")),
    act("FIELD", occupied(strike), "strike"),
    mustering,
    when(floor.several, choose({
        when(gather.grouped, choose({
            when(not_vanguard, together.advance, "behind"),
            when(party.stays, together.advance, "stays"),
        })),
        when(floor.other_floor_ready, act("FIELD", occupied(next_floor), "next_floor")),
    })),
    when(gather.grouped, when(not_vanguard, together.follow)),
    when(floor.lap_finished, act("FIELD", floor.finish_lap, "lap_done")),
    act("FIELD", searching(occupied(floor.spawn_area)), "spawn_area"),
    act("FIELD", searching(occupied(floor.seen_prey)), "seen_prey"),
    act("FIELD", searching(floor.idle), "no_prey"),
}, "on_ground")

local service_exit = when(floor.servicing_on_floor, act("FIELD", floor.head_out, "service_exit"))

-- A floor I am only passing through is left for the entrance as one is for servicing, as the crew gathers there:
-- held on it as the group's meeting point, a warrior back from the shop behind 연청산소 stood on the floor it came
-- out on, five floors in, and its poet left the entrance to walk them alone, 72s in every one of nine seeds
-- (offline WA40+PO40 seeds 0-8, run 07:06).
local to_entrance = when(party.passing_through, act("FIELD", floor.head_out, "to_entrance"))

local root = choose({
    service_exit,
    to_entrance,
    when(function(snap, facts)
        if field.wanted(snap, facts) then
            return true
        end
        tree.postpone(snap, field.revisit(snap))
        return false
    end, choose({
        kept,
        when(gather.on_ground, on_ground),
        enter,
    })),
}, "hunt")

-- A floor with no mob left in my sight and nothing holding the crew on it is done, and the one that leads the crew on
-- walks to the way onto the next floor before its upkeep: the crew heals on the way and fills up at the exit, where
-- it waits for all (at_exit, muster). Upkeep first, a 검황 at 26% stood 12s in the middle of 흉노족5-3 casting its
-- 50 hp 대지의기원 eight times at a 진선 a second 공력증강 had left at 100 hp, its crew healing beside it, and only then
-- walked for the exit (online 20261128-101809, 10:26:21-33; user 11-28: with no mob in sight the crew gathers in front
-- of the way to the next floor and waits there, not where it stands).
local function done(snap, facts)
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            return false
        end
    end
    return gather.on_ground(snap, facts) and floor.several(snap, facts) and (gather.grouped(snap) == false or party.fronts(snap, facts)) and party.stays(snap, facts) == false and
        floor.other_floor_ready(snap, facts) and onward.no_exit(snap, facts) == false and onward.far_off(snap, facts)
end

-- The walk onward is not held for short hp as the hunt is (field.wanted): the hp is filled at the exit. Held so, a 검성
-- at 23% of its bar that had set off for the exit stood 6s casting 누리의기원 where it was (online 20261128-153653,
-- 15:39:08-16; user 11-29: recovery only in front of the warp to the next floor).
return {
    tree = root,
    done = done,
    onward = choose({ service_exit, to_entrance, kept, on_ground }, "hunt"),
    claim = claiming,
}
