-- npc: 백세인
local quest = require('lib.quest')
local enum = require('lib.enum')
local festival = require('lib.festival')

local function craft_songpyeon(me, npc, filler_name, result_name, missing_filler_msg, success_msg)
    if not me:has_items(filler_name, 1) then
        me:dialog(npc, missing_filler_msg, { prev = false, next = false })
        return
    end
    if not me:has_items("깨", 1) then
        me:dialog(npc, text('SCRIPT_NPC_357_B3FB33C6'), { prev = false, next = false })
        return
    end
    if not me:has_items("쌀가루", 1) then
        me:dialog(npc, text('SCRIPT_NPC_357_820FC78F', id2item(12409):name()), { prev = false, next = false })
        return
    end

    local code = me:exchange({ ['item'] = { [filler_name] = 1, ["깨"] = 1, ["쌀가루"] = 1 } },
        { ['item'] = { [result_name] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_357_AE11DC64'), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_357_9AED7B9C'), { prev = false, next = false })
        return
    end
    me:dialog(npc, success_msg, { prev = false, next = false })
end

local function run_chuseok(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_357_2AEAF567'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_354_6FEAE164'), {
        text('SCRIPT_NPC_357_3AC76878'),
        text('SCRIPT_NPC_357_6521AC57'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    if sel == 1 then
        btn = me:dialog(npc,
            text('SCRIPT_NPC_357_02FCEB6C'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_357_A2D55ABE'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_357_D083D870', text('MAP_NAME_10943')),
            { prev = false, next = false })
        return
    end

    if sel == 2 then
        btn = me:dialog(npc, text('SCRIPT_NPC_357_5D73F7C0'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local mat_sel, mat_btn = me:list(npc, text('SCRIPT_NPC_357_6EA47C23'), {
            text('SCRIPT_NPC_357_379AD5CA'),
            text('SCRIPT_NPC_357_37B983D2'),
            text('SCRIPT_NPC_357_7A8FDF31'),
        }, { prev = false })
        if mat_btn == DIALOG_RESULT.QUIT then
            return
        end
        if mat_sel == nil then
            return
        end

        if mat_sel == 1 then
            craft_songpyeon(me, npc, "밤", "밤송편", text('SCRIPT_NPC_357_64986553'), text('SCRIPT_NPC_357_C08951F0'))
        elseif mat_sel == 2 then
            craft_songpyeon(me, npc, "호두", "호두송편", text('SCRIPT_NPC_357_AE945470'), text('SCRIPT_NPC_357_E69C5E43'))
        elseif mat_sel == 3 then
            local edible_pumpkin_name = id2item(12411):name()
            craft_songpyeon(me, npc, "식용호박", "호박송편", text('SCRIPT_NPC_357_5929149F', edible_pumpkin_name), text('SCRIPT_NPC_357_EA1C92DF', edible_pumpkin_name))
        end
    end
end

local function run_junghwa(me, npc)
    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:step() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end
    if me:has_items("찌그러진냄비", 1) then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end

    local button = me:dialog(npc, text('SCRIPT_NPC_357_796B9D1F'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_357_54CB3977'),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_357_2B8AE8C9'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if me:mkitem("찌그러진냄비", 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', id2item(12427):name()), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_357_85FACB52', id2npc(357):name()), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('추석') then
            run_chuseok(me, npc)
        elseif festival.is('중화절') then
            run_junghwa(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        end
    end
}
