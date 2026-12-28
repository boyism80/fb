local engine = require("crew.engine")

local M = {}

M.DX    = { 0, 1, 0, -1 }
M.DY    = { -1, 0, 1, 0 }
M.BACK  = { 3, 4, 1, 2 }
M.NAMES = { "TOP", "RIGHT", "BOTTOM", "LEFT" }

M.SCREEN = { width = 17, height = 15 }
M.RADIUS = 9

local LEAVE = { 0x02, 0x08, 0x01, 0x04 }
local ENTER = { 0x01, 0x04, 0x02, 0x08 }

local DX, DY = M.DX, M.DY

function M.joins(field, x, y, direction)
    local tx, ty = x + DX[direction], y + DY[direction]
    if tx < 0 or ty < 0 or tx >= field.width or ty >= field.height then
        return nil
    end
    local from, to = y * field.width + x, ty * field.width + tx
    if (field.wall[from] & LEAVE[direction]) ~= 0 or (field.wall[to] & ENTER[direction]) ~= 0 then
        return nil
    end
    return tx, ty, to
end

function M.walk(field, x, y, direction)
    if x < 0 or y < 0 or x >= field.width or y >= field.height then
        return nil
    end
    local slot = (y * field.width + x) * 4 + direction
    local to   = field.walks[slot]
    if to == nil then
        local tx, _, key  = M.joins(field, x, y, direction)
        to                = tx ~= nil and field.open[key] == true and key or false
        field.walks[slot] = to
    end
    if to == false then
        return nil
    end
    return to % field.width, to // field.width, to
end

function M.around(field, x, y)
    local key   = y * field.width + x
    local found = field.rounds[key]
    if found == nil then
        found = {}
        for direction = 1, 4 do
            local tx, _, to = M.walk(field, x, y, direction)
            if tx ~= nil then
                found[#found + 1] = to
            end
        end
        field.rounds[key] = found
    end
    return found
end

function M.new(grid)
    local terrain, open, wall, room, faces, sides, clear, land = engine.terrain(grid.width, grid.height, grid.blocked, grid.collisions, M.RADIUS, grid.warped)
    local field = {
        width   = grid.width,
        height  = grid.height,
        open    = open,
        wall    = wall,
        room    = room,
        faces   = faces,
        sides   = sides,
        clear   = clear,
        land    = land,
        walks   = {},
        rounds  = {},
        exits   = grid.exits or {},
        warped  = grid.warped,
        hunting = grid.hunting ~= false,
        terrain = terrain,
        most    = 2 * M.RADIUS * (M.RADIUS + 1) + 1
    }
    field.space = setmetatable({}, {
        __index = function(space, key)
            local found = engine.space(terrain, key)
            if found ~= nil then
                rawset(space, key, found)
            end
            return found
        end
    })
    return field
end

local function axis(position, size, screen)
    local half = screen // 2
    if position <= half then
        return 0, screen
    elseif position >= size - half then
        local low = size - screen - 1
        return low < 0 and 0 or low, size - 1
    end
    return position - half - 1, position + half + 1
end

function M.screen(field, x, y)
    local x0, x1 = axis(x, field.width, M.SCREEN.width)
    local y0, y1 = axis(y, field.height, M.SCREEN.height)
    return x0, x1, y0, y1
end

function M.sees(field, fx, fy, tx, ty)
    if math.abs(tx - fx) > M.SCREEN.width or math.abs(ty - fy) > M.SCREEN.height then
        return false
    end
    local x0, x1, y0, y1 = M.screen(field, fx, fy)
    return tx >= x0 and tx <= x1 and ty >= y0 and ty <= y1
end

local function counter(field)
    if field.count == nil then
        local width, height = field.width, field.height
        local sums          = {}
        local function sum(x, y)
            return (x < 0 or y < 0) and 0 or sums[y * width + x]
        end
        for y = 0, height - 1 do
            for x = 0, width - 1 do
                sums[y * width + x] = (field.open[y * width + x] and 1 or 0) + sum(x - 1, y) + sum(x, y - 1) - sum(x - 1, y - 1)
            end
        end
        field.count = function(x0, y0, x1, y1)
            x0, y0, x1, y1 = math.max(x0, 0), math.max(y0, 0), math.min(x1, width - 1), math.min(y1, height - 1)
            if x1 < x0 or y1 < y0 then
                return 0
            end
            return sum(x1, y1) - sum(x0 - 1, y1) - sum(x1, y0 - 1) + sum(x0 - 1, y0 - 1)
        end
    end
    return field.count
end

function M.standable(field, x, y, reach, sight)
    local x0, x1, y0, y1 = x - reach.x, x + reach.x, y - reach.y, y + reach.y
    if sight then
        x0, x1, y0, y1 = M.screen(field, x, y)
    end
    return counter(field)(x0, y0, x1, y1) / ((x1 - x0 + 1) * (y1 - y0 + 1))
end

function M.blind(field, x, y)
    field.blinds = field.blinds or {}
    local key    = y * field.width + x
    local found  = field.blinds[key]
    if found == nil then
        local x0, x1, y0, y1 = M.screen(field, x, y)
        local hidden, count  = 0, counter(field)
        for ty = math.max(0, y - M.SCREEN.height), math.min(field.height - 1, y + M.SCREEN.height) do
            for tx = math.max(0, x - M.SCREEN.width), math.min(field.width - 1, x + M.SCREEN.width) do
                if (tx < x0 or tx > x1 or ty < y0 or ty > y1) and field.open[ty * field.width + tx] and M.sees(field, tx, ty, x, y) then
                    hidden = hidden + 1
                end
            end
        end
        local beyond      = count(0, 0, field.width - 1, field.height - 1) - count(x0, y0, x1, y1)
        found             = beyond > 0 and hidden / beyond or 0
        field.blinds[key] = found
    end
    return found
end

function M.sealing(field, goals, mobs, now, pace, limit)
    local fronts = {}
    for _, mob in ipairs(mobs) do
        fronts[#fronts + 1] = { key = mob.y * field.width + mob.x, due = math.max(0, math.max(mob.acted, mob.still or 0) + mob.period - now), period = mob.period }
    end
    return engine.sealing(field.terrain, goals, fronts, pace, limit)
end

function M.posts(field)
    if field.posts == nil then
        local width, height = field.width, field.height
        local count         = counter(field)
        local posts         = {}
        for top = 0, height - 1, M.SCREEN.height do
            for left = 0, width - 1, M.SCREEN.width do
                local right, bottom     = math.min(left + M.SCREEN.width, width) - 1, math.min(top + M.SCREEN.height, height) - 1
                local best, seen, clear = nil, nil, nil
                for y = top, bottom do
                    for x = left, right do
                        local key = y * width + x
                        if field.open[key] then
                            local x0, x1, y0, y1 = M.screen(field, x, y)
                            local covered        = count(math.max(x0, left), math.max(y0, top), math.min(x1, right), math.min(y1, bottom))
                            if best == nil or covered > seen or (covered == seen and field.clear[key] > clear) then
                                best, seen, clear = key, covered, field.clear[key]
                            end
                        end
                    end
                end
                if best ~= nil then
                    posts[#posts + 1] = { index = #posts + 1, x = best % width, y = best // width }
                end
            end
        end
        field.posts = posts
    end
    return field.posts
end

function M.flow(field, x, y, reach, till, shut)
    return engine.flow(field.terrain, x, y, reach, till, shut)
end

function M.airy(field, goals, shut)
    return engine.airy(field.terrain, goals, shut)
end

local function paths(field, groups)
    local landings = {}
    for _, exit in ipairs(field.exits) do
        if exit.land ~= nil then
            landings[#landings + 1] = { x = exit.x, y = exit.y, lx = exit.land.x, ly = exit.land.y }
        end
    end
    local steps, doors, hops, near, any = engine.paths(field.terrain, groups, landings)
    return { steps = steps, doors = doors, hops = hops, near = near, any = any }
end

local function seeds(field, wanted)
    local found = {}
    for _, exit in ipairs(field.exits) do
        if exit.land == nil and wanted(exit) then
            found[#found + 1] = { x = exit.x, y = exit.y }
        end
    end
    return found
end

function M.leave(field)
    if field.way == nil then
        local fars, seen = {}, {}
        for _, exit in ipairs(field.exits) do
            local far = exit.far or math.huge
            if exit.land == nil and seen[far] == nil then
                seen[far]       = true
                fars[#fars + 1] = far
            end
        end
        table.sort(fars)
        local groups = {}
        for index, far in ipairs(fars) do
            groups[index] = seeds(field, function(exit)
                return (exit.far or math.huge) == far
            end)
        end
        field.way = paths(field, groups)
    end
    return field.way.any and field.way or nil
end

function M.onto(field, dest)
    field.ways = field.ways or {}
    local way  = field.ways[dest]
    if way == nil then
        way = paths(field, { seeds(field, function(exit)
            return exit.dest == dest
        end) })
        field.ways[dest] = way
    end
    return way.any and way or nil
end

function M.roomy(field, reach)
    field.rooms = field.rooms or {}
    local tag   = reach.x .. ":" .. reach.y
    local room  = field.rooms[tag]
    if room == nil then
        room             = engine.roomy(field.terrain, reach.x, reach.y)
        field.rooms[tag] = room
    end
    return room
end

function M.toward(fx, fy, tx, ty)
    if tx > fx then
        return 2
    elseif tx < fx then
        return 4
    elseif ty > fy then
        return 3
    end
    return 1
end

function M.beside(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return (dx < 0 and -dx or dx) + (dy < 0 and -dy or dy) == 1
end

return M
