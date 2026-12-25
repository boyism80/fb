-- npc: 백남인
local enum = require('lib.enum')
local festival = require('lib.festival')
local yudu_gosa = require('lib.yudu_gosa')
local magpie_bridge = require('lib.magpie_bridge')
local quest = require('lib.quest')

local ACHIEVEMENT_SEOLBIM = 566
local ITEM_ID_TTEOKGUK = 20110
local ITEM_ID_SEOLBIM_MALE = 707
local ITEM_ID_SEOLBIM_FEMALE = 708
local ITEM_ID_NEEDLE = 12441
local ITEM_ID_FLUTE = 12440
local ITEM_ID_YELLOW_SCROLL = 4000
local MAP_ID_GYEONU_HOUSE = 10958
local MAP_ID_JINGNYEO_HOUSE = 10959
local MAP_ID_CHILSEOK_EXIT = 10932

local function run_seollal(me, npc)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_502_B274574F'), {
        text('SCRIPT_NPC_502_81AD390E'),
        text('SCRIPT_NPC_502_550B8CF0'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 1 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_502_CFFDAF42'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_502_54592490'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_502_9FCB9595'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_502_BB05EB2A', text('MAP_NAME_10932'), text('MAP_NAME_10932')),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_502_6F703778'), { prev = false, next = false })
        return
    end
    if sel == 2 then
        local armor_id = ITEM_ID_SEOLBIM_FEMALE
        if me:gender() == GENDER.MALE then
            armor_id = ITEM_ID_SEOLBIM_MALE
        end
        local cost_model = id2item(ITEM_ID_TTEOKGUK)
        local armor_model = id2item(armor_id)
        if cost_model == nil or armor_model == nil then
            return
        end
        local code = me:exchange({ ['item'] = { [cost_model] = 1 } },
            { ['item'] = { [armor_model] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_502_3569024E'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_502_6262844D'), { prev = false, next = false })
            return
        end

        me:push_achievement(ACHIEVEMENT_SEOLBIM, text('SCRIPT_NPC_502_A7A79A02'), 7, 16)

        local btn = me:dialog(npc, text('SCRIPT_NPC_502_72293466'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_502_975FAD5F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_502_0FD393A1'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_502_504B900D'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_502_7894C4AC'), { prev = false, next = false })
    end
end

local function ritual_open()
    if not festival.is('칠석') then
        return false
    end
    local t = datetime()
    if t == nil then
        return false
    end
    local hour = t.hour or 0
    local ritual_hour = (hour == 3 or hour == 9 or hour == 15 or hour == 21)
    return ritual_hour and (t.minute or 0) >= 10
end

local function give_chilseok_reward(me, npc)
    local reward_id = ITEM_ID_FLUTE
    if math.random(1, 2) == 1 then
        reward_id = ITEM_ID_NEEDLE
    end
    local reward_model = id2item(reward_id)
    if reward_model == nil then
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_502_3EFBB8F4', me:name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if reward_id == ITEM_ID_NEEDLE then
        btn = me:dialog(npc, text('SCRIPT_NPC_502_3E503EB3'), { prev = false, next = true })
    else
        btn = me:dialog(npc, text('SCRIPT_NPC_502_BC41E493'), { prev = false, next = true })
    end
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_502_FE6DBD4C', id2item(12440):name()),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if not ritual_open() then
        me:dialog(npc, text('SCRIPT_NPC_502_4A7D66F7'), { prev = false, next = false })
        return
    end
    if me:exchange({}, { item = { [reward_model] = 1 } }) ~= enum.exchange_result.OK then
        me:dialog(npc, text('SCRIPT_LIB_YUDU_GOSA_B60DD3DF'), { prev = false, next = false })
        return
    end
    local map = id2map(MAP_ID_CHILSEOK_EXIT)
    if map ~= nil then
        me:map(map, math.random(52, 59), math.random(46, 50))
    end
end

local function bridge_open_seconds(me, npc)
    local t = datetime()
    if t == nil or magpie_bridge.BRIDGE_HOURS[t.hour or 0] ~= true then
        me:dialog(npc, text('SCRIPT_NPC_502_4A7D66F7'), { prev = false, next = false })
        return nil
    end

    local rem = magpie_bridge.bridge_build_remaining(t)
    if rem == nil then
        me:dialog(npc, text('SCRIPT_NPC_502_B8523B33'), { prev = false, next = false })
        return nil
    end
    if rem <= 0 then
        me:dialog(npc, text('SCRIPT_NPC_502_BB8C6D8B'), { prev = false, next = false })
        return nil
    end
    return rem
end

local function received_scrolls(me, round)
    if round == nil then
        return false
    end
    local q = me:quest(quest.QUEST_MAGPIE_BRIDGE)
    return q ~= nil and q:param() == round
end

local function run_chilseok(me, npc)
    local t = datetime()
    local hour = (t and t.hour) or 0
    local minute = (t and t.minute) or 0

    -- Ritual reward window: hours 3/9/15/21, minute >= 10
    local ritual_hour = (hour == 3 or hour == 9 or hour == 15 or hour == 21)
    -- Bridge settle window (first 5 minutes of 0/6/12/18)
    local bridge_hour = (hour == 0 or hour == 6 or hour == 12 or hour == 18)

    if ritual_hour then
        if minute >= 10 then
            give_chilseok_reward(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_502_B8523B33'), { prev = false, next = false })
        end
        return
    end

    if bridge_hour then
        local rem = bridge_open_seconds(me, npc)
        if rem == nil then
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_502_C00D5174', id2mob(1351):name(), text('MAP_NAME_10957')),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_502_F57F8226', text('MAP_NAME_10957')), {
            text('SCRIPT_NPC_502_75A2F853'),
            text('SCRIPT_NPC_502_CCEC3C01'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel == nil then
            return
        end
        if sel ~= 1 then
            me:dialog(npc, text('SCRIPT_NPC_502_B8523B33'), { prev = false, next = false })
            return
        end

        local house_map_id = MAP_ID_JINGNYEO_HOUSE
        if me:gender() == GENDER.MALE then
            house_map_id = MAP_ID_GYEONU_HOUSE
        end

        local house_name = id2map(house_map_id):model():name()
        btn = me:dialog(npc, text('SCRIPT_NPC_502_5EBB1AA8', house_name), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_502_4C3F1EEA', house_name), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local minutes_left = math.max(1, math.ceil(rem / 60))
        btn = me:dialog(npc, text('SCRIPT_NPC_502_EF9D415D', minutes_left),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not received_scrolls(me, magpie_bridge.round_key()) then
            btn = me:dialog(npc, text('SCRIPT_NPC_502_B5AA92C3', id2item(4000):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        end

        local map = id2map(house_map_id)
        if map == nil then
            return
        end
        rem = bridge_open_seconds(me, npc)
        if rem == nil then
            return
        end

        local round = magpie_bridge.round_key()
        if round ~= nil and not received_scrolls(me, round) then
            local q = me:quest(quest.QUEST_MAGPIE_BRIDGE) or me:start_quest(quest.QUEST_MAGPIE_BRIDGE)
            if q ~= nil then
                local scroll = id2item(ITEM_ID_YELLOW_SCROLL)
                if scroll == nil or me:exchange({}, { item = { [scroll] = 3 } }) ~= enum.exchange_result.OK then
                    me:dialog(npc, text('SCRIPT_NPC_502_B58696A7', id2item(4000):name()), { prev = false, next = false })
                    return
                end
                q:param(round)
            end
        end

        -- Message/timer before map (thread hop).
        me:timer(rem, TIMER_TYPE.DECREASE)
        me:map(map, math.random(7, 12), math.random(6, 12))
        return
    end

    me:dialog(npc, text('SCRIPT_NPC_502_4A7D66F7'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        if festival.is('설날') then
            run_seollal(me, npc)
        elseif festival.is('칠석') then
            run_chilseok(me, npc)
        elseif festival.is('유두') then
            yudu_gosa.try_reward(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_502_202DA898', text('MAP_NAME_10954')), { prev = false, next = false })
        end
    end
}
