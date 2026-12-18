local combat = require("crew.data.combat")
local magic  = require("crew.data.spells")
local growth = require("crew.data.growth")

local M = {}

local NONE = {}

function M.warding(name)
    local spell = magic.spells[name]
    local boost = spell ~= nil and spell.boost or NONE
    return spell ~= nil and spell.role == "BUFF" and spell.type == "TARGET" and spell.others == true and spell.delay == nil and
        ((boost.damage_derate or 0) > 0 or (boost.buff_defense or 0) > 0)
end

function M.wards(members)
    local found = {}
    for _, member in ipairs(members) do
        if member.self.ghost ~= true then
            for _, learned in ipairs(member.spells or NONE) do
                if M.warding(learned.name) then
                    found[learned.name] = true
                end
            end
        end
    end
    return found
end

function M.defence(member, wards)
    local defense = member.self.defense or 0
    for _, name in ipairs(member.buffs or NONE) do
        local spell = magic.spells[name]
        local stats = spell ~= nil and spell.delay == nil and spell.stats or NONE
        defense     = defense - (stats.buff_defense or 0)
    end
    for name in pairs(wards) do
        defense = defense + ((magic.spells[name].stats or NONE).buff_defense or 0)
    end
    return defense
end

function M.accuracy(hit, facing)
    local turned           = facing ~= nil and combat.hit[facing] or nil
    local low, least, full = combat.hit.floor, combat.hit.min, combat.hit.front
    if turned ~= nil then
        low, least, full = combat.hit.front, turned.from, turned.at
    end
    local rate = least + math.floor((hit - low) * (combat.hit.max - least) / (full - low))
    return math.max(combat.hit.min, math.min(combat.hit.max, rate)) / 100.0
end

function M.flank(hit)
    local front = M.accuracy(hit)
    return { side = M.accuracy(hit, "side") / front, back = M.accuracy(hit, "back") / front }
end

function M.swing(member, weapon)
    local active = {}
    for _, name in ipairs(member.buffs or NONE) do
        active[name] = true
    end
    local echoes = {}
    for _, name in ipairs(magic.echoes or NONE) do
        echoes[name] = true
    end
    local rate, hit, dam, enchant, echo = 0, 0, 0, 0, 1
    for _, learned in ipairs(member.spells or NONE) do
        local spell = magic.spells[learned.name]
        local boost = spell ~= nil and spell.boost or NONE
        local stats = active[learned.name] and NONE or boost
        if spell ~= nil and spell.role == "BUFF" and spell.self ~= false then
            rate = math.max(rate, (boost.damage_rate or 0) / 1000)
            hit  = hit + (stats.buff_hit or 0)
            dam  = dam + (stats.buff_dam or 0)
            echo = echo + (echoes[learned.name] and 1 or 0)
        elseif spell ~= nil and spell.role == "ENCHANT" then
            enchant = math.max(enchant, spell.damage or 0)
        end
    end
    for name in pairs(active) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.role == "AURA" then
            rate = rate + ((spell.boost or NONE).damage_rate or 0) / 1000
        end
    end
    local range = weapon ~= nil and weapon.small or combat.bare
    local base  = (math.max(1, range.min) + math.max(range.min, range.max)) / 2.0
    local boost = 1.0 + (weapon ~= nil and weapon.small ~= nil and enchant or 0) / 100.0
    local crit  = 1.0 + combat.critical.chance * (combat.critical.factor - 1)
    local aimed = (member.self.hit or 0) + hit
    return M.accuracy(aimed) * base * ((1.0 + rate) * boost + ((member.self.dam or 0) + dam) * combat.dam) * crit * echo, aimed
end

function M.cap(member)
    local levels = growth[member.self.class]
    local now    = levels ~= nil and levels[member.self.level] or nil
    if now == nil or levels[member.self.level + 1] == nil then
        return math.huge
    end
    return ((levels[member.self.level + 1].exp - now.exp) / 100.0 * combat.exp_limit + 1) // 1
end

function M.of(member, wards, weapon, armed)
    local known = {}
    for _, learned in ipairs(member.spells or NONE) do
        known[learned.name] = learned.slot
    end
    local swing, aimed = 0, nil
    if armed then
        swing, aimed = M.swing(member, weapon)
    end
    return {
        max_hp  = member.self.max_hp or 0,
        max_mp  = member.self.max_mp or 0,
        defense = M.defence(member, wards),
        spells  = known,
        swing   = swing,
        flank   = aimed ~= nil and M.flank(aimed) or nil,
        cap     = M.cap(member),
        class   = member.self.class,
        rank    = (member.self.level or 0) + (member.self.promotion or 0) * combat.group.step,
        bite    = member.self.bite or 0,
        int     = member.self.int or 0,
        sip     = member.self.sip or 0,
        wants   = member.self.wants,
    }
end

return M
