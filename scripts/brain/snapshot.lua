local combat = require("brain.data.combat")
local magic  = require("brain.data.spells")
local states = require("brain.data.states")
local fight  = require("brain.policies.combat")

local M = {}

local function failures(brain, bot)
    local result = {}
    for _, state in ipairs(states) do
        for _, task in ipairs(state.tasks) do
            local record = brain:failure(bot, task)
            if record ~= nil then
                result[task] = record
            end
        end
    end
    return result
end

local function grouped(text)
    local names  = {}
    local leader = nil
    local first  = true
    for line in string.gmatch(text or "", "[^\n]+") do
        local name = first == false and string.match(line, "^%s+%*?%s*(%S+)%s*$") or nil
        if name ~= nil then
            table.insert(names, name)
            if string.find(line, "*", 1, true) ~= nil then
                leader = name
            end
        end
        first = false
    end
    return names, leader
end

local function party(brain, bot, names)
    local wanted = {}
    for _, name in ipairs(names) do
        wanted[name] = true
    end
    local found = {}
    for _, entry in ipairs(brain:roster(bot)) do
        if wanted[entry.name] and type(entry.profile) == "table" then
            table.insert(found, entry.profile)
        end
    end
    return found
end

-- The server tells phydef, hit and dam only in its answer to self_info, while a buff is told the moment it lands or
-- ends, so for seconds the numbers miss a buff the list already holds or still hold one it lost. Shifted from the buffs
-- held when they were told (prowess_buffs) to the buffs held now, they always match the list, and what takes a buff's
-- stats back out of them (score.signature) or adds a buff not on (combat.compute_buffs) gets the same answer whenever it
-- reads: a ward from a crewmate moved the plan key 10 phydef off and back on every cast, and every move planned anew
-- (online 20261115-154519, 260 of 292 stale plans).
function M.prowess(seen)
    local result = { phydef = seen.phydef or 0, hit = seen.hit or 0, dam = seen.dam or 0 }
    local told   = {}
    local held   = {}
    for _, name in ipairs(seen.prowess_buffs or seen.buffs or {}) do
        told[name] = true
    end
    for _, name in ipairs(seen.buffs or {}) do
        held[name] = true
    end
    local function shift(name, sign)
        local stats   = (magic.spells[name] or {}).stats or {}
        result.phydef = result.phydef + sign * (stats.buff_phydef or 0)
        result.hit    = result.hit + sign * (stats.buff_hit or 0)
        result.dam    = result.dam + sign * (stats.buff_dam or 0)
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
    return result
end

function M.worn(seen)
    local mine = {}
    for _, learned in ipairs(seen.spells or {}) do
        local data = magic.spells[learned.name]
        -- A ward I know is a buff on me as on anyone I lay it on (보호 and 무장 are cast on their caster too): left out as
        -- cast on others alone, two 진선 saw no 보호 on themselves and cast it 232 times in three minutes, never leaving
        -- their upkeep, while their 검성 fell five times alone (online 20261130-075232).
        mine[learned.name] = data == nil or data.role == "BUFF"
    end
    local result = {}
    local listed = {}
    for _, name in ipairs(seen.buffs or {}) do
        if mine[name] ~= false then
            table.insert(result, name)
            listed[name] = true
        end
    end
    -- The bot takes a countdown that opens after its name was cleared for a delay, which is right only for a spell of
    -- mine that waits on one: a buff a crewmate lays on me again after it ended once (보호, 무장) and an aura's mark,
    -- laid anew every two seconds (파력무참진), are buffs each time. Read as delays, a 검성 saw 보호, 무장 and 파력무참진
    -- on none of its 437 decisions on the floor, its two 진선 cast 보호 1,121 times and their heals 359 in twelve
    -- minutes, and it fell four times (online 20261130-083224).
    for name, left in pairs(seen.buff_left or {}) do
        local data  = magic.spells[name]
        local delay = mine[name] ~= nil and data ~= nil and data.delay ~= nil
        if left > 0 and listed[name] == nil and mine[name] ~= false and delay == false then
            table.insert(result, name)
        end
    end
    table.sort(result)
    return result
end

function M.cooling(seen, cooled)
    local left = {}
    for name, ms in pairs(seen.buff_left or {}) do
        left[name] = ms
    end
    for name, ends in pairs(type(cooled) == "table" and cooled or {}) do
        if ends > (seen.now or 0) then
            left[name] = math.max(left[name] or 0, ends - seen.now)
        end
    end
    return left
end

function M.take(brain, bot)
    local seen           = brain:observe(bot)
    seen.buffs           = M.worn(seen)
    local position       = bot:position()
    local names          = {}
    local listed, leader = grouped(seen.group)
    local stats          = M.prowess(seen)
    for _, name in ipairs(listed) do
        if name ~= bot:name() then
            table.insert(names, name)
        end
    end
    return fight.cover({
        self      = {
            name      = bot:name(),
            level     = seen.level,
            exp       = seen.exp,
            class     = seen.class,
            promotion = seen.promotion,
            gender    = bot:gender(),
            str       = bot:str(),
            dex       = bot:dex(),
            int       = bot:int(),
            nation    = seen.nation,
            ghost     = seen.ghost,
            online    = seen.online,
            hp        = seen.hp,
            max_hp    = seen.max_hp,
            mp        = seen.mp,
            max_mp    = seen.max_mp,
            money     = seen.money,
            phydef    = stats.phydef,
            dam       = stats.dam,
            hit       = stats.hit,
            struck    = seen.struck,
            casted    = seen.casted,
            swung     = seen.swung,
            grouping  = seen.grouping,
            cloaked   = seen.cloaked,
            riding    = seen.riding,
        },
        buffs     = seen.buffs,
        buff_left = M.cooling(seen, brain:recall(bot, "cooled")),
        spells    = seen.spells,
        gear      = brain:worn(bot),
        bag       = { items = brain:inventory(bot), used = seen.bag, capacity = seen.capacity },
        world     = {
            map      = seen.map,
            x        = position[1],
            y        = position[2],
            mobs     = brain:mobs(bot),
            occupied = brain:occupied(bot, names),
            items    = brain:items(bot),
            dialog   = seen.dialog,
            no_spell = seen.no_spell,
            aside    = brain:aside(bot),
        },
        record    = {
            current  = brain:state(bot),
            failures = failures(brain, bot),
            death    = brain:death(bot),
            jumped   = seen.jumped,
            memory   = brain:recall(bot),
        },
        pace      = setmetatable({ step = combat.walk }, { __index = seen.pace }),
        now       = seen.now,
        persona   = brain:persona(bot),
        group     = names,
        leader    = leader,
        party     = party(brain, bot, names),
    })
end

return M
