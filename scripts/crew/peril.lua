local combat  = require("crew.data.combat")
local hunting = require("crew.data.hunting")
local rain    = require("crew.rain")
local tactics = require("crew.tactics")
local yield   = require("crew.yield")

local M = {}

function M.seeks(mob)
    return (combat.attacks[mob.attack] or combat.attacks.NONE).seeks
end

function M.hits(mob)
    return (combat.attacks[mob.attack] or combat.attacks.NONE).hits
end

function M.deadly(crew, mob, step)
    if M.seeks(mob) == false then
        return false
    end
    local chases = mob.speed ~= nil and mob.speed <= step
    local lethal = false
    for _, body in ipairs(crew.bodies) do
        lethal = lethal or tactics.soak(rain.blow(mob, 2), body.member.defense or 0) + yield.burst(mob, body.member.defense or 0) >= body.member.max_hp
    end
    return (chases or lethal) and yield.beats(crew, mob) == false
end

function M.unbeaten(crew)
    local found = {}
    for id, mob in pairs(hunting.mobs) do
        if M.seeks(mob) ~= false and yield.beats(crew, mob) == false then
            found[#found + 1] = id
        end
    end
    table.sort(found)
    return found
end

function M.menaces(defense)
    local found = {}
    for id, mob in pairs(hunting.mobs) do
        if M.seeks(mob) and M.hits(mob) and (mob.damage or 0) > 0 and (mob.speed or 0) > 0 then
            found[id] = { hit = tactics.soak(((mob.least or mob.damage) + mob.damage) / 2 + rain.extra(mob), defense), period = mob.speed }
        end
    end
    return found
end

function M.threats(crew, mobs, step)
    local kinds, seen = {}, {}
    for _, sight in ipairs(mobs) do
        local mob = sight.id ~= nil and hunting.mobs[sight.id] or nil
        if mob ~= nil and seen[sight.id] == nil and M.deadly(crew, mob, step) then
            seen[sight.id]    = true
            kinds[#kinds + 1] = sight.id
        end
    end
    return kinds
end

function M.perilous(crews, step)
    local found = {}
    for _, crew in ipairs(crews) do
        for id, mob in pairs(hunting.mobs) do
            if found[id] == nil and M.deadly(crew, mob, step) then
                found[id] = true
            end
        end
    end
    local list = {}
    for id in pairs(found) do
        list[#list + 1] = id
    end
    table.sort(list)
    return list
end

function M.barred(crews, step, stranded)
    local found = {}
    for _, id in ipairs(M.perilous(crews, step)) do
        found[id] = true
    end
    for _, id in ipairs(stranded ~= nil and M.unbeaten(stranded) or {}) do
        found[id] = true
    end
    local list = {}
    for id in pairs(found) do
        list[#list + 1] = id
    end
    table.sort(list)
    return list
end

function M.shunned(crew, step, perils, fled, now, native)
    local found = {}
    for map, seen in pairs(perils) do
        local mob    = type(seen) == "table" and (hunting.mobs[seen.mob] or seen.stats) or nil
        local id     = tonumber(map)
        local recent = mob ~= nil and now - seen.at < (mob.rezen or 0)
        if mob ~= nil and id ~= nil and M.deadly(crew, mob, step) and (recent or native(id, mob.id)) then
            found[#found + 1] = id
        end
    end
    for map, held in pairs(fled) do
        if tonumber(map) ~= nil and held == true then
            found[#found + 1] = tonumber(map)
        end
    end
    table.sort(found)
    return found
end

return M
