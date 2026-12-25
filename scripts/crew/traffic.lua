local combat = require("crew.data.combat")
local field  = require("crew.field")
local legs   = require("crew.legs")
local magic  = require("crew.data.spells")
local state  = require("crew.state")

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
    return M.plan(brain, bot, map, found.names, found.movers, M.shut(brain:mobs(bot), brain:occupied(bot), found), event)
end

function M.plan(brain, bot, map, names, movers, fixed, event)
    local name  = bot:name()
    local paths = brain:untangle(bot, map, movers, fixed, M.LIMIT)
    if paths == nil then
        return false
    end
    local through = M.through(paths, movers, event)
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
        brain:direct(names[index], { id = id, map = map, steps = steps, done = 1, made = now, members = names })
        local last = steps[#steps]
        table.insert(parts, string.format("%s %.0f,%.0f>%.0f,%.0f/%d", names[index], movers[index].x, movers[index].y, last.x, last.y, #steps))
    end
    log("debug", string.format("[crew:traffic] bot=%s plans %s at map=%.0f: %s", name, id, map, table.concat(parts, "; ")))
    return true
end

local function same(step, x, y)
    return step ~= nil and step.x == x and step.y == y
end

function M.drop(brain, name, plan, why)
    log("debug", string.format("[crew:traffic] bot=%s drops %s done=%s/%d why=%s", name, tostring(plan.id), tostring(plan.done), #(plan.steps or {}), why))
    for _, member in ipairs(plan.members or {}) do
        local other = brain:directed(member)
        if type(other) == "table" and other.id == plan.id then
            brain:direct(member, nil)
        end
    end
end

function M.follow(plan, name, x, y, query)
    local steps = plan.steps
    local done  = plan.done or 1
    local last  = #steps
    if last > 1 and query.warp(steps[last].x, steps[last].y) then
        last = last - 1
    end
    local moved = false
    while done < last and same(steps[done + 1], x, y) do
        done  = done + 1
        moved = true
    end
    if same(steps[done], x, y) == false then
        return { kind = "cancel", why = "off" }
    end
    plan.done      = done
    local finished = done >= last
    if finished == false and query.rooted then
        return { kind = "cancel", why = "rooted" }
    end
    if finished == false and query.mob(steps[done + 1].x, steps[done + 1].y) then
        return { kind = "cancel", why = "mob" }
    end
    local aside = finished and last == #steps
    for _, other in ipairs(plan.members or {}) do
        local theirs = other ~= name and query.directed(other) or nil
        if type(theirs) == "table" and theirs.id == plan.id then
            local walked = theirs.steps or {}
            local at     = theirs.done or 1
            local seen   = query.where(other)
            if at < #walked and query.fallen(other) then
                return { kind = "cancel", why = "fallen" }
            elseif seen ~= nil then
                if at < #walked and same(walked[at], seen.x, seen.y) == false and same(walked[at + 1], seen.x, seen.y) then
                    at = at + 1
                end
                if (aside or at < done) and at < #walked and same(walked[at], seen.x, seen.y) then
                    return { kind = "wait", moved = moved, why = other }
                end
            end
        end
    end
    if finished then
        return { kind = "done", moved = moved }
    end
    local target = steps[done + 1]
    for _, other in ipairs(plan.members or {}) do
        local theirs = other ~= name and query.directed(other) or nil
        local seen   = type(theirs) == "table" and theirs.id == plan.id and query.where(other) or nil
        if seen ~= nil and same(target, seen.x, seen.y) then
            return { kind = "wait", moved = moved, why = other }
        end
    end
    if query.stood(target.x, target.y) then
        return { kind = "cancel", why = "stood" }
    end
    return { kind = "step", x = target.x, y = target.y, moved = moved }
end

local function party(crew, lead, goal)
    local width  = crew.field.width
    local ours   = {}
    local listed = {}
    for name, member in pairs(crew.members) do
        if state.present(member) then
            ours[member.y * width + member.x] = true
            listed[#listed + 1]               = name
        end
    end
    table.sort(listed)
    local names, movers = { lead.name }, { { x = lead.x, y = lead.y, gx = goal.x, gy = goal.y, range = 0, priority = 3 } }
    for _, name in ipairs(listed) do
        local member = crew.members[name]
        if name ~= lead.name then
            names[#names + 1]   = name
            movers[#movers + 1] = { x = member.x, y = member.y, range = 0, priority = 0 }
        end
    end
    local fixed = {}
    for key in pairs(crew.taken) do
        if ours[key] == nil then
            fixed[#fixed + 1] = { x = key % width, y = key // width }
        end
    end
    return { names = names, movers = movers, fixed = fixed, event = goal }
end

function M.held(crew, lead)
    if next(crew.mobs) ~= nil or crew.advance ~= true or crew.settled == nil or state.present(lead) == false or lead.elsewhere ~= nil then
        return nil
    end
    local map  = crew.field
    local way  = field.onto(map, crew.bound.map)
    local here = lead.y * map.width + lead.x
    if way == nil or way.steps[here] == nil or way.doors[here] ~= nil then
        return nil
    end
    for direction = 1, #field.DX do
        local tx, _, key = field.walk(map, lead.x, lead.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (way.steps[key] or math.huge) < way.steps[here] then
            return nil
        end
    end
    if legs.around(crew, lead, way, {}) ~= nil then
        return nil
    end
    local door = legs.door(map, way, here)
    return door ~= nil and party(crew, lead, door) or nil
end

function M.jam(crew)
    local lead = crew.lead ~= nil and crew.members[crew.lead] or nil
    if lead == nil then
        return nil
    end
    if crew.pocket == nil then
        return M.held(crew, lead)
    end
    local map   = crew.field
    local width = map.width
    local mobs  = {}
    local near  = {}
    for _, mob in pairs(crew.mobs) do
        mobs[mob.y * width + mob.x] = true
        for direction = 1, #field.DX do
            local tx, _, key = field.walk(map, mob.x, mob.y, direction)
            if tx ~= nil then
                near[key] = true
            end
        end
    end
    local ours = {}
    for name, member in pairs(crew.members) do
        if state.present(member) then
            ours[member.y * width + member.x] = name
        end
    end
    local blocking = false
    for key in pairs(crew.pocket) do
        for direction = 1, #field.DX do
            local tx, _, to = field.walk(map, key % width, key // width, direction)
            if tx ~= nil and crew.pocket[to] == nil and ours[to] ~= nil then
                blocking = true
            end
        end
    end
    if blocking == false then
        return nil
    end
    local start        = lead.y * width + lead.x
    local seen         = { [start] = true }
    local queue, depth = { start }, { 0 }
    local head, goal   = 1, nil
    while head <= #queue and goal == nil do
        local key, level = queue[head], depth[head]
        head             = head + 1
        for direction = 1, #field.DX do
            local tx, ty, to = field.walk(map, key % width, key // width, direction)
            if tx ~= nil and seen[to] == nil and mobs[to] == nil and level < crew.horizon then
                seen[to] = true
                if near[to] and crew.taken[to] == nil or near[to] and ours[to] ~= nil then
                    goal = { x = tx, y = ty }
                    break
                end
                queue[#queue + 1], depth[#depth + 1] = to, level + 1
            end
        end
    end
    if goal == nil then
        return nil
    end
    return party(crew, lead, goal)
end

function M.loosen(brain, bot, map, crew, failed)
    local jam = M.jam(crew)
    if jam == nil then
        return failed
    end
    local width = crew.field.width
    local ours  = {}
    for _, mover in ipairs(jam.movers) do
        ours[mover.y * width + mover.x] = true
    end
    for _, tile in ipairs(brain:occupied(bot) or {}) do
        if tile.x ~= nil and ours[tile.y * width + tile.x] == nil then
            jam.fixed[#jam.fixed + 1] = { x = tile.x, y = tile.y }
        end
    end
    local spots = {}
    for _, tile in ipairs(jam.movers) do
        spots[#spots + 1] = string.format("%d,%d", tile.x, tile.y)
    end
    for _, tile in ipairs(jam.fixed) do
        spots[#spots + 1] = string.format("%d,%d", tile.x, tile.y)
    end
    local key = table.concat(spots, " ")
    if failed == key then
        return failed
    end
    local made = M.plan(brain, bot, map, jam.names, jam.movers, jam.fixed, jam.event)
    if made and next(crew.mobs) == nil then
        return nil
    end
    return key
end

return M
