local magic = require("crew.data.spells")

local M = {}

M.posted = {}

local NONE = {}

function M.prowess(seen)
    local result = { defense = seen.defense or 0, hit = seen.hit or 0, dam = seen.dam or 0 }
    local told   = {}
    local held   = {}
    for _, name in ipairs(seen.prowess_buffs or seen.buffs or NONE) do
        told[name] = true
    end
    for _, name in ipairs(seen.buffs or NONE) do
        held[name] = true
    end
    local function shift(name, sign)
        local stats    = (magic.spells[name] or NONE).stats or NONE
        result.defense = result.defense + sign * (stats.buff_defense or 0)
        result.hit     = result.hit + sign * (stats.buff_hit or 0)
        result.dam     = result.dam + sign * (stats.buff_dam or 0)
    end
    for name in pairs(held) do
        if told[name] == nil then
            shift(name, 1)
        end
    end
    for name in pairs(told) do
        if held[name] == nil then
            shift(name, -1)
        end
    end
    result.armor = result.defense
    for name in pairs(held) do
        result.armor = result.armor - (((magic.spells[name] or NONE).stats or NONE).buff_defense or 0)
    end
    return result
end

function M.worn(seen)
    local mine = {}
    for _, learned in ipairs(seen.spells or NONE) do
        local data         = magic.spells[learned.name]
        mine[learned.name] = data == nil or data.role == "BUFF" or (data.role == "DEBUFF" and data.delay == nil)
    end
    local result = {}
    for _, name in ipairs(seen.buffs or NONE) do
        if mine[name] ~= false then
            table.insert(result, name)
        end
    end
    table.sort(result)
    return result
end

function M.build(seen, name, int, place, gear, grouped, memory)
    local stats = M.prowess(seen)
    return {
        self      = {
            name      = name,
            level     = seen.level,
            class     = seen.class,
            promotion = seen.promotion,
            int       = int,
            ghost     = seen.ghost,
            hp        = seen.hp,
            max_hp    = seen.max_hp,
            mp        = seen.mp,
            max_mp    = seen.max_mp,
            money     = seen.money,
            defense   = stats.defense,
            armor     = stats.armor,
            dam       = stats.dam,
            hit       = stats.hit,
            grouping  = seen.grouping,
            nation    = seen.nation,
        },
        spells    = seen.spells,
        buffs     = M.worn(seen),
        buff_left = grouped and seen.buff_left or nil,
        gear      = gear,
        bag       = { used = seen.bag, capacity = seen.capacity },
        world     = place,
        now       = seen.now,
        grouped   = grouped,
        servicing = memory.servicing,
        course    = memory.course,
        looted    = memory.looted or 0,
        corpse    = memory.corpse,
        buried    = memory.buried,
        shared    = memory.shared,
        gift      = memory.gift,
        doing     = memory.doing,
        proposal  = memory.proposal,
        vote      = memory.vote,
        flight    = memory.flight,
    }
end

function M.share(brain, bot, key, value)
    brain:remember(bot, key, value)
    local last = M.posted[bot:name()]
    if last ~= nil then
        last[key] = value
        brain:post(bot, last)
    end
end

return M
