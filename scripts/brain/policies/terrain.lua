local memo = require("brain.policies.memo")

local M = {}

local grids   = {}
local detours = {}
local jams    = setmetatable({}, { __mode = "k" })

local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

function M.floor(source, map, x, y)
    local grid = grids[map]
    if grid == nil then
        grid       = source:grid(map) or false
        grids[map] = grid
    end
    if grid == false or x < 0 or y < 0 or x >= grid.width or y >= grid.height then
        return false
    end
    return string.byte(grid.blocked, y * grid.width + x + 1) == 0
end

-- Whether a step from a tile to the one beside it is one the server lets me take: both are floor and no object
-- between them bars the side I leave by or the one I come in by (server map::movable, the static objects' sides).
local SOUTH, NORTH, WEST, EAST = 0x01, 0x02, 0x04, 0x08

function M.crosses(source, map, x, y, dx, dy)
    if M.floor(source, map, x, y) == false or M.floor(source, map, x + dx, y + dy) == false then
        return false
    end
    local grid = grids[map]
    if grid.collisions == nil then
        return true
    end
    local leave, enter = EAST, WEST
    if dy > 0 then
        leave, enter = SOUTH, NORTH
    elseif dy < 0 then
        leave, enter = NORTH, SOUTH
    elseif dx < 0 then
        leave, enter = WEST, EAST
    end
    return (string.byte(grid.collisions, y * grid.width + x + 1) & leave) == 0 and (string.byte(grid.collisions, (y + dy) * grid.width + x + dx + 1) & enter) == 0
end

-- What I see standing about counts for a walk I start from where I stand, not for a crewmate's walk or the gap
-- between us: those bodies move, and a wall stays. Counted for the gap, a poet whose warrior mobs had closed round
-- followed the walk round the floor away from it, one step a cast, and the trio stood apart for 296s (offline
-- profile trio seed 0, 602-900s, run 14:12).
function M.blocking(snap, map, x, y)
    local world = snap ~= nil and snap.world or nil
    if world == nil or world.map ~= map or world.x ~= x or world.y ~= y then
        return nil
    end
    return world.occupied
end

-- The walker steps round every mob and character it sees and only walks into one when no way round is left, so
-- a walk weighed on bare ground is not the walk taken: 4 steps to the mob on the poet became 35 tiles and 13s
-- away once the tiles round the mob filled (WA63+PO65 seed 2, 824-838s, run 23:41). A goal tile someone stands
-- on still counts as reached, as the walker never avoids its target; when no way round is left the walker
-- walks the bare path up to whoever stands in it, so that count stands. Crewmates are not in the way: they make
-- way (together.make_way). Counted as walls, a poet in the one-tile way to the stairs of 흉가 91 turned its
-- rogue's 5 steps into the walk round the floor and back with every step either took, and the trio never left
-- (unit: trio moves to the next floor without bouncing).
-- A strike walk is the hunter's: it walks round whoever stands in the way within the steps it was weighed with and
-- ends UNREACHABLE when no way round is left, so a strike is weighed strict, with no bare walk to fall back on.
-- Weighed by the bare walk, a poet freeing its rogue from the mobs round it struck 673 times at mobs it could not
-- reach and 389 of them ended UNREACHABLE at once (offline RO+PO 세작, run 09:06).
function M.steps(source, map, x, y, goals, occupied, traced, strict)
    if occupied == nil or #occupied == 0 then
        return source:steps(map, x, y, goals, nil, traced)
    end
    local ends = {}
    for _, goal in ipairs(goals) do
        if (goal.range or 0) == 0 then
            ends[goal.x .. "," .. goal.y] = true
        end
    end
    local avoided = {}
    for _, tile in ipairs(occupied) do
        if ends[tile.x .. "," .. tile.y] == nil then
            table.insert(avoided, tile)
        end
    end
    local found, routes = source:steps(map, x, y, goals, avoided, traced)
    local bare, ways    = nil, nil
    for index = 1, #goals do
        if found[index] == false and strict ~= true then
            if bare == nil then
                bare, ways = source:steps(map, x, y, goals, nil, traced)
            end
            found[index] = bare[index]
            if routes ~= nil then
                routes[index] = ways[index]
            end
        end
    end
    return found, routes
end

-- A crewmate makes way only onto a free tile, so the crewmates beside me are jammed with me while no tile is free
-- beside me nor beside any of them I reach through them: no walk of mine on this floor passes them and no plan moves
-- us until a mob beside us falls. A wall, a mob, a stranger and a warp are no such tile; the warp is still my way off
-- the floor. Counted as making way all the same, a 진선 on 1,16 of 부여비밀세작의집2 and its 검황 on 1,17 stood between
-- the warps and four 일본밀정 with no tile free: the 검황 walked 21 times at the one beside the 진선, and the 진선 walked
-- 24 times to make way for it onto tiles past the mobs beside it, each walk a swing at that mob (online
-- 20261124-143159, 14:35:44-14:36:33). With no crewmate beside me the mobs and walls round me are my walk's own count
-- (steps).
function M.jammed(snap, facts)
    local world = snap.world
    if jams[snap] ~= nil or world.x == nil then
        return jams[snap] == true
    end
    local taken = {}
    for _, tile in ipairs(world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, mob in ipairs(world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
        end
    end
    local crew = {}
    for _, member in ipairs(snap.party or {}) do
        local body = type(member.self) == "table" and member.self or {}
        local seen = facts.ally ~= nil and body.name ~= nil and facts.ally(body.name) or nil
        local at   = seen ~= nil and seen.x ~= nil and seen or (type(member.world) == "table" and member.world.map == world.map and member.world or nil)
        if at ~= nil and at.x ~= nil and body.ghost ~= true then
            crew[at.x .. "," .. at.y] = true
        end
    end
    local passed = { [world.x .. "," .. world.y] = true }
    local queue  = { { x = world.x, y = world.y } }
    local index  = 1
    local held   = true
    while held and queue[index] ~= nil do
        local at = queue[index]
        index    = index + 1
        for _, side in ipairs(SIDES) do
            local x, y = at.x + side[1], at.y + side[2]
            local key  = x .. "," .. y
            if passed[key] == nil and crew[key] == true then
                table.insert(queue, { x = x, y = y })
            elseif passed[key] == nil and taken[key] == nil and (facts.floor == nil or facts.floor(world.map, x, y)) and (facts.warp == nil or facts.warp(world.map, x, y) ~= true) then
                held = false
            end
            passed[key] = true
        end
    end
    jams[snap] = held and #queue > 1
    return jams[snap]
end

function M.detour(source, map, from, to, avoided)
    local spots = string.format("%d,%d|%d,%d", from.x, from.y, avoided.x, avoided.y)
    return memo.get(detours, tostring(map), to.x .. "," .. to.y, spots, function()
        local goal   = { { x = to.x, y = to.y, range = 0 } }
        local free   = source:steps(map, from.x, from.y, goal)[1]
        local around = source:steps(map, from.x, from.y, goal, { { x = avoided.x, y = avoided.y } })[1]
        if type(free) ~= "number" then
            return 0
        end
        return type(around) == "number" and around - free or math.huge
    end)
end

return M
