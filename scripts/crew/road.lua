local combat  = require("crew.data.combat")
local hunting = require("crew.data.hunting")
local magic   = require("crew.data.spells")
local field   = require("crew.field")
local post    = require("crew.post")
local rain    = require("crew.rain")
local tactics = require("crew.tactics")

local M = {}

local function held(seen)
    local found = {}
    for _, name in ipairs(seen.buffs or {}) do
        found[name] = magic.spells[name]
    end
    return found
end

local function price(seen, spell)
    return type(spell.mp) == "function" and spell.mp(seen) or spell.mp or 0
end

local function strikes(kind, mob)
    local attack = combat.attacks[kind.attack] or combat.attacks.NONE
    return attack.hits and (attack.seeks or (mob.ratio or 1) < 1) and (kind.damage or 0) > 0 and (kind.speed or 0) > 0
end

function M.harm(seen, damage, boon)
    local stats  = boon ~= nil and boon.stats or {}
    local derate = 1000 + (stats.damage_derate or 0)
    for _, spell in pairs(held(seen)) do
        derate = derate + ((spell.stats or {}).damage_derate or 0)
    end
    return tactics.soak(math.ceil(damage), post.prowess(seen).defense + (stats.buff_defense or 0)) * 1000 // derate
end

function M.dose(seen, cures, till)
    local tick, total = 0, 0
    local lifted      = nil
    for _, name in ipairs(cures or {}) do
        lifted       = lifted or {}
        lifted[name] = true
    end
    for name, spell in pairs(held(seen)) do
        if (spell.dot or 0) > 0 and (lifted == nil or lifted[name] == true) then
            local hurt = math.min(seen.max_hp * spell.dot // 1, spell.dot_cap or math.huge)
            local left = (seen.buff_left or {})[name] or spell.buff_time * 1000
            tick       = tick + hurt
            total      = total + hurt * (math.min(left, till or left) // combat.buff_tick)
        end
    end
    return tick, total
end

local function hits(kind, mob, here, now, span)
    local due = math.max(0, (mob.acted or 0) + kind.speed - now) + math.max(0, math.abs(mob.x - here[1]) + math.abs(mob.y - here[2]) - 1) * kind.speed
    return due <= span and (span - due) // kind.speed + 1 or 0
end

local function sighted(mob, here)
    return math.abs(mob.x - here[1]) <= combat.sight.x and math.abs(mob.y - here[2]) <= combat.sight.y
end

function M.siege(seen, mobs, here, span)
    local flow = 0
    for _, mob in ipairs(mobs) do
        local kind = hunting.mobs[mob.id]
        if kind ~= nil and strikes(kind, mob) and sighted(mob, here) then
            flow = flow + (((kind.least or kind.damage) + kind.damage) / 2 + rain.extra(kind)) * span / kind.speed + rain.flow(kind) * span
        end
    end
    return flow > 0 and M.harm(seen, flow) or 0
end

function M.fall(seen, mobs, here, face, span)
    if seen.ghost == true or (seen.max_hp or 0) <= 0 then
        return 0
    end
    local shots = {}
    for _, mob in ipairs(mobs) do
        local kind = hunting.mobs[mob.id]
        if kind ~= nil and strikes(kind, mob) then
            local back = face ~= nil and mob.x == here[1] - field.DX[face] and mob.y == here[2] - field.DY[face]
            local hurt = M.harm(seen, rain.blow(kind)) * (back and combat.behind or 1)
            for _ = 1, hits(kind, mob, here, seen.now or 0, span) do
                shots[#shots + 1] = { odds = 1 - combat.critical.chance, damage = hurt }
                shots[#shots + 1] = { odds = combat.critical.chance, damage = hurt * combat.critical.factor }
            end
            for _, shot in ipairs(sighted(mob, here) and rain.shots(kind, true) or {}) do
                shots[#shots + 1] = { odds = shot.odds, damage = M.harm(seen, shot.damage) }
            end
        end
    end
    local tick = #shots > 0 and M.dose(seen) or 0
    return #shots > 0 and rain.sink(shots, math.max(1, seen.hp - M.harm(seen, tick) * math.ceil(span / combat.buff_tick))) or 0
end

function M.respite(cures, mobs, here)
    local rate = 0
    for _, mob in ipairs(mobs) do
        local kind = hunting.mobs[mob.id]
        if kind ~= nil and strikes(kind, mob) and sighted(mob, here) then
            for _, hex in ipairs(kind.hexes or {}) do
                for _, name in ipairs(cures) do
                    rate = rate + (hex.spell == name and hex.chance > 0 and 1 / rain.interval(hex, kind.speed) or 0)
                end
            end
        end
    end
    return rate > 0 and 1 / rate or math.huge
end

function M.brink(seen, map)
    local land = tactics.landing(map)
    return land ~= nil and (seen.max_hp or 0) > 0 and M.harm(seen, land.damage * #field.DX) * combat.critical.factor or 0
end

function M.tolls(unit)
    local found = {}
    local rows  = 2 * combat.sight.y + 1
    for id, kind in pairs(hunting.mobs) do
        if strikes(kind, {}) then
            found[id] = (rain.blow(kind) + rain.flow(kind) * rows * combat.walk) * rows / unit
        end
    end
    return found
end

function M.menaced(mobs)
    for _, mob in ipairs(mobs) do
        local kind = hunting.mobs[mob.id]
        if kind ~= nil and strikes(kind, mob) then
            return true
        end
    end
    return false
end

local function mender(seen)
    local best = nil
    for _, learned in ipairs(seen.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "HEAL" and type(spell.hp) == "number" and price(seen, spell) <= (seen.max_mp or 0) and (best == nil or spell.hp > best.hp) then
            best = { hp = spell.hp, mp = price(seen, spell) }
        end
    end
    return best
end

local function charger(seen)
    for _, learned in ipairs(seen.no_spell ~= true and seen.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "CHARGE" then
            return { spell = learned.name, slot = learned.slot, mp = price(seen, spell), cost = math.max(0, math.min(seen.max_mp * spell.hp_cost // 1, seen.hp - spell.hp_floor)) }
        end
    end
    return nil
end

function M.parched(seen)
    local mend = mender(seen)
    return mend ~= nil and mend.mp > (seen.mp or 0) and charger(seen) ~= nil
end

function M.refuel(seen, mobs, here, span, ahead, drink, spent)
    local mend, charge = mender(seen), charger(seen)
    if M.parched(seen) == false or spent[charge.spell] ~= nil or M.siege(seen, mobs, here, span) >= mend.hp then
        return nil
    end
    local _, dose = M.dose(seen)
    if dose > 0 and seen.hp - charge.cost <= M.harm(seen, dose) then
        return nil
    end
    local need = math.max(0, (ahead.harm > 0 and M.harm(seen, ahead.harm) or 0) - seen.hp)
    local gain = math.min(need, seen.max_mp // mend.mp * mend.hp - charge.cost)
    if gain <= charge.cost then
        return nil
    elseif charge.mp <= (seen.mp or 0) then
        return { spell = charge.spell, slot = charge.slot, gain = gain }
    elseif drink ~= nil and spent[drink] == nil then
        return { item = drink, gain = gain }
    end
    return nil
end

function M.tend(seen, mobs, here, span, heal, rest, hurt, ahead, spent)
    if seen.ghost == true or (seen.max_hp or 0) <= 0 then
        return nil
    end
    local loss = M.siege(seen, mobs, here, span)
    local best = nil
    if heal ~= nil and spent[heal.spell or heal.item] == nil and seen.hp + heal.hp <= seen.max_hp and heal.hp > loss and
        (hurt or seen.hp <= M.harm(seen, ahead.harm)) then
        best = { spell = heal.spell, slot = heal.slot, item = heal.item, gain = heal.hp }
    end
    local least = math.max(loss, rest, heal ~= nil and heal.hp or 0)
    for _, learned in ipairs(seen.no_spell ~= true and seen.spells or {}) do
        local spell = magic.spells[learned.name]
        local gain  = 0
        if spell ~= nil and spent[learned.name] == nil and price(seen, spell) <= (seen.mp or 0) then
            if spell.role == "CURE" then
                local _, total = M.dose(seen, spell.cures, M.respite(spell.cures, mobs, here))
                gain           = total > 0 and M.harm(seen, total) or 0
            elseif spell.role == "BUFF" and spell.self == true and spell.delay == nil and held(seen)[learned.name] == nil and spell.stats ~= nil and
                ((spell.stats.damage_derate or 0) > 0 or (spell.stats.buff_defense or 0) < 0) and ahead.harm > 0 then
                gain = (M.harm(seen, ahead.harm) - M.harm(seen, ahead.harm, spell)) * math.min(1, spell.buff_time * 1000 / ahead.time)
            end
        end
        if gain > least and (best == nil or gain > best.gain) then
            best = { spell = learned.name, slot = learned.slot, gain = gain }
        end
    end
    return best
end

return M
