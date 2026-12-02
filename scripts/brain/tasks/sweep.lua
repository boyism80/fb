local data     = require("brain.data.combat")
local magic    = require("brain.data.spells")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local sweep    = require("brain.policies.sweep")
local kite     = require("brain.tasks.kite")

-- What the caster of an area cast does by its plan (policies.sweep): it is ready before it draws a mob, as it never
-- gets ready with a pack on it; it draws the mobs with a spell from afar and keeps off them by the clocks of the kite,
-- drawing no more than it can keep off; its crew curses the pack as it follows; it brings the pack to the crewmate whose
-- aura raises the cast, as the crewmate walked into the pack is struck; and it casts once all is on. It strikes
-- nothing with its hp meanwhile: the hp is the cast's (user 12-01: ready first, gathering must not shut it in, and shut
-- in the cast is what is left only where it ends the mobs about me).

local M = {}

function M.planned(snap, facts)
    return sweep.plan(snap, facts) ~= nil
end

-- Where the plan takes me once the pack holds enough: within the aura of the crewmate that lays it.
function M.goal(snap, facts)
    local plan = sweep.plan(snap, facts)
    if plan == nil or plan.poet == nil or plan.stage == "gather" then
        return nil
    end
    return plan.poet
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

local function spare(snap, plan)
    local buff = owed(snap, plan)
    return (snap.self.mp or 0) - plan.mp - (buff ~= nil and mana(magic.spells[buff.name]) or 0)
end

-- Short of the mana the cast and its buff take I drink for it as any spell short of its mana is drunk for
-- (battle.candidates), the least dose that makes it up or the most I carry.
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

local function mine(snap, mob)
    return battle.aim(snap, mob, snap) == "ME"
end

-- A mob of the floor that is not on me yet is struck once from where I stand, with the spell that takes the least
-- mana, the farthest first as it has the longest way: struck, it is mine past every crewmate (the server's ai takes
-- the one that dealt it most). The blow is told with the strike so the mob is counted mine from then on.
function M.tag(snap, facts, guarding)
    local plan = sweep.plan(snap, facts)
    if plan == nil then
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
    -- A mob of the pack that is on a crewmate is drawn back first, at any stage of the plan: the plan holds my strikes
    -- back, so a mob I do not hold goes for my crew, and a 진선 cursing and healing among the pack had nine of the 14
    -- 흉노 on it, charged its mana at 38% of its bar beside them and fell (online 20261201-222427, 22:26:40-59); a
    -- mob I struck once and that went over to a crewmate is drawn back as well. With none on my crew, the farthest
    -- that is not on me goes first, as it has the longest way.
    local wanted    = hunted(snap, facts)
    local best, key = nil, nil
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and mine(snap, mob) == false then
            local struck = battle.striking(snap, mob)
            local other  = struck ~= nil and struck.self.name ~= snap.self.name
            local gap    = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y)
            local rank   = { other and 1 or 0, other and -gap or gap }
            if (other or (guarding ~= true and wanted[mob.name] and plan.drawing[tostring(mob.oid)])) and
                (key == nil or rank[1] > key[1] or (rank[1] == key[1] and rank[2] > key[2])) then
                best, key = mob, rank
            end
        end
    end
    if best == nil then
        return nil
    end
    return {
        kind     = ACTION.ATTACK,
        oid      = best.oid,
        key      = name,
        damage   = blow,
        maneuver = { kind = MANEUVER.CAST, slot = slot, self = false, cost = cost },
    }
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
    if plan == nil or plan.lethal_now == 0 or (snap.self.mp or 0) < plan.mp or owed(snap, plan) ~= nil then
        return nil
    end
    return { kind = ACTION.CAST, slot = plan.slot, key = plan.spell }
end

-- Where I look for more is kept until I have seen it, and what I have seen on the way is told as on any search of
-- the floor (decide.lap): picked anew at each decision as the nearest place not seen, a 검성 headed for (25,7),
-- (25,22), (40,7) and (25,22) again within six seconds (offline floor-entry scene, profile w4pp seed 6, 1.4-7.7s).
local function search(snap, facts)
    local walk = require("brain.tasks.floor").spawn_area(snap, facts)
    local kept = snap.record.memory.sweep_goal
    local roam = snap.record.memory.roam
    local goal = nil
    if kept ~= nil and kept.map == snap.world.map and (math.abs(kept.x - snap.world.x) > data.sight.x or math.abs(kept.y - snap.world.y) > data.sight.y) and
        (roam == nil or roam.map ~= kept.map or roam.keys[kept.x .. "," .. kept.y] == nil) then
        goal = kept
    elseif walk ~= nil and walk.kind == ACTION.MOVE then
        goal = { map = walk.dest.map, x = walk.dest.x, y = walk.dest.y }
    end
    if goal == nil then
        return nil
    end
    -- The place is looked at from within sight of it, a leg of the crew's walk at a time, as the floor's own search
    -- goes (floor.spawn_area): walked to the tile itself, a 검성 asked for (40,7) of 흉노족5 and was refused 21 times
    -- in 102s on the tile it came onto the floor by (online 20261201-094547).
    return {
        kind = ACTION.MOVE,
        dest = { map = goal.map, x = goal.x, y = goal.y, range = math.min(data.sight.x, data.sight.y), steps = require("brain.policies.escort").leg() },
        onward = goal,
        viewed = walk ~= nil and walk.viewed or nil,
    }
end

-- One step of the plan. All on, I cast. A mob about to strike is answered by the kite, its walks led to the aura once
-- the pack holds enough (kite.answer). Shut in, I cast only where the cast ends every mob beside me, and drop the plan
-- otherwise, as does a plan whose aura and pack did not come in the time they take: the fight goes on as ever.
-- Once the pack holds enough I walk to the aura and let the mobs come; short of it, with nothing on me, the gathering
-- is left to M.gather, after my upkeep.
function M.step(snap, facts)
    local plan = sweep.plan(snap, facts)
    if plan == nil then
        return nil
    end
    if plan.ready then
        return M.fill(snap, facts) or M.buff(snap, facts) or M.cast(snap, facts)
    end
    local answer = kite.answer(snap, facts)
    if answer ~= nil and answer.kind ~= ACTION.MOVE and answer.after == nil then
        if plan.freed then
            return M.fill(snap, facts) or M.buff(snap, facts) or M.cast(snap, facts)
        end
        answer.abandon = true
        return answer
    elseif plan.lapsed then
        local action   = answer or { kind = ACTION.HOLD }
        action.abandon = true
        return action
    elseif answer ~= nil then
        return answer
    elseif plan.stage == "gather" then
        return nil
    end
    local guard = M.tag(snap, facts, true)
    if guard ~= nil then
        return guard
    end
    local fill = M.fill(snap, facts)
    if fill ~= nil then
        return fill
    end
    local poet = plan.poet
    if poet ~= nil and (math.abs(poet.x - snap.world.x) > poet.radius or math.abs(poet.y - snap.world.y) > poet.radius) then
        return { kind = ACTION.MOVE, dest = { map = snap.world.map, x = poet.x, y = poet.y, range = poet.radius } }
    end
    return { kind = ACTION.HOLD }
end

function M.gathering(snap, facts)
    local plan = sweep.plan(snap, facts)
    return plan ~= nil and plan.stage == "gather"
end

-- With nothing on me and the pack short, I drink for the cast and draw one more mob while the kite holds room for it,
-- or walk on for more.
function M.gather(snap, facts)
    local plan = sweep.plan(snap, facts)
    if plan == nil then
        return nil
    end
    local tag = (snap.self.hp or 0) >= plan.aim and kite.calm(snap, facts) and M.tag(snap, facts) or nil
    return M.fill(snap, facts) or M.tag(snap, facts, true) or tag or (plan.search ~= nil and search(snap, facts) or nil) or { kind = ACTION.HOLD }
end

function M.worth(snap, facts)
    local plan = sweep.plan(snap, facts)
    return plan ~= nil and plan.worth or nil
end

return M
