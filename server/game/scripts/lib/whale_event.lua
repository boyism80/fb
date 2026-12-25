local ferry_boat = require('lib.ferry_boat')
local whale = require('lib.whale')
local event = require('lib.event')

local M = {}

local DECK_ID = 2190
local CABIN_ID = 6491
local PIER_ID = 1809
local TIMER_NAME = 'whale_event'
local TIMER_PATH = 'scripts/lib/whale_event.lua'
local INTERVAL_MS = 1000
local PERIOD_HOURS = 4
local APPEAR_MINUTE = 5
local LIMIT_SECONDS = 300
local APPEAR_CHANCE = 0.5
local RARE_CHANCE = 0.5
local COIN_PILES = 100
local COIN_VALUE = 100
local COIN_NAME = '금전'
local BOARDING = { left = 1, right = 17, y = 40 }
local REWARD_TOP = 15

local PROP_PHASE = 'whale_event.phase'
local PROP_UNTIL = 'whale_event.until'
local PROP_SLOT = 'whale_event.slot'
local PROP_WON = 'whale_event.won'

local PHASE = { FIGHT = 'fight', LOOT = 'loot' }

local COMMON = {
    { '얼음칼', 1 }, { '똥', 3 }, { '천둥부적', 1 }, { '갈색시약', 2 }, { '도깨비가죽', 1 },
    { '가시철단도', 1 }, { '환두대도', 1 }, { '대마령봉', 1 }, { '삼촉현창', 1 },
}
local ROSE = {
    { '유리의장미', 1 }, { '보라방패', 1 }, { '청호박', 1 }, { '녹호박', 1 },
    { '연자호박', 1 }, { '적호박', 1 }, { '연녹호박', 1 },
}
local PRISON = {
    { '죄수복', 1 }, { '철방패', 1 }, { '회호박', 1 }, { '황호박', 1 },
    { '연청호박', 1 }, { '갈호박', 2 },
}
local BUNDLES = {
    { items = ROSE, rares = { '끈옷3', '웨딩드레스5' } },
    { items = ROSE, rares = { '끈옷3', '올리브색망또', '웨딩드레스6' } },
    { items = PRISON, rares = { '끈옷3', '웨딩드레스5' } },
    { items = PRISON, rares = { '끈옷3', '올리브색망또', '웨딩드레스6' } },
}

local function seconds_left()
    local left = (property(PROP_UNTIL) or 0) - now()
    if left > LIMIT_SECONDS then
        return 0
    end
    return math.max(0, math.floor(left))
end

local function enter_phase(phase)
    property(PROP_PHASE, phase)
    property(PROP_UNTIL, now() + LIMIT_SECONDS)
end

local function announce(map, key)
    for _, ch in pairs(map:objects(OBJECT_TYPE.CHARACTER)) do
        ch:message(text(key), MESSAGE_TYPE.WORLD)
    end
end

local function land(me, shore)
    local map = me:map()
    if map ~= nil and map:id() == DECK_ID then
        ferry_boat.land(me, PIER_ID, shore)
    end
end

local function clear_deck(map)
    local shore = property(PROP_WON) and ferry_boat.SHORE.AWAY or ferry_boat.SHORE.HOME
    for _, ch in pairs(map:objects(OBJECT_TYPE.CHARACTER)) do
        land(ch, shore)
    end
end

local function free_cells(map)
    local cells = {}
    for y = REWARD_TOP, map:height() - 1 do
        for x = 0, map:width() - 1 do
            if not map:block(x, y) and map:at(x, y, OBJECT_TYPE.NPC) == nil then
                table.insert(cells, { x, y })
            end
        end
    end
    return cells
end

function M.rewards()
    local bundle = BUNDLES[math.random(#BUNDLES)]
    local names = {}
    for _, items in ipairs({ COMMON, bundle.items }) do
        for _, item in ipairs(items) do
            for _ = 1, item[2] do
                table.insert(names, item[1])
            end
        end
    end
    for _, name in ipairs(bundle.rares) do
        if math.random() < RARE_CHANCE then
            table.insert(names, name)
        end
    end
    return names
end

local function drop_rewards(map)
    local cells = free_cells(map)
    local function take_cell()
        if #cells == 0 then
            return nil
        end
        return table.remove(cells, math.random(#cells))
    end

    for _, name in ipairs(M.rewards()) do
        local cell = take_cell()
        if cell ~= nil then
            map:mkitem(name, cell, { lifetime = false })
        end
    end
    for _ = 1, COIN_PILES do
        local cell = take_cell()
        if cell ~= nil then
            map:mkitem(COIN_NAME, cell, { lifetime = false, count = COIN_VALUE })
        end
    end
end

function M.close(map, won)
    property(PROP_WON, won)
    property(PROP_PHASE, nil)
    property(PROP_UNTIL, nil)
    whale.dismiss(map)
    clear_deck(map)
    for _, item in pairs(map:objects(OBJECT_TYPE.ITEM)) do
        item:destroy()
    end
end

function M.open(map)
    local body = whale.summon(map)
    if body == nil then
        return nil
    end

    property(PROP_WON, false)
    enter_phase(PHASE.FIGHT)
    return body
end

local function appear(map)
    local cabin = id2map(CABIN_ID)
    if cabin == nil then
        return
    end
    local passengers = cabin:objects(OBJECT_TYPE.CHARACTER)
    if next(passengers) == nil or M.open(map) == nil then
        return
    end

    for _, ch in pairs(passengers) do
        local from = ch:map()
        if from ~= nil and from:id() == CABIN_ID then
            ch:map(map, { math.random(BOARDING.left, BOARDING.right), BOARDING.y })
            ch:message(text('SCRIPT_LIB_WHALE_EVENT_APPEAR'), MESSAGE_TYPE.WORLD)
            ch:message(text('SCRIPT_LIB_WHALE_EVENT_LIMIT'), MESSAGE_TYPE.WORLD)
        end
    end
end

local function draw(map)
    local time = datetime()
    if time.hour % PERIOD_HOURS ~= 0 or time.minute ~= APPEAR_MINUTE or not event.is('고래') then
        return
    end

    local slot = string.format('%04d%02d%02d%02d', time.year, time.month, time.day, time.hour)
    if property(PROP_SLOT) == slot then
        return
    end
    property(PROP_SLOT, slot)
    if math.random() < APPEAR_CHANCE then
        appear(map)
    end
end

local function fight(map)
    local alive = whale.alive(map)
    if property(PROP_PHASE) ~= PHASE.FIGHT then
        return
    end
    if alive then
        if seconds_left() == 0 then
            M.close(map, false)
        end
        return
    end

    property(PROP_WON, true)
    enter_phase(PHASE.LOOT)
    map:timer(LIMIT_SECONDS, TIMER_TYPE.DECREASE)
    announce(map, 'SCRIPT_LIB_WHALE_EVENT_WON')
    drop_rewards(map)
end

function M.on_tick()
    local map = id2map(DECK_ID)
    if map == nil then
        return
    end

    local phase = property(PROP_PHASE)
    if phase == PHASE.FIGHT then
        fight(map)
    elseif phase == PHASE.LOOT then
        if seconds_left() == 0 then
            M.close(map, true)
        end
    else
        clear_deck(map)
        draw(map)
    end
end

function M.start(map)
    map:cancel_timer(TIMER_NAME)
    map:set_timer(INTERVAL_MS, TIMER_PATH, 'on_tick', { name = TIMER_NAME })
end

function M.enter(me)
    if property(PROP_PHASE) ~= nil then
        me:timer(seconds_left(), TIMER_TYPE.DECREASE)
    end
end

function M.leave(me)
    me:timer(0, TIMER_TYPE.OFF)
end

function M.greet(me, npc)
    local options = { text('SCRIPT_LIB_WHALE_EVENT_LAND_YES'), text('SCRIPT_LIB_WHALE_EVENT_LAND_NO') }
    local selected, button = me:list(npc, text('SCRIPT_LIB_WHALE_EVENT_LAND_ASK'), options)
    if button == DIALOG_RESULT.QUIT or selected ~= 1 then
        return
    end
    land(me, property(PROP_PHASE) == PHASE.LOOT and ferry_boat.SHORE.AWAY or ferry_boat.SHORE.HOME)
end

return M
