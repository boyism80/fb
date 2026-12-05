local json   = require("sim.world.json")
local spells = require("crew.data.spells")

local M = {}

local TICK     = 1000
local SAMPLE   = 5000
local POST     = 2000
local KEEP     = 120
local SEGMENTS = 200
local EVENTS   = 40
local CLASS    = { WARRIOR = "전사", ROGUE = "도적", MAGE = "주술사", POET = "도사" }
local SERVICE  = { SUPPLY = true, SELL = true, OUTFIT = true, LEARN = true, EQUIP = true, JOB = true, BOARD = true }
local RESTING  = { REST = true, RECOVER = true }
local KINDS    = {
    STRIKE = "strike",
    HEAL = "heal",
    REVIVE = "heal",
    CURE = "heal",
    CHARGE = "mana",
    TRANSFER = "mana",
    BUFF = "buff",
    ENCHANT = "buff",
    AURA = "buff",
    SHOUT = "buff",
    ATTACK = "attack",
    AREA = "attack",
    DEBUFF = "attack",
    TAUNT = "attack",
    AMBUSH = "attack",
}

local units  = {}
local serial = 0

local function kind(name)
    if name == "SWING" then
        return "swing"
    end
    local spell = spells.spells[name]
    if spell == nil then
        return "item"
    elseif spell.role == "BUFF" and spell.trigger == "EMERGENCY" then
        return "guard"
    end
    return KINDS[spell.role] or "other"
end

local function doing(mind, bot, seen)
    if seen.ghost then
        return "dead", nil
    end
    local state    = mind:state(bot)
    local progress = mind:progress(bot)
    local task     = progress ~= nil and progress.task ~= "" and progress.task or nil
    local name     = state ~= nil and state.name or nil
    if task == "ESCAPE" then
        return "flee", task
    elseif task == "AID" or task == "REVIVE" then
        return "aid", task
    elseif RESTING[task] then
        return "rest", task
    elseif SERVICE[task] or name == "PREPARE" then
        return "service", task
    elseif name == "HUNT" then
        return "hunt", task
    elseif name == "TRAVEL" or name == "RETURN" or task == "TRAFFIC" then
        return "move", task
    end
    return "wait", task
end

local function ground(mind, bot)
    for _, key in ipairs({ "commit", "solo", "ground" }) do
        local name = mind:recall(bot, key)
        if type(name) == "string" then
            return name
        end
    end
    return nil
end

local function map_name(id)
    local model = id ~= nil and id2map(id) or nil
    return model ~= nil and model:name() or tostring(id)
end

local function extend(list, t, w, task, limit)
    local last = list[#list]
    if last ~= nil and last.w == w and last.task == task then
        last.to = t
        return false
    end
    if last ~= nil then
        last.to = t
    end
    table.insert(list, { from = t, to = t, w = w, task = task })
    if #list > limit then
        table.remove(list, 1)
    end
    return true
end

local function tell(unit, t, kind, text, sub)
    table.insert(unit.events, { t = t, kind = kind, text = text, sub = sub })
    if #unit.events > EVENTS then
        table.remove(unit.events, 1)
    end
end

local function counted(unit, mind, bot)
    local counts = mind:recall(bot, "ledger")
    if type(counts) ~= "table" or counts.since ~= unit.since or counts.kills == nil then
        return nil
    end
    return counts
end

local function post(unit, now)
    if unit.posted ~= nil and now - unit.posted < POST and unit.done ~= true then
        return
    end
    unit.posted = now
    local list  = {}
    for _, entry in ipairs(units) do
        local members = {}
        local skills  = {}
        local band    = {}
        for _, member in ipairs(entry.members) do
            table.insert(members, member.view)
            local used = {}
            for name, n in pairs(member.uses) do
                table.insert(used, { name = name == "SWING" and "평타" or name, kind = kind(name), n = n })
            end
            table.insert(skills, used)
            table.insert(band, member.band)
        end
        table.insert(list, {
            key = entry.key,
            kind = entry.kind,
            title = entry.title,
            watched = entry.watched,
            done = entry.done,
            flags = entry.flags,
            members = members,
            series = entry.series,
            skills = skills,
            band = band,
            maps = entry.maps,
            events = entry.events,
        })
    end
    unit.ctx:progress(json.encode({ units = list }))
end

function M.open(ctx, key, names, base)
    serial     = serial + 1
    local unit = {
        ctx = ctx,
        key = key,
        base = base,
        kind = #names == 1 and "solo" or "group",
        title = table.concat(names, " + "),
        since = string.format("%d-%d-%d", os.time(), key, serial),
        watched = 0,
        members = {},
        series = {},
        maps = {},
        events = {},
        flags = {},
    }
    for index, name in ipairs(names) do
        unit.members[index] = { profile = name, uses = {}, band = {}, heal = 0, deaths = 0, escapes = 0 }
    end
    for index = #units, 1, -1 do
        if units[index].key == key then
            table.remove(units, index)
        end
    end
    table.insert(units, unit)
    table.sort(units, function(left, right) return left.key < right.key end)
    return unit
end

function M.sample(unit, minds)
    local ctx  = unit.ctx
    local lead = minds[1]:observe(ctx:bot(unit.base))
    if unit.ticked ~= nil and lead.now - unit.ticked < TICK and unit.done ~= true then
        return
    end
    unit.ticked = lead.now
    local now   = nil
    local where = {}
    local split = 0
    for index, member in ipairs(unit.members) do
        local bot  = ctx:bot(unit.base + index - 1)
        local mind = minds[index]
        local seen = mind:observe(bot)
        now        = now or seen.now
        unit.t0    = unit.t0 or now
        local t    = (now - unit.t0) // 1000
        if member.exp0 == nil then
            member.exp0 = seen.exp or 0
        end
        local ratio = (seen.max_hp or 0) > 0 and seen.hp * 100 // seen.max_hp or 0
        if member.hp ~= nil and seen.ghost ~= true and member.ghost ~= true and seen.hp > member.hp then
            member.heal = member.heal + seen.hp - member.hp
        end
        if seen.ghost == true and member.ghost == false then
            member.deaths = member.deaths + 1
            tell(unit, t, "death", string.format("%s 사망", bot:name()), map_name(seen.map))
        elseif seen.ghost ~= true and member.ghost == true then
            tell(unit, t, "revive", string.format("%s 부활", bot:name()), map_name(seen.map))
        end
        member.hp     = seen.hp
        member.exp    = seen.exp or 0
        member.ghost  = seen.ghost == true
        member.low    = math.min(member.low or 100, seen.ghost and 0 or ratio)
        local w, task = doing(mind, bot, seen)
        if extend(member.band, t, w, task, SEGMENTS) and w == "flee" then
            member.escapes = member.escapes + 1
            tell(unit, t, "flee", string.format("%s 도주", bot:name()),
                string.format("%s · 체력 %d%%", map_name(seen.map), ratio))
        end
        local counts = counted(unit, mind, bot)
        if counts ~= nil then
            member.uses = counts.uses or {}
        end
        member.counts = counts
        local place   = ground(mind, bot)
        local map     = map_name(seen.map)
        if index == 1 then
            if place ~= nil and place ~= unit.ground then
                tell(unit, t, "ground", string.format("%s 사냥터로", place), nil)
                unit.ground = place
            end
            extend(unit.maps, t, map, nil, SEGMENTS)
        end
        if where[seen.map] == nil then
            where[seen.map] = true
            split           = split + 1
        end
        member.view = {
            name = bot:name(),
            profile = member.profile,
            class = CLASS[seen.class] or seen.class,
            level = seen.level,
            hp = seen.hp,
            max_hp = seen.max_hp,
            mp = seen.mp,
            max_mp = seen.max_mp,
            ghost = member.ghost,
            doing = w,
            task = task,
            map = map,
            ground = place,
            deaths = member.deaths,
            escapes = member.escapes,
        }
    end
    if now == nil then
        return
    end
    local t      = (now - unit.t0) // 1000
    unit.watched = now - unit.t0
    if split > 1 and unit.apart == nil then
        unit.apart = t
        tell(unit, t, "split", "흩어짐", string.format("맵 %d곳", split))
    elseif split <= 1 then
        unit.apart = nil
    end
    unit.flags = unit.apart ~= nil and { { text = string.format("흩어짐 %d초", t - unit.apart) } } or {}
    if unit.sampled == nil or now - unit.sampled >= SAMPLE then
        unit.sampled = now
        local point  = { t = t, m = {} }
        for _, member in ipairs(unit.members) do
            local counts = member.counts or {}
            table.insert(point.m, {
                k = counts.kills or 0,
                e = member.exp - member.exp0,
                s = counts.strikes or 0,
                h = member.heal,
                c = counts.cast or 0,
                d = counts.damage or 0,
                a = counts.strike_hp or 0,
                l = member.low or 100,
            })
            member.low = nil
        end
        table.insert(unit.series, point)
        if #unit.series > KEEP then
            table.remove(unit.series, 1)
        end
    end
    post(unit, now)
end

function M.close(unit, minds, passed)
    M.sample(unit, minds)
    local t   = (unit.watched or 0) // 1000
    unit.done = true
    tell(unit, t, passed and "done" or "fail", passed and "관찰 끝 · 통과" or "관찰 끝 · 실패", nil)
    for index, member in ipairs(unit.members) do
        local counts = member.counts or {}
        log("debug", string.format("[crew:live] member=%d seconds=%d kills=%d exp=%.0f from=%.0f deaths=%d escapes=%d healed=%.0f strikes=%d", index, t, counts.kills or 0,
            member.exp or 0, member.exp0 or 0, member.deaths or 0, member.escapes or 0, member.heal or 0, counts.strikes or 0))
    end
    post(unit, unit.posted or 0)
end

return M
