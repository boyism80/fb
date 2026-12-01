local data    = require("brain.data.combat")
local combat  = require("brain.policies.combat")
local traffic = require("brain.policies.traffic")
local tree    = require("brain.tree")
local hunt    = require("brain.trees.hunt")
local spare   = require("brain.trees.idle")
local gather  = require("brain.tasks.gather")
local kite    = require("brain.tasks.kite")

local choose, when, only = tree.select, tree.when, tree.only

local function offer(name, label, propose)
    return {
        kind = "act",
        name = label,
        run = function(snap, facts)
            local action = propose(snap, facts)
            return action ~= nil and { name = name, action = action } or nil
        end,
    }
end

local function strides(snap)
    return math.floor(snap.gap.span / (snap.pace.step or data.walk) + 0.5)
end

local function plan_step(snap, facts)
    return gather.plan_gap(snap, facts, snap.gap.span)
end

local function fits(snap, facts, found)
    found.action = found.action or found.task.propose(snap, facts)
    local action = found.action
    return action ~= nil and (action.kind ~= ACTION.MOVE or (found.name == "LOOT" and traffic.underway(snap, facts) == false)) and
        (snap.gap.casting == false or combat.casting(action) == false)
end

local function closer(snap, facts)
    return gather.closer(snap, facts, snap.gap.span)
end

local function has_strides(snap)
    return strides(snap) > 0
end

local function off_ground(snap, facts)
    return gather.on_ground(snap, facts) == false
end

local function onward(way)
    return {
        kind = "act",
        name = "onward",
        run = function(snap, facts)
            local found = tree.run(way, snap, facts)
            local walk  = found ~= nil and found.action or nil
            if walk == nil or walk.kind ~= ACTION.MOVE or walk.dest == nil then
                return nil
            end
            local steps = strides(snap)
            local dest  = {}
            for key, entry in pairs(walk.dest) do
                dest[key] = entry
            end
            dest.steps = math.min((dest.steps or 0) > 0 and dest.steps or steps, steps)
            local move = {}
            for key, entry in pairs(walk) do
                move[key] = entry
            end
            move.dest = dest
            return { name = found.name, action = move }
        end,
    }
end

local swing = {
    kind = "act",
    name = "swing",
    run = function(snap, facts)
        local gap = snap.gap
        local pressed = kite.answer(snap, facts)
        if gap.casting ~= true or gap.oid == nil or require("brain.policies.score").melee(snap, facts) == false or (pressed ~= nil and pressed.kind ~= ACTION.ATTACK) then
            return nil
        end
        for _, mob in ipairs(snap.world.mobs or {}) do
            local apart = mob.oid == gap.oid and mob.x ~= nil and
                math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) or nil
            if apart == 1 and combat.backswing(snap) <= 0 then
                return {
                    name = gap.task,
                    action = { kind = ACTION.ATTACK, oid = mob.oid, maneuver = { kind = MANEUVER.SWING }, key = "SWING" },
                }
            elseif apart ~= nil and apart > 1 and strides(snap) > 0 and kite.none(snap, facts) then
                return {
                    name = gap.task,
                    action = {
                        kind = ACTION.MOVE,
                        dest = { map = snap.world.map, x = mob.x, y = mob.y, range = 1, steps = strides(snap), mob = mob.oid },
                    },
                }
            end
        end
        return nil
    end,
}

local cooling = {
    kind = "act",
    name = "cooling",
    run = function()
        return { cooling = true }
    end,
}

return choose({
    -- My step of a plan comes first in the gap: every bot of the plan waits on it, and a walk takes no cast (user
    -- 11-20: walking and casting are separate). Weighed against the cast instead, a 진선 struck beside a 일본밀정 on
    -- 부여비밀세작의집2 held its 구름의기원 at 751,824 over its step at 102,962 (brain unit test), stood through the two
    -- gaps of 0.2s after its casts while its 검황 waited on the step, and dropped the plan 0.8s after it was made
    -- (online 20261124-143159, 14:35:43.2-14:35:44.0).
    offer("TRAFFIC", "plan_step", plan_step),
    offer("RECOVER", "wear_lost", require("brain.trees.corpse").wear_now),
    only(spare, fits),
    swing,
    when(traffic.underway, cooling, "plan_held"),
    -- On a floor with no mob left in sight the gap walks the steps toward the next floor, ahead of a step to my place
    -- among the crew, so a heal cast on the way does not hold the walk: stepping to its place instead, a 검성 at 23% of
    -- its bar paced by its two 진선 for 6s casting 누리의기원 short of the exit (online 20261128-153653, 15:39:10-16;
    -- user 11-29: recovering on the move is fine, standing short of the warp is not).
    when(has_strides, when(hunt.done, onward(hunt.onward))),
    when(kite.none, when(kite.loose, offer("FIELD", "closer", closer))),
    -- Off the ground the gap walks the steps of my own way on that fit in it, the walk the hunt gives me (after the
    -- crew, to the entrance), and stands where the hunt waits (user 11-20: healing goes on while walking, the crew is
    -- never left for it). Held still, a poet cast 신령의기원 30 times by the entrance after its crew had gone in and
    -- stood 12s (offline profile wppp seed 1, 66-78s, run 20261119-190721).
    when(has_strides, when(gather.grouped, when(off_ground, onward(hunt.tree)))),
    cooling,
}, "gap")
