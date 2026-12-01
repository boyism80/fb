local data     = require("brain.data.combat")
local magic    = require("brain.data.spells")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local sweep    = require("brain.policies.sweep")

-- What the caster of an area cast does by its plan (policies.sweep), from the moment the plan has mobs for the cast to
-- the cast itself (user 11-30): it strikes every mob it meets once with 백열장, so each is on it and follows; it keeps
-- off them all as a mage keeps off what it strikes, walking on to where the floor may hold more while those that
-- follow still see it; its crew follows, heals it and curses the pack; and once the pack is worth no more walk it
-- lets the mobs come, lays its buff as they are about to strike, and casts. It strikes nothing with its hp meanwhile:
-- the hp is the cast's.

local M = {}

-- The plan takes me over once it has had a mob for the cast in my sight, and holds until the cast is made or the plan
-- is gone: weighed anew at each decision by the crowd of the moment and my hp, it went on and off, the fight between
-- took 백호참 120 times in twelve minutes, each for half my bar, and a 검성 cast 포효검황 at 48% of its hp for one 흉노
-- of 14 (online 20261130-094627, 340-386s). With no mob seen yet the floor is searched, left and mustered on as ever.
function M.planned(snap, facts)
    local plan = sweep.plan(snap, facts)
    return plan ~= nil and (#plan.caught > 0 or plan.more > 0 or snap.record.memory.sweeping ~= nil)
end

local function mana(spell)
    return type(spell.mp) == "number" and spell.mp or 0
end

local function owed(snap, plan)
    for _, name in ipairs(plan.buffs) do
        for _, learned in ipairs(snap.spells or {}) do
            if learned.name == name then
                return learned
            end
        end
    end
    return nil
end

-- The mana the cast and the buff of mine it waits for take is not spent on drawing mobs.
local function spare(snap, plan)
    local buff = owed(snap, plan)
    return (snap.self.mp or 0) - plan.mp - (buff ~= nil and mana(magic.spells[buff.name]) or 0)
end

-- Short of that mana I drink for it as any spell short of its mana is drunk for (battle.candidates), the least dose
-- that makes it up or the most I carry: the plan's cast and buff are told by the plan and not by the fight, so
-- nothing drank for them, and a 검성 raised with 56 mana that carried 동동주 held its plan at 96 to 346 mana among 14
-- 흉노, four of them beside it, with no cast, no strike and no tile to take, and died of it in six seconds (online
-- 20261130-112331, 407-413s).
function M.fill(snap, facts)
    local plan  = sweep.plan(snap, facts)
    local doses = recovery.doses(snap, "mp")
    local short = plan ~= nil and -spare(snap, plan) or 0
    if short <= 0 or #doses == 0 then
        return nil
    end
    local dose = doses[#doses]
    for index = #doses, 1, -1 do
        dose = doses[index].amount >= short and doses[index] or dose
    end
    return { kind = ACTION.USE, item = dose.name }
end

-- What I cast for a crewmate while my plan is on leaves the plan its mana: at 126 to 346 mana a 검성 cast 유인 nine
-- times and 대지의기원, which heals 50, four times on a 진선 of 752,400 hp, and never held what 포효검황 and 진백호령
-- take (online 20261130-112331, 377-413s).
function M.spares(snap, facts, found)
    local plan = sweep.plan(snap, facts)
    if plan == nil or M.planned(snap, facts) == false then
        return true
    end
    local action = found.action
    local cost   = action.maneuver ~= nil and action.maneuver.cost or 0
    if action.maneuver == nil and action.kind == ACTION.CAST then
        for _, learned in ipairs(snap.spells or {}) do
            if learned.slot == action.slot then
                cost = mana(magic.spells[learned.name] or {})
            end
        end
    end
    return cost <= math.max(0, spare(snap, plan))
end

local function hunted(snap, facts)
    local held  = party.plan(snap, facts)
    local found = {}
    for _, floor in ipairs(held ~= nil and held.floors or {}) do
        if floor.map == snap.world.map then
            for _, target in ipairs(floor.targets or {}) do
                found[target] = true
            end
        end
    end
    return found
end

-- The mobs that are mine: those I have struck and those that come for me by themselves.
local function mine(snap, mob)
    return (snap.record.memory.dealt or {})[tostring(mob.oid)] ~= nil or battle.aim(snap, mob, snap) == "ME"
end

-- When the nearest mob that hits is beside me, by its own walk.
local function arrival(snap)
    local soonest = math.huge
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
            soonest = math.min(soonest, math.max(0, math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) - 1) * mob.speed)
        end
    end
    return soonest
end

-- A mob of the floor that is not on me yet is struck once from where I stand, with the spell that takes the least
-- mana, the farthest first as it has the longest way: struck, it is mine past every crewmate (the server's ai takes
-- the one that dealt it most).
function M.tag(snap, facts)
    local plan = sweep.plan(snap, facts)
    if plan == nil or plan.stage == "cast" then
        return nil
    end
    local slot, name, cost, blow = nil, nil, math.huge, 0
    for _, learned in ipairs(snap.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "ATTACK" and spell.type == "TARGET" and type(spell.mp) == "number" and type(spell.damage) == "number" and spell.mp < cost then
            slot, name, cost, blow = learned.slot, learned.name, spell.mp, spell.damage
        end
    end
    if slot == nil or cost > spare(snap, plan) then
        return nil
    end
    local wanted    = hunted(snap, facts)
    local best, far = nil, -1
    for _, mob in ipairs(snap.world.mobs or {}) do
        local gap = mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) or -1
        if gap > far and wanted[mob.name] and mine(snap, mob) == false then
            best, far = mob, gap
        end
    end
    if best == nil then
        return nil
    end
    -- The blow is told with the strike so the mob is counted mine from then on (battle.tally counts what a strike
    -- dealt): told without it, a 검성 struck the same 흉노 with 백열장 56 times in 283s, took none of them for its own
    -- and walked out of their sight (online 20261130-102119).
    return {
        kind     = ACTION.ATTACK,
        oid      = best.oid,
        key      = name,
        damage   = blow,
        maneuver = { kind = MANEUVER.CAST, slot = slot, self = false, cost = cost },
    }
end

-- My step while the pack gathers: to a tile no mob that hits is beside or a step from, in my healers' sight and in the
-- sight of every mob that is mine, so none of them loses me (the server's mob chases what it sees); among those, the
-- one nearest where the floor may hold more while the plan says more are worth the walk, and the nearest to me
-- otherwise. It is taken when a mob is a step from striking me or when there is more to look for and nothing left to
-- strike here. Stood for the mobs instead, a 검성 had four 흉노 beside it for ten seconds on one tile (online
-- 20261130-094627, 376-386s).
function M.lead(snap, facts, onward)
    if snap.world.x == nil or facts.steps == nil then
        return nil
    end
    local step, slow = snap.pace.step or data.walk, math.huge
    local taken      = {}
    local hitters    = {}
    local followers  = {}
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
            if combat.hits(mob) then
                table.insert(hitters, mob)
                if (mob.speed or 0) > 0 then
                    slow = math.min(slow, mob.speed)
                end
            end
            if mine(snap, mob) then
                table.insert(followers, mob)
            end
        end
    end
    local function clear(x, y)
        local least = math.huge
        for _, mob in ipairs(hitters) do
            least = math.min(least, math.abs(mob.x - x) + math.abs(mob.y - y))
        end
        return least
    end
    local healers = {}
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            table.insert(healers, member.world)
        end
    end
    local function seen(x, y)
        for _, at in ipairs(healers) do
            if math.abs(at.x - x) > data.sight.x or math.abs(at.y - y) > data.sight.y then
                return false
            end
        end
        for _, mob in ipairs(followers) do
            if math.abs(mob.x - x) > data.sight.x or math.abs(mob.y - y) > data.sight.y then
                return false
            end
        end
        return true
    end
    local here   = clear(snap.world.x, snap.world.y)
    local pushed = here <= 2
    if pushed == false and onward == nil then
        return nil
    end
    local reach = slow < math.huge and math.max(1, math.floor(slow / step)) or 1
    local goals = {}
    for dx = -reach, reach do
        for dy = -(reach - math.abs(dx)), reach - math.abs(dx) do
            local x, y = snap.world.x + dx, snap.world.y + dy
            if (dx ~= 0 or dy ~= 0) and x >= 0 and y >= 0 and taken[x .. "," .. y] == nil and (facts.floor == nil or facts.floor(snap.world.map, x, y)) and
                (facts.warp == nil or facts.warp(snap.world.map, x, y) ~= true) and seen(x, y) and clear(x, y) > math.min(here, 2) then
                table.insert(goals, { x = x, y = y, range = 0 })
            end
        end
    end
    local walks = #goals > 0 and facts.steps(snap.world.map, snap.world.x, snap.world.y, goals, nil, true) or {}
    local best  = nil
    for index, goal in ipairs(goals) do
        local walk = walks[index]
        if type(walk) == "number" and walk <= reach then
            local off  = math.min(clear(goal.x, goal.y), 3)
            local left = onward ~= nil and math.abs(onward.x - goal.x) + math.abs(onward.y - goal.y) or walk
            if best == nil or off > best.off or (off == best.off and (left < best.left or (left == best.left and walk < best.walk))) then
                best = { goal = goal, off = off, left = left, walk = walk }
            end
        end
    end
    if best == nil then
        return nil
    end
    return { kind = ACTION.MOVE, dest = { map = snap.world.map, x = best.goal.x, y = best.goal.y, range = 0, steps = best.walk, engaged = true } }
end

-- The pack is let come once it is worth no more walk, and the cast is made as its first mobs are about to strike:
-- then the most of them stand in its reach and the nearest to me (user 11-30: right before I am struck). My own buff
-- goes on a cast ahead of it, as it lasts ten seconds. A pack that does not come (shut out by walls or by one
-- another) is waited for no longer than its slowest mob takes across my sight.
local function ripe(snap, plan)
    local slow = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) then
            slow = math.max(slow, mob.speed or 0)
        end
    end
    local waited = (snap.now or 0) - (snap.record.memory.sweep or snap.now or 0)
    return arrival(snap) <= 2 * combat.cast(snap) or waited > slow * (data.sight.x + data.sight.y)
end

function M.buff(snap, facts)
    local plan = sweep.plan(snap, facts)
    local buff = plan ~= nil and owed(snap, plan) or nil
    if buff == nil or (snap.self.mp or 0) < mana(magic.spells[buff.name]) + plan.mp then
        return nil
    end
    return { kind = ACTION.CAST, slot = buff.slot, buff = buff.name }
end

function M.cast(snap, facts)
    local plan = sweep.plan(snap, facts)
    if plan == nil or #plan.caught == 0 or (snap.self.mp or 0) < plan.mp or owed(snap, plan) ~= nil then
        return nil
    end
    return { kind = ACTION.CAST, slot = plan.slot, key = plan.spell }
end

-- One step of the plan. With the pack gathered and my crew's part done I wait for the mobs and cast as they come.
-- Before that I step off a mob about to strike, strike one that is not mine yet, walk on for more, or wait. Shut in
-- with no tile to take, the cast is made where I stand (user 11-30: barred, I cast there and clear no way).
function M.step(snap, facts)
    local plan = sweep.plan(snap, facts)
    if plan == nil or M.planned(snap, facts) == false then
        return nil
    end
    if plan.stage == "cast" then
        local fill = M.fill(snap, facts)
        if fill ~= nil then
            return fill
        elseif ripe(snap, plan) then
            return M.buff(snap, facts) or M.cast(snap, facts) or { kind = ACTION.HOLD }
        end
        return { kind = ACTION.HOLD }
    end
    -- Where I look for more is kept until I have seen it, and what I have seen on the way is told as on any search of
    -- the floor (decide.sweep): picked anew at each decision as the nearest place not seen, with none of them told
    -- seen, a 검성 headed for (25,7), (25,22), (40,7) and (25,22) again within six seconds and stepped between (27,13)
    -- and (27,12) four times (offline floor-entry scene, profile w4pp seed 6, 1.4-7.7s).
    local onward, viewed = nil, nil
    if plan.search ~= nil then
        local walk = require("brain.tasks.floor").spawn_area(snap, facts)
        local kept = snap.record.memory.sweep_goal
        local roam = snap.record.memory.roam
        viewed     = walk ~= nil and walk.viewed or nil
        if kept ~= nil and kept.map == snap.world.map and (math.abs(kept.x - snap.world.x) > data.sight.x or math.abs(kept.y - snap.world.y) > data.sight.y) and
            (roam == nil or roam.map ~= kept.map or roam.keys[kept.x .. "," .. kept.y] == nil) then
            onward = kept
        elseif walk ~= nil and walk.kind == ACTION.MOVE then
            onward = { map = walk.dest.map, x = walk.dest.x, y = walk.dest.y }
        end
    end
    local action = M.lead(snap, facts, nil)
    if action == nil then
        local fill = M.fill(snap, facts)
        if fill ~= nil then
            return fill
        end
        -- Barred with a mob on me, the gathering is over where I stand (user 11-30: barred, I cast there and clear no
        -- way), and what is still to come before the cast comes as after any gathering: my crew's curses and its
        -- aura, each waited for no longer than it takes (policies.sweep; user 11-30: 혼마술 and 파력무참 are worth
        -- that wait). Cast at once, a 검성 barred on the tile it entered the floor by cast 포효검황 0.1s into its plan
        -- with no 파력무참 on it and eight 흉노 in sight (online 20261130-121244, 29.5s).
        action        = M.tag(snap, facts) or (onward ~= nil and M.lead(snap, facts, onward) or nil) or { kind = ACTION.HOLD }
        action.barred = plan.stage == "gather" and arrival(snap) <= 0 and #plan.caught > 0 or nil
    end
    action.viewed = viewed
    action.onward = onward
    return action
end

function M.worth(snap, facts)
    local plan = sweep.plan(snap, facts)
    return plan ~= nil and plan.worth or nil
end

return M
