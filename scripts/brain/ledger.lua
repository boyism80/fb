local spells = require("brain.data.spells")

local M = {}

local PUBLISH = 2000000
local LANDED  = { DONE = true, STRUCK = true, KILLED = true }

local books = {}

local function role(name)
    local spell = spells.spells[name]
    return spell ~= nil and spell.role or nil
end

local function open(brain, bot)
    local now  = clock()
    local name = bot:name()
    local book = books[name]
    if book ~= nil and now - book.checked < PUBLISH then
        return book.since ~= nil and book or nil
    end
    local asked = brain:recall(bot, "ledger")
    local since = type(asked) == "table" and asked.since or nil
    if book == nil or book.since ~= since then
        book = { since = since, kills = 0, strikes = 0, strike_hp = 0, cast = 0, damage = 0, uses = {}, published = nil }
        books[name] = book
    end
    book.checked = now
    return since ~= nil and book or nil
end

local function publish(brain, bot, book)
    local now = clock()
    if book.published ~= nil and now - book.published < PUBLISH then
        return
    end
    book.published = now
    brain:remember(bot, "ledger", {
        since = book.since,
        kills = book.kills,
        strikes = book.strikes,
        strike_hp = math.floor(book.strike_hp),
        cast = math.floor(book.cast),
        damage = math.floor(book.damage),
        uses = book.uses,
    })
end

local function crew(seen)
    local count = 0
    local first = true
    for line in string.gmatch(seen.group or "", "[^\n]+") do
        if first == false and string.match(line, "^%s+%*?%s*(%S+)%s*$") ~= nil then
            count = count + 1
        end
        first = false
    end
    return math.max(count - 1, 1)
end

local function healed(name, mp, seen)
    local spell = spells.spells[name]
    if spell == nil or spell.role ~= "HEAL" then
        return 0
    end
    if type(spell.hp) ~= "function" then
        return spell.hp or 0
    end
    local others = spell.group and crew(seen) or 1
    return spell.hp({ mp = mp, hp = seen.hp, max_hp = seen.max_hp, crew = others }) * others
end

function M.engage(brain, bot, action, event, seen, struck, target)
    if LANDED[event.type] ~= true then
        return
    end
    local book = open(brain, bot)
    if book == nil then
        return
    end
    local maneuver = action.maneuver
    local name     = action.key or "SWING"
    if maneuver.kind == MANEUVER.CAST then
        for _, learned in ipairs(seen.spells or {}) do
            if learned.slot == maneuver.slot then
                name = learned.name
            end
        end
    elseif maneuver.kind == MANEUVER.USE then
        name = maneuver.item or name
    end
    book.uses[name] = (book.uses[name] or 0) + 1
    book.cast       = book.cast + healed(name, seen.mp, seen)
    if role(name) == "STRIKE" then
        book.strikes   = book.strikes + 1
        book.strike_hp = book.strike_hp + seen.hp * 100 / math.max(seen.max_hp or 1, 1)
    end
    if event.type == "KILLED" then
        book.kills = book.kills + 1
    end
    if struck ~= nil and maneuver.kind ~= MANEUVER.USE then
        local left  = (event.type == "KILLED" or target == nil) and 0 or (target.ratio or 1)
        book.damage = book.damage + math.max(0, (struck.ratio or 1) - left) * (struck.hp or 0)
    end
    publish(brain, bot, book)
end

function M.act(brain, bot, action, done, mp)
    if done ~= true or (action.kind ~= ACTION.CAST and action.kind ~= ACTION.USE) then
        return
    end
    local book = open(brain, bot)
    if book == nil then
        return
    end
    local seen = brain:observe(bot)
    local name = action.item
    if action.kind == ACTION.CAST then
        name = action.key or action.buff or action.roll
        for _, learned in ipairs(seen.spells or {}) do
            if name == nil and learned.slot == action.slot then
                name = learned.name
            end
        end
        book.cast = book.cast + healed(name, mp, seen)
    end
    if name ~= nil then
        book.uses[name] = (book.uses[name] or 0) + 1
    end
    publish(brain, bot, book)
end

return M
