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

function M.new(grid)
    local field = { width = grid.width, height = grid.height, open = {}, wall = {}, room = {}, faces = {}, walks = {}, exits = grid.exits or {}, hunting = grid.hunting ~= false }
    for i = 1, grid.width * grid.height do
        field.open[i - 1] = grid.blocked:byte(i) == 0
        field.wall[i - 1] = grid.collisions:byte(i)
    end
    for key = 0, grid.width * grid.height - 1 do
        local count = 0
        if field.open[key] then
            local x, y = key % grid.width, key // grid.width
            for direction = 1, 4 do
                if M.walk(field, x, y, direction) ~= nil then
                    count = count + 1
                end
            end
        end
        field.room[key] = count
        local faces     = 0
        if field.open[key] then
            local x, y = key % grid.width, key // grid.width
            for direction = 1, 4 do
                local tx, ty = x + M.DX[direction], y + M.DY[direction]
                if tx >= 0 and ty >= 0 and tx < grid.width and ty < grid.height and field.open[ty * grid.width + tx] then
                    faces = faces + 1
                end
            end
        end
        field.faces[key] = faces
    end
    field.space = {}
    field.most  = 0
    for key = 0, grid.width * grid.height - 1 do
        if field.open[key] then
            local seen, queue, depth = { [key] = true }, { key }, { 0 }
            local head               = 1
            while head <= #queue do
                local at, level = queue[head], depth[head]
                head            = head + 1
                if level < M.RADIUS then
                    for direction = 1, 4 do
                        local _, _, to = M.walk(field, at % grid.width, at // grid.width, direction)
                        if to ~= nil and seen[to] == nil then
                            seen[to]                             = true
                            queue[#queue + 1], depth[#depth + 1] = to, level + 1
                        end
                    end
                end
            end
            field.space[key] = #queue
            if #queue > field.most then
                field.most = #queue
            end
        else
            field.space[key] = 0
        end
    end
    field.shut = {}
    local wide = grid.width + 1
    for index = 0, wide * (grid.height + 1) - 1 do
        field.shut[index] = 0
    end
    for y = 0, grid.height - 1 do
        for x = 0, grid.width - 1 do
            local key                          = y * grid.width + x
            local shut                         = (field.open[key] and field.wall[key] == 0) and 0 or 1
            field.shut[(y + 1) * wide + x + 1] = shut + field.shut[y * wide + x + 1] + field.shut[(y + 1) * wide + x] - field.shut[y * wide + x]
        end
    end
    field.sides = {}
    for key = 0, grid.width * grid.height - 1 do
        local ways = 0
        for direction = 1, 4 do
            if M.walk(field, key % grid.width, key // grid.width, direction) ~= nil then
                ways = ways | (1 << direction)
            end
        end
        field.sides[key] = ways
    end
    field.clear      = {}
    local rim, reach = {}, 0
    for key = 0, grid.width * grid.height - 1 do
        local x, y = key % grid.width, key // grid.width
        local full = (y > 0 and 2 or 0) | (x < grid.width - 1 and 4 or 0) | (y < grid.height - 1 and 8 or 0) | (x > 0 and 16 or 0)
        if field.sides[key] ~= full then
            field.clear[key] = 0
            reach            = reach + 1
            rim[reach]       = key
        end
    end
    local head = 1
    while head <= reach do
        local key   = rim[head]
        head        = head + 1
        local x, y  = key % grid.width, key // grid.width
        local level = field.clear[key] + 1
        for direction = 1, 4 do
            local tx, ty = x + DX[direction], y + DY[direction]
            local to     = ty * grid.width + tx
            if tx >= 0 and ty >= 0 and tx < grid.width and ty < grid.height and field.clear[to] == nil then
                field.clear[to] = level
                reach           = reach + 1
                rim[reach]      = to
            end
        end
    end
    field.land  = {}
    local lands = 0
    for key = 0, grid.width * grid.height - 1 do
        if field.open[key] and field.land[key] == nil then
            lands             = lands + 1
            field.land[key]   = lands
            local queue, head = { key }, 1
            while queue[head] ~= nil do
                local at = queue[head]
                head     = head + 1
                for direction = 1, 4 do
                    local _, _, to = M.walk(field, at % grid.width, at // grid.width, direction)
                    if to ~= nil and field.land[to] == nil then
                        field.land[to]    = lands
                        queue[#queue + 1] = to
                    end
                end
            end
        end
    end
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
    local x0, x1, y0, y1 = M.screen(field, fx, fy)
    return tx >= x0 and tx <= x1 and ty >= y0 and ty <= y1
end

function M.posts(field)
    if field.posts == nil then
        local posts = {}
        for top = 0, field.height - 1, M.SCREEN.height do
            for left = 0, field.width - 1, M.SCREEN.width do
                local best, space = nil, 0
                for y = top, math.min(top + M.SCREEN.height, field.height) - 1 do
                    for x = left, math.min(left + M.SCREEN.width, field.width) - 1 do
                        local key = y * field.width + x
                        if (field.space[key] or 0) > space then
                            best, space = key, field.space[key]
                        end
                    end
                end
                if best ~= nil then
                    posts[#posts + 1] = { index = #posts + 1, x = best % field.width, y = best // field.width }
                end
            end
        end
        field.posts = posts
    end
    return field.posts
end

function M.flow(field, x, y, reach, till, shut)
    local goal        = y * field.width + x
    local steps       = { [goal] = 0 }
    local queue, head = { goal }, 1
    local tail        = 1
    local ways        = field.sides
    local width       = field.width
    local limit       = reach or math.huge
    while head <= tail do
        local at    = queue[head]
        head        = head + 1
        local level = steps[at]
        if till ~= nil and steps[till] ~= nil and level > steps[till] then
            break
        end
        if level < limit then
            local open = ways[at]
            if open & 2 ~= 0 and steps[at - width] == nil and (shut == nil or shut[at - width] == nil) then
                steps[at - width] = level + 1
                tail              = tail + 1
                queue[tail]       = at - width
            end
            if open & 4 ~= 0 and steps[at + 1] == nil and (shut == nil or shut[at + 1] == nil) then
                steps[at + 1] = level + 1
                tail          = tail + 1
                queue[tail]   = at + 1
            end
            if open & 8 ~= 0 and steps[at + width] == nil and (shut == nil or shut[at + width] == nil) then
                steps[at + width] = level + 1
                tail              = tail + 1
                queue[tail]       = at + width
            end
            if open & 16 ~= 0 and steps[at - 1] == nil and (shut == nil or shut[at - 1] == nil) then
                steps[at - 1] = level + 1
                tail          = tail + 1
                queue[tail]   = at - 1
            end
        end
    end
    return steps
end

local function paths(field, wanted)
    local steps, doors, hops, near = {}, {}, {}, {}
    local queue, head              = {}, 1
    local landings                 = {}
    local function enter(exit, cost, hop)
        for direction = 1, 4 do
            local x, y = exit.x - DX[direction], exit.y - DY[direction]
            local key  = y * field.width + x
            if x >= 0 and y >= 0 and x < field.width and y < field.height and field.open[key] == true and
                (field.wall[key] & LEAVE[direction]) == 0 and steps[key] == nil then
                doors[key], steps[key], hops[key], near[key] = direction, cost, hop, 0
                queue[#queue + 1]                            = key
            end
        end
    end
    for _, exit in ipairs(field.exits) do
        local land = exit.land
        if land ~= nil then
            local key     = land.y * field.width + land.x
            landings[key] = landings[key] or {}
            table.insert(landings[key], exit)
        elseif wanted(exit) then
            enter(exit, 0, nil)
        end
    end
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        for _, exit in ipairs(landings[at] or {}) do
            enter(exit, steps[at] + 1, true)
        end
        for direction = 1, 4 do
            local _, _, to = M.walk(field, at % field.width, at // field.width, direction)
            if to ~= nil and steps[to] == nil then
                steps[to], near[to] = steps[at] + 1, near[at] + 1
                queue[#queue + 1]   = to
            end
        end
    end
    return { steps = steps, doors = doors, hops = hops, near = near, any = #queue > 0 }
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
        local way = { steps = {}, doors = {}, hops = {}, near = {}, any = false }
        for _, far in ipairs(fars) do
            local near = paths(field, function(exit)
                return (exit.far or math.huge) == far
            end)
            for key, steps in pairs(near.steps) do
                if way.steps[key] == nil then
                    way.steps[key], way.doors[key], way.hops[key], way.near[key] = steps, near.doors[key], near.hops[key], near.near[key]
                end
            end
            way.any = way.any or near.any
        end
        field.way = way
    end
    return field.way.any and field.way or nil
end

function M.onto(field, dest)
    field.ways = field.ways or {}
    local way  = field.ways[dest]
    if way == nil then
        way = paths(field, function(exit)
            return exit.dest == dest
        end)
        field.ways[dest] = way
    end
    return way.any and way or nil
end

function M.roomy(field, reach)
    field.rooms = field.rooms or {}
    local tag   = reach.x .. ":" .. reach.y
    local room  = field.rooms[tag]
    if room == nil then
        local width, height = field.width, field.height
        local sums          = {}
        for y = 0, height - 1 do
            local row = 0
            for x = 0, width - 1 do
                local key = y * width + x
                row       = row + (field.open[key] == true and 1 or 0)
                sums[key] = row + (y > 0 and sums[key - width] or 0)
            end
        end
        local function upto(x, y)
            return (x < 0 or y < 0) and 0 or sums[math.min(y, height - 1) * width + math.min(x, width - 1)]
        end
        room = {}
        for key, open in pairs(field.open) do
            if open == true then
                local x, y         = key % width, key // width
                local left, top    = x - reach.x - 1, y - reach.y - 1
                local right, under = x + reach.x, y + reach.y
                room[key]          = upto(right, under) - upto(left, under) - upto(right, top) + upto(left, top)
            end
        end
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
