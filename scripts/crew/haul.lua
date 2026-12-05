local M = {}

M.takes  = {}
M.wares  = {}
M.hauled = {}
M.barred = {}

function M.decider(names)
    local first = nil
    for _, name in ipairs(names) do
        if first == nil or name < first then
            first = name
        end
    end
    return first
end

function M.segment(start, path, floors)
    local maps = { start }
    for _, hop in ipairs(path) do
        maps[#maps + 1] = hop.dest
    end
    local at = nil
    for index, map in ipairs(maps) do
        if floors[map] == true then
            at = index
            break
        end
    end
    if at == nil or at == 1 then
        return nil, {}
    end
    local run, doors = {}, path[at - 1].world ~= true
    while floors[maps[at]] == true do
        run[#run + 1] = maps[at]
        doors         = doors and path[at] ~= nil and path[at].world ~= true
        at            = at + 1
    end
    if maps[at] == nil or doors == false then
        return nil, run
    end
    return { gate = maps[at - #run - 1], floors = run, stop = maps[at] }, run
end

function M.stops(wares, here)
    local found, seen = {}, {}
    for _, ware in ipairs(wares) do
        for _, map in ipairs(ware.maps or {}) do
            if map ~= here and seen[map] == nil then
                seen[map]         = true
                found[#found + 1] = map
            end
        end
    end
    table.sort(found)
    return found
end

function M.wanted(wares)
    for _, ware in ipairs(wares) do
        if ware.cramped == true and #(ware.maps or {}) > 0 then
            return true
        end
    end
    return false
end

function M.stocked(wares)
    for _, ware in ipairs(wares) do
        if ware.stocked ~= true then
            return false
        end
    end
    return true
end

function M.safe(floors, rank, limit)
    for _, map in ipairs(floors) do
        local level = rank(map)
        if level == nil or level > limit then
            return false
        end
    end
    return true
end

function M.place(haul, map)
    if map == haul.stop then
        return "stop"
    elseif map == haul.gate then
        return "gate"
    end
    for _, floor in ipairs(haul.floors) do
        if floor == map then
            return "floor"
        end
    end
    return "off"
end

function M.behind(haul, maps)
    for _, map in ipairs(maps) do
        local place = M.place(haul, map)
        if place == "gate" or place == "floor" then
            return true
        end
    end
    return false
end

function M.took(take, at, looted)
    if take == nil then
        return { at = at, looted = looted, count = looted }
    end
    if take.at ~= at and looted > take.looted then
        return { at = at, looted = looted, count = looted - take.looted }
    end
    return { at = at, looted = take.looted, count = take.count }
end

M.share = require("crew.post").share

local function crew(brain, bot)
    local online = require("crew.online")
    local name   = bot:name()
    local listed = online.names(brain:observe(bot).group)
    local found  = false
    for _, other in ipairs(listed) do
        found = found or other == name
    end
    if found == false then
        listed[#listed + 1] = name
    end
    return listed
end

function M.note(brain, bot, seen, beyond, stocked)
    local name      = bot:name()
    local servicing = brain:recall(bot, "servicing")
    if servicing == nil then
        return
    end
    local taken     = brain:recall(bot, "looted")
    local take      = M.took(M.takes[name], servicing.at, type(taken) == "number" and taken or 0)
    M.takes[name]   = take
    local maps, had = {}, {}
    for _, good in ipairs(beyond) do
        local spot = brain:npcs(bot, good.npcs)[1]
        if spot ~= nil and had[spot.map] == nil then
            had[spot.map]   = true
            maps[#maps + 1] = spot.map
        end
    end
    table.sort(maps)
    local cramped = brain:recall(bot, "hauling") == "always" or (seen.capacity or 0) - (seen.bag or 0) < take.count
    local key     = string.format("%s:%s:%s", tostring(cramped), tostring(stocked), table.concat(maps, ","))
    local known   = M.wares[name]
    if known == nil or known.key ~= key then
        M.wares[name] = { key = key, maps = maps, cramped = cramped, stocked = stocked }
        M.share(brain, bot, "wares", { maps = maps, cramped = cramped, stocked = stocked })
        log("debug", string.format("[crew:haul] bot=%s wares=%s cramped=%s stocked=%s free=%.0f took=%.0f", name, table.concat(maps, ","),
            tostring(cramped), tostring(stocked), (seen.capacity or 0) - (seen.bag or 0), take.count))
    end
end

local function set(haul)
    haul.set = {}
    for _, floor in ipairs(haul.floors) do
        haul.set[floor] = true
    end
    return haul
end

function M.read(brain, bot)
    local online = require("crew.online")
    local name   = bot:name()
    local found  = nil
    if brain:recall(bot, "servicing") ~= nil or online.hauls[name] ~= nil or require("crew.trip").floors[bot:map()] ~= true then
        local listed = crew(brain, bot)
        local lead   = M.decider(listed)
        if lead == name then
            found = brain:recall(bot, "haul")
        else
            for _, entry in ipairs(brain:roster(bot, listed)) do
                if entry.name == lead and type(entry.profile) == "table" then
                    found = entry.profile.haul
                end
            end
        end
        if type(found) ~= "table" or found.gate == nil or brain:recall(bot, "balk") == found.at then
            found = nil
        end
        if found ~= nil and lead == name and found.begun ~= true and M.place(found, bot:map()) == "floor" then
            found.begun = true
            M.share(brain, bot, "haul", found)
        end
    end
    online.hauls[name] = found ~= nil and set(found) or nil
    return online.hauls[name], found ~= nil and M.decider(crew(brain, bot)) == name
end

local function hold(brain, bot)
    local last = require("crew.post").posted[bot:name()]
    if last ~= nil then
        local here = bot:position()
        last.world = { map = bot:map(), x = here[1], y = here[2] }
        last.now   = brain:observe(bot).now
        brain:post(bot, last)
    end
    return { state = "PREPARE", reason = "haul", kind = ACTION.HOLD, revisit = require("crew.online").wait * 4 }
end

local function gather(brain, bot)
    local name   = bot:name()
    local wares  = { M.wares[name] or {} }
    local maps   = {}
    local balked = nil
    for _, entry in ipairs(brain:roster(bot, crew(brain, bot))) do
        if entry.name ~= name and type(entry.profile) == "table" then
            wares[#wares + 1] = type(entry.profile.wares) == "table" and entry.profile.wares or {}
            maps[#maps + 1]   = entry.map
            balked            = balked or entry.profile.balk
        end
    end
    return wares, maps, balked
end

local function route(brain, bot, wares, at)
    local online = require("crew.online")
    local trip   = require("crew.trip")
    local name   = bot:name()
    local plan   = online.plans[name]
    local stops  = M.stops(wares, bot:map())
    if plan == nil or #stops == 0 then
        return nil
    end
    local limit = 0
    for _, floor in ipairs(plan.floors) do
        limit = math.max(limit, online.rank(floor) or 0)
    end
    local reach = online.reach(brain)
    for _, stop in ipairs(stops) do
        local beside, shunned = {}, {}
        for _, dest in ipairs(reach(stop)) do
            beside[dest] = trip.floors[dest]
        end
        for _, floor in ipairs(trip.fields) do
            if beside[floor] == nil then
                shunned[#shunned + 1] = floor
            end
        end
        local found = next(beside) ~= nil and brain:route(bot, { maps = { stop } }, trip.detour({ shunned = shunned })) or nil
        shunned     = found ~= nil and shunned or {}
        found       = found or brain:route(bot, { maps = { stop } }, trip.detour())
        while found ~= nil do
            local part, run = M.segment(bot:map(), found.path or {}, trip.floors)
            if part ~= nil and M.safe(part.floors, online.rank, limit) then
                part.at = at
                return part
            end
            if #run == 0 then
                break
            end
            for _, floor in ipairs(run) do
                shunned[#shunned + 1] = floor
            end
            found = brain:route(bot, { maps = { stop } }, trip.detour({ shunned = shunned }))
        end
    end
    return nil
end

local function close(brain, bot, haul, why)
    local name     = bot:name()
    M.hauled[name] = haul.at
    M.share(brain, bot, "haul", nil)
    require("crew.online").hauls[name] = nil
    log("debug", string.format("[crew:haul] bot=%s closed=%s map=%.0f", name, why, bot:map()))
end

function M.step(brain, bot)
    local trip      = require("crew.trip")
    local name      = bot:name()
    local map       = bot:map()
    local servicing = brain:recall(bot, "servicing")
    local seen      = brain:observe(bot)
    if seen.dialog == true or trip.floors[map] == true then
        return nil
    end
    local haul, leads = M.read(brain, bot)
    if haul == nil then
        local barred = M.barred[name]
        if servicing == nil or seen.ghost == true or M.decider(crew(brain, bot)) ~= name or M.hauled[name] == servicing.at or
            (barred ~= nil and barred.at == servicing.at and barred.map == map) then
            return nil
        end
        local wares = gather(brain, bot)
        if M.wanted(wares) == false or M.stocked(wares) == false or require("crew.online").plans[name] == nil then
            return nil
        end
        haul = route(brain, bot, wares, servicing.at)
        if haul == nil then
            M.barred[name] = { at = servicing.at, map = map }
            log("debug", string.format("[crew:haul] bot=%s no way map=%.0f", name, map))
            return nil
        end
        M.share(brain, bot, "haul", haul)
        require("crew.online").hauls[name] = set(haul)
        leads                              = true
        log("debug", string.format("[crew:haul] bot=%s gate=%.0f floors=%s stop=%.0f", name, haul.gate, table.concat(haul.floors, ","), haul.stop))
    end
    local place = M.place(haul, map)
    if leads then
        local wares, maps, balked = gather(brain, bot)
        if balked == haul.at or seen.ghost == true or (place == "off" and haul.begun == true) then
            close(brain, bot, haul, balked == haul.at and "balked" or "apart")
            return nil
        end
        if place == "stop" then
            if M.behind(haul, maps) then
                return hold(brain, bot)
            end
            local onward = route(brain, bot, wares, haul.at)
            if onward == nil then
                close(brain, bot, haul, "done")
                return nil
            end
            M.share(brain, bot, "haul", onward)
            require("crew.online").hauls[name] = set(onward)
            log("debug", string.format("[crew:haul] bot=%s gate=%.0f floors=%s stop=%.0f", name, onward.gate, table.concat(onward.floors, ","), onward.stop))
            return hold(brain, bot)
        end
    elseif seen.ghost == true or (place == "off" and haul.begun == true) then
        return nil
    end
    if place == "stop" or place == "gate" then
        return hold(brain, bot)
    end
    if trip.failed(name, "haul") then
        M.share(brain, bot, "balk", haul.at)
        if leads then
            close(brain, bot, haul, "balked")
        end
        log("debug", string.format("[crew:haul] bot=%s balk map=%.0f", name, map))
        return nil
    end
    trip.issue(brain, bot, { issue = "haul", gate = haul.gate })
    return { state = "PREPARE", task = "TRIP", step = 1, reason = "haul", kind = ACTION.TASK, revisit = 0 }
end

return M
