local M = {}

local NPC_ID = 80
local NPC_NAME = '배'
local TIMER_NAME = 'ferry_boat'
local TIMER_PATH = 'scripts/lib/ferry_boat.lua'
local INTERVAL_MS = 1000

M.SHORE = { HOME = 'home', AWAY = 'away' }

local function japan_pier(period, sail)
    return {
        period = period,
        sail = sail,
        docks = { home = { x = 66, y = 18 }, away = { x = 183, y = 18 } },
        landings = { home = { 54, 14 }, away = { 194, 14 } },
        headings = { home = DIRECTION.LEFT, away = DIRECTION.RIGHT },
    }
end

local function gogyundo_pier(period, sail)
    return {
        period = period,
        sail = sail,
        docks = { home = { x = 21, y = 38 }, away = { x = 21, y = 246 } },
        landings = { home = { 14, 26 }, away = { 14, 240 } },
        headings = { home = DIRECTION.TOP, away = DIRECTION.BOTTOM },
    }
end

local ROUTES = {
    [1744] = gogyundo_pier(120 * 60, 10 * 60),
    [1746] = gogyundo_pier(120 * 60, 10 * 60),
    [1809] = japan_pier(120 * 60, 10 * 60),
    [1822] = japan_pier(60 * 60, 5 * 60),
}

local function leg(route, time)
    local half = route.period // 2
    local elapsed = (time.hour * 3600 + time.minute * 60 + time.second) % route.period
    if elapsed < half then
        return M.SHORE.HOME, M.SHORE.AWAY, elapsed
    end
    return M.SHORE.AWAY, M.SHORE.HOME, elapsed - half
end

function M.shore(map_id, time)
    local route = ROUTES[map_id]
    local _, to, elapsed = leg(route, time or datetime())
    if elapsed < route.sail then
        return nil
    end
    return to
end

function M.nearest_shore(map_id, x, y)
    local docks = ROUTES[map_id].docks
    local function distance(dock)
        return math.abs(dock.x - x) + math.abs(dock.y - y)
    end
    return distance(docks.home) <= distance(docks.away) and M.SHORE.HOME or M.SHORE.AWAY
end

function M.place(map_id, time)
    local route = ROUTES[map_id]
    local from, to, elapsed = leg(route, time)
    local start = route.docks[from]
    local goal = route.docks[to]
    local sailed = math.min(elapsed, route.sail)
    local function between(a, b)
        local tiles = math.abs(b - a) * sailed // route.sail
        return b < a and a - tiles or a + tiles
    end
    return between(start.x, goal.x), between(start.y, goal.y), route.headings[to]
end

function M.land(me, map_id, shore)
    local pier = id2map(map_id)
    if pier ~= nil then
        me:map(pier, ROUTES[map_id].landings[shore])
    end
end

function M.disembark(me, npc, map_id, greetings)
    local function sailing()
        me:dialog(npc, text('SCRIPT_NPC_195_62AA5BBD'), { prev = false, next = false })
    end

    local shore = M.shore(map_id)
    if shore == nil then
        sailing()
        return
    end

    local cabin = me:map():id()
    me:dialog(npc, greetings[shore], { prev = false, next = false })
    if me:map():id() ~= cabin then
        return
    end
    if M.shore(map_id) ~= shore then
        sailing()
        return
    end

    M.land(me, map_id, shore)
end

local function find_boat(map)
    for _, npc in pairs(map:objects(OBJECT_TYPE.NPC)) do
        if npc:model():id() == NPC_ID then
            return npc
        end
    end
    return nil
end

function M.sync(map_id)
    local map = id2map(map_id)
    if map == nil then
        return
    end

    local x, y, heading = M.place(map_id, datetime())
    local boat = find_boat(map)
    if boat == nil then
        mknpc(NPC_NAME, map, x, y, { direction = heading })
        return
    end

    local before_x, before_y = boat:position()
    if math.abs(x - before_x) + math.abs(y - before_y) == 1 then
        boat:move(heading)
    end

    local after_x, after_y = boat:position()
    if after_x ~= x or after_y ~= y then
        boat:position(x, y)
    end
    if boat:direction() ~= heading then
        boat:direction(heading)
    end
end

function M.start(map)
    local id = map:model():id()
    M.sync(id)
    map:cancel_timer(TIMER_NAME)
    map:set_timer(INTERVAL_MS, TIMER_PATH, 'on_tick_' .. id, { name = TIMER_NAME })
end

for map_id in pairs(ROUTES) do
    M['on_tick_' .. map_id] = function()
        M.sync(map_id)
    end
end

return M
