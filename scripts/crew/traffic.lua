local combat = require("crew.data.combat")
local magic  = require("crew.data.spells")

local M = {}

M.LIMIT = 64

function M.aids(profile, going)
    if type(going) == "table" and going.x ~= nil then
        return false
    end
    for _, learned in ipairs(type(profile) == "table" and profile.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "HEAL" and spell.self ~= true then
            return true
        end
    end
    return false
end

function M.rooted(profile)
    for _, name in ipairs(type(profile) == "table" and profile.buffs or {}) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.trigger == "COVER" then
            return true
        end
    end
    return false
end

function M.gather(me, event, range, lead, radius, bots)
    local found = {
        movers = { { x = me.x, y = me.y, gx = event.gx, gy = event.gy, range = range, priority = me.name == lead and 3 or 2 } },
        names  = { me.name },
        stood  = {},
        bound  = {},
        taken  = { [me.x .. "," .. me.y] = true },
        held   = false,
    }
    local listed = { [me.name] = true }
    for _, other in ipairs(bots) do
        local at = other.at
        if listed[other.name] == nil and at ~= nil and at.x ~= nil and math.abs(at.x - event.x) + math.abs(at.y - event.y) <= radius then
            listed[other.name] = true
            local stopper      = at.x == event.x and at.y == event.y
            local walking      = type(other.going) == "table" and other.going.x ~= nil
            if M.rooted(other.profile) then
                table.insert(found.bound, { x = at.x, y = at.y })
            elseif stopper == false and M.aids(other.profile, other.going) then
                table.insert(found.stood, { name = other.name, x = at.x, y = at.y })
            else
                table.insert(found.movers, {
                    x = at.x,
                    y = at.y,
                    gx = walking and other.going.x or nil,
                    gy = walking and other.going.y or nil,
                    range = 0,
                    priority = other.name == lead and 3 or (walking and 1 or 0),
                })
                table.insert(found.names, other.name)
                found.taken[at.x .. "," .. at.y] = true
                found.held                       = found.held or stopper
            end
        end
    end
    return found
end

function M.shut(mobs, occupied, found)
    local blocked, shut = {}, {}
    local function close(tile, free)
        local key = tile.x .. "," .. tile.y
        if tile.x ~= nil and shut[key] == nil and (free == nil or free[key] == nil) then
            shut[key] = true
            table.insert(blocked, { x = tile.x, y = tile.y })
        end
    end
    for _, mob in ipairs(mobs) do
        close(mob)
    end
    for _, tile in ipairs(occupied) do
        close(tile, found.taken)
    end
    for _, tile in ipairs(found.bound) do
        close(tile)
    end
    local fixed = { table.unpack(blocked) }
    for _, bot in ipairs(found.stood) do
        table.insert(fixed, { x = bot.x, y = bot.y })
    end
    return fixed
end

function M.through(paths, movers, event)
    local through = 1
    for step, at in ipairs(paths[1]) do
        if at.x == event.x and at.y == event.y then
            through = step
            break
        end
    end
    for index, path in ipairs(paths) do
        local moved = 1
        for step = 2, #path do
            if path[step].x ~= path[step - 1].x or path[step].y ~= path[step - 1].y then
                moved = step
            end
        end
        through = movers[index].gx == nil and math.max(through, moved) or through
    end
    return through
end

function M.walkable(warp, paths)
    local at, length = {}, 0
    for index, path in ipairs(paths) do
        at[index] = path[1]
        length    = math.max(length, #path)
    end
    local function taken(index, tile)
        for other, stood in ipairs(at) do
            if other ~= index and stood.x == tile.x and stood.y == tile.y and warp(stood.x, stood.y) ~= true then
                return true
            end
        end
        return false
    end
    for step = 2, length do
        local left = {}
        for index, path in ipairs(paths) do
            local target = path[step]
            if target ~= nil and (target.x ~= at[index].x or target.y ~= at[index].y) then
                left[index] = target
            end
        end
        local moved = true
        while moved and next(left) ~= nil do
            moved = false
            for index, target in pairs(left) do
                if taken(index, target) == false then
                    at[index], left[index], moved = target, nil, true
                end
            end
        end
        if next(left) ~= nil then
            return false
        end
    end
    return true
end

function M.underway(brain, bot)
    local plan = brain:directed(bot:name())
    return type(plan) == "table" and plan.map == bot:map()
end

local function bots(brain, bot, map)
    local listed = {}
    for _, entry in ipairs(brain:roster(bot)) do
        local profile = entry.profile
        local ally    = brain:ally(bot, entry.name)
        local world   = type(profile) == "table" and profile.world or nil
        local going   = type(profile) == "table" and profile.going or nil
        if type(profile) == "table" and profile.self ~= nil and profile.self.ghost == false and (ally ~= nil or (world ~= nil and world.map == map)) then
            table.insert(listed, {
                name    = entry.name,
                at      = ally ~= nil and ally.x ~= nil and ally or world,
                going   = type(going) == "table" and going.map == map and going or nil,
                profile = profile,
                lead    = profile.vanguard,
            })
        end
    end
    for _, entry in ipairs(brain:presences(bot:name())) do
        local ally = brain:ally(bot, entry.name)
        if entry.map == map then
            table.insert(listed, {
                name  = entry.name,
                at    = ally ~= nil and ally.x ~= nil and ally or entry,
                going = entry.gx ~= nil and { x = entry.gx, y = entry.gy } or nil,
            })
        end
    end
    return listed
end

function M.untangle(brain, bot, destination, event, since)
    local name, map = bot:name(), bot:map()
    if event.gx == nil then
        return false
    end
    if M.underway(brain, bot) then
        return (brain:directed(name).made or 0) > since
    end
    local here   = bot:position()
    local mine   = require("crew.post").posted[name]
    local others = bots(brain, bot, map)
    local lead   = mine ~= nil and mine.vanguard or nil
    for _, other in ipairs(others) do
        lead = lead or other.lead
    end
    local found = M.gather({ name = name, x = here[1], y = here[2] }, event, destination.range or 0, lead, math.max(combat.sight.x, combat.sight.y), others)
    if found.held == false then
        return false
    end
    for _, other in ipairs(found.names) do
        local plan = brain:directed(other)
        if type(plan) == "table" and plan.map == map then
            return false
        end
    end
    local paths = brain:untangle(bot, map, found.movers, M.shut(brain:mobs(bot), brain:occupied(bot), found), M.LIMIT)
    if paths == nil then
        return false
    end
    local through = M.through(paths, found.movers, event)
    local walked  = {}
    for index, path in ipairs(paths) do
        walked[index] = { table.unpack(path, 1, through) }
    end
    local walks = through > 1 and M.walkable(function(x, y)
        return brain:warp_at(map, x, y)
    end, walked)
    if walks ~= true then
        return false
    end
    local now   = brain:observe(bot).now
    local id    = name .. "@" .. tostring(now)
    local parts = {}
    for index, steps in ipairs(walked) do
        brain:direct(found.names[index], { id = id, map = map, steps = steps, done = 1, made = now, members = found.names })
        local last = steps[#steps]
        table.insert(parts, string.format("%s %.0f,%.0f>%.0f,%.0f/%d", found.names[index], found.movers[index].x, found.movers[index].y, last.x, last.y, #steps))
    end
    log("debug", string.format("[crew:traffic] bot=%s plans %s at map=%.0f: %s", name, id, map, table.concat(parts, "; ")))
    return true
end

return M
