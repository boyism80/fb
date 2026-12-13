-- Yudu 칠성당 고사 (정각 감지=timer, 대사 간격=sleep).
local festival = require('lib.festival')
local npc_speak = require('lib.npc_speak')
local quest = require('lib.quest')

local M = {}

local MAP_ID = 10954
local TIMER_NAME = 'yudu_gosa'
local TIMER_PATH = 'scripts/lib/yudu_gosa.lua'
local NPC_BAEK = 502
local ACHIEVEMENT_GOSA = 561

local LINES = {
    text('SCRIPT_LIB_YUDU_GOSA_E0523A4B'),
    text('SCRIPT_LIB_YUDU_GOSA_193B247C'),
    text('SCRIPT_LIB_YUDU_GOSA_F1D7B434'),
    text('SCRIPT_LIB_YUDU_GOSA_872B94E9'),
    text('SCRIPT_LIB_YUDU_GOSA_D2129124'),
}

local LINE_INTERVAL_MS = 5000
local REWARDS = { '수단', '건단', '상화병', '밀전병' }

local PROP_RUNNING = 'sesi.yudu_gosa_running'
local PROP_HOUR = 'sesi.yudu_gosa_hour'

local function hour_key(t)
    return string.format('%04d-%02d-%02d-%02d', t.year or 0, t.month or 0, t.day or 0, t.hour or 0)
end

local function run_ceremony(map)
    if property(PROP_RUNNING) then
        return
    end
    property(PROP_RUNNING, true)

    npc_speak.lines(map, NPC_BAEK, LINES, LINE_INTERVAL_MS, function()
        return festival.is('유두')
    end, '백남인')

    property(PROP_RUNNING, false)
end

function M.on_tick()
    if not festival.is('유두') then
        property(PROP_HOUR, nil)
        return
    end

    local map = id2map(MAP_ID)
    if map == nil then
        return
    end

    local t = datetime()
    if t == nil then
        return
    end
    if not festival.is_triple_hour(t.hour or 0) or (t.minute or 0) ~= 0 then
        return
    end

    local key = hour_key(t)
    if property(PROP_HOUR) == key or property(PROP_RUNNING) then
        return
    end
    property(PROP_HOUR, key)
    run_ceremony(map)
end

function M.start(map)
    map = map or id2map(MAP_ID)
    if map == nil then
        return false
    end
    map:cancel_timer(TIMER_NAME)
    local id = map:set_timer(1000, TIMER_PATH, 'on_tick', { name = TIMER_NAME })
    return id ~= nil
end

local function reward_refusal()
    if not festival.is('유두') then
        return text('SCRIPT_LIB_YUDU_GOSA_202DA898', text('MAP_NAME_10954'))
    end
    local t = datetime()
    if t == nil or not festival.is_triple_hour(t.hour or 0) then
        return text('SCRIPT_LIB_YUDU_GOSA_4A7D66F7')
    end
    if property(PROP_RUNNING) then
        return text('SCRIPT_LIB_YUDU_GOSA_26BA14D3')
    end
    return nil
end

function M.try_reward(me, npc)
    if me == nil then
        return false
    end
    if not festival.is('유두') then
        return false
    end

    local refusal = reward_refusal()
    if refusal ~= nil then
        me:dialog(npc, refusal, { prev = false, next = false })
        return true
    end

    local reward = REWARDS[math.random(1, #REWARDS)]
    local btn = me:dialog(npc, text('SCRIPT_LIB_YUDU_GOSA_B26C8EAE'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_LIB_YUDU_GOSA_98A05761', name2item(reward):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    refusal = reward_refusal()
    if refusal ~= nil then
        me:dialog(npc, refusal, { prev = false, next = false })
        return true
    end
    if me:mkitem(reward, 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_YUDU_GOSA_B60DD3DF'), { prev = false, next = false })
        return true
    end
    me:message(text('SCRIPT_LIB_CASTLE_NPC_9FB0030C', name2item(reward):name()), MESSAGE_TYPE.STATE)

    local q = me:quest(quest.QUEST_YUDU_GOSA) or me:start_quest(quest.QUEST_YUDU_GOSA)
    if q ~= nil then
        q:inc_progress(1)
        me:push_achievement(ACHIEVEMENT_GOSA, text('SCRIPT_LIB_YUDU_GOSA_477D48A7', q:progress(), id2npc(502):name()), 7, 1)
    end

    local village = id2map(10932)
    if village ~= nil then
        me:map(village, math.random(52, 59), math.random(46, 50))
    end
    return true
end

return M
