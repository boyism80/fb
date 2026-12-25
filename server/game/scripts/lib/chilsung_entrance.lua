-- Chilseok/Seollal/Yudu 칠성당 entrance gate.
local festival = require('lib.festival')

local M = {}

local OFFERINGS_CHILSEOK = { '벼', '호박부침', '잉어구이' }
local OFFERINGS_YUDU = { '유두벼', '유두콩', '유두조' }

local function push_back(me)
    local map = me:map()
    if map == nil then
        return
    end
    local x, y = me:position()
    me:message(text('SCRIPT_LIB_CHILSUNG_ENTRANCE_A3A3C1A6'), MESSAGE_TYPE.STATE)
    me:map(map, x, y + 1)
end

local function enterable()
    local t = datetime()
    if t == nil then
        return false
    end
    return festival.is_triple_hour(t.hour or 0) and (t.minute or 0) <= 30
end

local function enter_chilsung(me)
    me:message(text('SCRIPT_LIB_CHILSUNG_ENTRANCE_557BB2B5', text('MAP_NAME_10954')), MESSAGE_TYPE.STATE)
    return me:map(10954, math.random(7, 10), 13)
end

local function try_offerings(me, festival_name, offerings, intro)
    if not enterable() then
        me:dialog(nil, text('SCRIPT_LIB_CHILSUNG_ENTRANCE_026E969B', text('MAP_NAME_10954')), { prev = false, next = false })
        push_back(me)
        return
    end

    local btn = me:dialog(nil, intro, { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        push_back(me)
        return
    end

    local missing = {}
    for _, name in ipairs(offerings) do
        if not me:has_items(name, 1) then
            missing[#missing + 1] = name
        end
    end

    if #missing > 0 then
        for _, name in ipairs(missing) do
            btn = me:dialog(nil, text('SCRIPT_LIB_CHILSUNG_ENTRANCE_EB42A914', name2item(name):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                break
            end
        end
        push_back(me)
        return
    end

    if not festival.is(festival_name) or not enterable() then
        me:dialog(nil, text('SCRIPT_LIB_CHILSUNG_ENTRANCE_026E969B', text('MAP_NAME_10954')), { prev = false, next = false })
        push_back(me)
        return
    end

    local cost = {}
    for _, name in ipairs(offerings) do
        cost[name] = 1
    end
    if not me:rmitem(cost, ITEM_DELETE_TYPE.GIVE) then
        push_back(me)
        return
    end
    for _, name in ipairs(offerings) do
        me:message(text('SCRIPT_LIB_CHILSUNG_ENTRANCE_AE11E52F', name2item(name):name()), MESSAGE_TYPE.STATE)
    end

    if enter_chilsung(me) ~= true then
        for _, name in ipairs(offerings) do
            me:mkitem(name, 1)
        end
    end
end

function M.try_enter(me)
    if me == nil or not me:is(OBJECT_TYPE.CHARACTER) then
        return
    end

    if festival.is('설날') then
        enter_chilsung(me)
    elseif festival.is('칠석') then
        try_offerings(me, '칠석', OFFERINGS_CHILSEOK, text('SCRIPT_LIB_CHILSUNG_ENTRANCE_659D6E04', id2item(12439):name(), id2item(12438):name()))
    elseif festival.is('유두') then
        try_offerings(me, '유두', OFFERINGS_YUDU, text('SCRIPT_LIB_CHILSUNG_ENTRANCE_20ED0C94', id2item(21003):name(), id2item(21004):name(), id2item(21005):name()))
    else
        me:dialog(nil, text('SCRIPT_LIB_CHILSUNG_ENTRANCE_026E969B', text('MAP_NAME_10954')), { prev = false, next = false })
        push_back(me)
    end
end

return M
