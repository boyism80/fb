local json   = require("sim.world.json")
local spells = require("crew.data.spells")
local online = require("crew.online")

local M = {}

local TICK     = 1000
local IDLE     = 5000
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

local function tell(list, t, kind, text, sub)
    serial = serial + 1
    table.insert(list, { t = t, kind = kind, text = text, sub = sub, n = serial })
    if #list > EVENTS then
        table.remove(list, 1)
    end
end

local function roster(text)
    local names, lead, first = {}, nil, true
    for line in string.gmatch(text or "", "[^\n]+") do
        local name = first == false and string.match(line, "^%s+%*?%s*(%S+)%s*$") or nil
        if name ~= nil then
            table.insert(names, name)
            lead = string.find(line, "*", 1, true) ~= nil and name or lead
        end
        first = false
    end
    return names, lead
end

local function parties(unit)
    local slot = {}
    for index, member in ipairs(unit.members) do
        if member.view ~= nil then
            slot[member.view.name] = index
        end
    end
    local taken, list = {}, {}
    for index, member in ipairs(unit.members) do
        if taken[index] == nil and member.view ~= nil then
            local picked = { index }
            taken[index] = true
            for _, name in ipairs(member.mates or {}) do
                local other = slot[name]
                if other ~= nil and taken[other] == nil then
                    taken[other] = true
                    table.insert(picked, other)
                end
            end
            local lead = slot[member.lead or ""]
            table.sort(picked, function(left, right)
                if (left == lead) ~= (right == lead) then
                    return left == lead
                end
                return left < right
            end)
            table.insert(list, { key = string.format("%s/%s", tostring(unit.key), unit.members[picked[1]].view.name), slots = picked })
        end
    end
    return list
end

local function project(unit, party)
    local members, skills, band, titles, events = {}, {}, {}, {}, {}
    for order, index in ipairs(party.slots) do
        local member = unit.members[index]
        table.insert(members, member.view)
        table.insert(titles, member.profile)
        local used = {}
        for name, n in pairs(member.uses) do
            table.insert(used, { name = name == "SWING" and "평타" or name, kind = kind(name), n = n })
        end
        table.insert(skills, used)
        table.insert(band, member.band)
        for _, event in ipairs(member.events) do
            if event.kind ~= "ground" or order == 1 then
                table.insert(events, event)
            end
        end
    end
    for _, list in ipairs({ unit.loose[party.key] or {}, unit.events }) do
        for _, event in ipairs(list) do
            table.insert(events, event)
        end
    end
    table.sort(events, function(left, right) return left.n < right.n end)
    local kept = {}
    for index = math.max(1, #events - EVENTS + 1), #events do
        local event = events[index]
        table.insert(kept, { t = event.t, kind = event.kind, text = event.text, sub = event.sub })
    end
    local series = {}
    for _, point in ipairs(unit.series) do
        local m = {}
        for _, index in ipairs(party.slots) do
            table.insert(m, point.m[index])
        end
        table.insert(series, { t = point.t, m = m })
    end
    local apart = unit.apart[party.key]
    return {
        key = party.key,
        kind = #party.slots == 1 and "solo" or "group",
        title = table.concat(titles, " + "),
        watched = unit.watched,
        done = unit.done,
        flags = apart ~= nil and { { text = string.format("흩어짐 %d초", (unit.t or apart) - apart) } } or {},
        members = members,
        series = series,
        skills = skills,
        band = band,
        maps = unit.members[party.slots[1]].maps,
        events = kept,
    }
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
        for _, party in ipairs(parties(entry)) do
            table.insert(list, project(entry, party))
        end
    end
    unit.ctx:progress(json.encode({ units = list }))
end

function M.open(ctx, key, names, base)
    serial     = serial + 1
    local unit = {
        ctx = ctx,
        key = key,
        base = base,
        since = string.format("%d-%d-%d", os.time(), key, serial),
        watched = 0,
        members = {},
        series = {},
        events = {},
        loose = {},
        apart = {},
    }
    for index, name in ipairs(names) do
        unit.members[index] = { profile = name, uses = {}, band = {}, maps = {}, events = {}, heal = 0, deaths = 0, escapes = 0 }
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

function M.stalls(ctx, base, count, minds, halts, waits, crew)
    local pauses = {}
    for index = 1, count do
        local bot = ctx:bot(base + index - 1)
        pauses[bot:name()] = minds[index]:idling(bot)
    end
    for index = 1, count do
        local bot   = ctx:bot(base + index - 1)
        local pause = pauses[bot:name()]
        if pause ~= nil and pause.span >= IDLE then
            local alone = true
            if pause.awaits ~= true and pause.reason:sub(1, 5) == "CREW/" then
                local mates = crew ~= nil and crew(bot, minds[index]) or pauses
                for mate in pairs(mates) do
                    alone = alone and (mate == bot:name() or (pauses[mate] ~= nil and pauses[mate].span >= IDLE))
                end
            end
            local kept = pause.awaits and waits or halts
            if alone then
                local longest = kept[index]
                if longest == nil or longest.last ~= pause.reason then
                    log("debug", string.format("[crew:%s] bot=%s reason=%s map=%s", pause.awaits and "wait" or "halt", bot:name(), pause.reason, tostring(bot:map())))
                end
                if longest == nil or pause.span > longest.span then
                    longest = { reason = pause.reason, span = pause.span }
                end
                longest.last = pause.reason
                kept[index]  = longest
            end
        end
    end
end

function M.sample(unit, minds)
    local ctx  = unit.ctx
    local lead = minds[1]:observe(ctx:bot(unit.base))
    if unit.ticked ~= nil and lead.now - unit.ticked < TICK and unit.done ~= true then
        return
    end
    unit.ticked = lead.now
    local now = nil
    unit.halts, unit.waits = unit.halts or {}, unit.waits or {}
    M.stalls(ctx, unit.base, #unit.members, minds, unit.halts, unit.waits, unit.crew)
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
        if member.mind ~= mind then
            member.mind, member.fell = mind, 0
        end
        local fallen = online.tally(member, mind:falls(bot)) > 0
        if fallen then
            tell(member.events, t, "death", string.format("%s 사망", bot:name()), map_name(seen.map))
        end
        if seen.ghost ~= true and (fallen or member.ghost == true) then
            tell(member.events, t, "revive", string.format("%s 부활", bot:name()), map_name(seen.map))
        end
        member.hp     = seen.hp
        member.exp    = seen.exp or 0
        member.ghost  = seen.ghost == true
        member.low    = math.min(member.low or 100, seen.ghost and 0 or ratio)
        local w, task = doing(mind, bot, seen)
        if extend(member.band, t, w, task, SEGMENTS) and w == "flee" then
            member.escapes = member.escapes + 1
            tell(member.events, t, "flee", string.format("%s 도주", bot:name()),
                string.format("%s · 체력 %d%%", map_name(seen.map), ratio))
        end
        local counts = counted(unit, mind, bot)
        if counts ~= nil then
            member.uses = counts.uses or {}
        end
        member.counts = counts
        local place   = ground(mind, bot)
        local map     = map_name(seen.map)
        if place ~= nil and place ~= member.ground then
            tell(member.events, t, "ground", string.format("%s 사냥터로", place), nil)
            member.ground = place
        end
        extend(member.maps, t, map, nil, SEGMENTS)
        member.where              = seen.map
        member.mates, member.lead = roster(seen.group)
        member.view               = {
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
            mates = member.mates,
            lead = member.lead,
        }
    end
    if now == nil then
        return
    end
    local t      = (now - unit.t0) // 1000
    unit.watched = now - unit.t0
    unit.t       = t
    local apart  = {}
    for _, party in ipairs(parties(unit)) do
        local where, split = {}, 0
        for _, index in ipairs(party.slots) do
            local map = unit.members[index].where
            if where[map] == nil then
                where[map] = true
                split      = split + 1
            end
        end
        if split > 1 then
            apart[party.key] = unit.apart[party.key] or t
            if unit.apart[party.key] == nil then
                unit.loose[party.key] = unit.loose[party.key] or {}
                tell(unit.loose[party.key], t, "split", "흩어짐", string.format("맵 %d곳", split))
            end
        end
    end
    unit.apart = apart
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
    tell(unit.events, t, passed and "done" or "fail", passed and "관찰 끝 · 통과" or "관찰 끝 · 실패", nil)
    for index, member in ipairs(unit.members) do
        local counts = member.counts or {}
        log("debug", string.format("[crew:live] member=%d seconds=%d kills=%d exp=%.0f from=%.0f deaths=%d escapes=%d healed=%.0f strikes=%d", index, t, counts.kills or 0,
            member.exp or 0, member.exp0 or 0, member.deaths or 0, member.escapes or 0, member.heal or 0, counts.strikes or 0))
    end
    post(unit, unit.posted or 0)
end

return M
