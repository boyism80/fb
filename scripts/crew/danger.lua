local engine  = require("crew.engine")
local combat  = require("crew.data.combat")
local hunting = require("crew.data.hunting")

local M = {}

local at, blows, threat, steps = engine.at, engine.blows, engine.threat, engine.steps

function M.comes(mob)
    local kind = mob.id ~= nil and hunting.mobs[mob.id] or nil
    return kind == nil or mob.hp < mob.max_hp or (combat.attacks[kind.attack] or combat.attacks.NONE).seeks
end

function M.view(crew, name)
    local map  = crew.field
    local kept = crew.viewed
    if kept ~= nil and kept.at == crew.now and kept[name] ~= nil then
        return kept[name]
    end
    local comers         = {}
    local kinds, attacks = hunting.mobs, combat.attacks
    for oid, mob in pairs(crew.mobs) do
        local kind = mob.id ~= nil and kinds[mob.id] or nil
        if kind == nil or mob.hp < mob.max_hp or (attacks[kind.attack] or attacks.NONE).seeks then
            comers[oid] = mob
        end
    end
    local native, count, period = engine.view(map.terrain, comers, name, crew.now, 2 * crew.pace * crew.horizon, crew.taken, crew.members)
    local view                  = { native = native, count = count, period = period, width = map.width, crew = crew }
    if kept ~= nil and kept.at == crew.now then
        kept[name] = view
    end
    return view
end

function M.spared(crew, name, gone)
    local map  = crew.field
    local rest = {}
    for oid, mob in pairs(crew.mobs) do
        if mob ~= gone and M.comes(mob) then
            rest[oid] = mob
        end
    end
    local native, count, period = engine.view(map.terrain, rest, name, crew.now, 2 * crew.pace * crew.horizon, crew.taken, crew.members)
    return { native = native, count = count, period = period, width = map.width, crew = crew }
end

function M.margin(crew, me)
    local order = crew.orders[me.name]
    local blow  = order ~= nil and order.blow or 0
    if blow <= 0 or (me.hp or 0) <= 0 then
        return crew.margin
    end
    return crew.margin + crew.pace * blow * combat.behind * combat.critical.factor / me.hp
end

function M.holds(crew, view, me, x, y, from)
    local margin = M.margin(crew, me)
    local order  = crew.orders[me.name]
    local stood  = me.stood
    local last   = math.max((me.swung or -math.huge) - crew.swing, (me.casting or -math.huge) - crew.beat)
    local here   = me.x == x and me.y == y
    local acted  = stood ~= nil and stood.x == x and stood.y == y and here and last >= stood.at
    if margin > crew.margin and order ~= nil and acted == false and (here or margin <= crew.margin + crew.pace) then
        local act = math.max(from, math.min(me.swung or 0, me.casting or 0))
        local cut = margin - math.max(crew.margin, math.min(margin, M.at(view, x, y) - act - crew.margin))
        margin    = margin - cut * crew.bents[me.name].melee
    end
    return engine.holds(view.native, crew.field.terrain, crew.taken, me, x, y, from, crew.pace, math.floor(margin),
        math.min(crew.horizon, 2 * math.ceil(view.period / crew.pace)))
end

function M.at(view, x, y)
    return at(view.native, x, y)
end

function M.blows(view, x, y, from, to)
    return blows(view.native, x, y, from, to)
end

function M.threat(view, x, y, within)
    return threat(view.native, x, y, within)
end

function M.gap(crew, scout, mob, member)
    scout.view = scout.view or M.view(crew, member.name)
    local walk = steps(scout.view.native, mob.x, mob.y, member.x, member.y)
    if walk == nil then
        return math.abs(mob.x - member.x) + math.abs(mob.y - member.y)
    end
    return walk or nil
end

return M
