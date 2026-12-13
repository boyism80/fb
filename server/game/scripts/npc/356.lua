-- npc: 정어언
local quest = require('lib.quest')
local enum = require('lib.enum')
local festival = require('lib.festival')

local ACHIEVEMENT_TTEOKGUK = 565

local function run_seollal(me, npc)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_356_5A258F87'), {
        text('SCRIPT_NPC_356_88DEB68A'),
        text('SCRIPT_NPC_356_6BE90C59'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    if sel == 1 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_356_D75D0EA7'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc,
            text('SCRIPT_NPC_356_2E4391F7'),
            { prev = false, next = false })
        return
    end

    if sel == 2 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_356_3756B251'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_356_453F2116', id2item(14238):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if not me:has_items("잡초풀", 100) then
            me:dialog(npc, text('SCRIPT_NPC_356_405B9AC7', id2item(14238):name()), { prev = false, next = false })
            return
        end

        local code = me:exchange({ ['item'] = { ["잡초풀"] = 100 } },
            { ['item'] = { ["떡국"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_356_405B9AC7', id2item(14238):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_356_0F95B227'), { prev = false, next = false })
            return
        end

        me:push_achievement(ACHIEVEMENT_TTEOKGUK, text('SCRIPT_NPC_356_4B72DF5A'), 7, 16)

        btn = me:dialog(npc, text('SCRIPT_NPC_356_A0751D4F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_356_D19677CF', text('MAP_NAME_10954')), { prev = false, next = false })
    end
end

local function run_junghwa(me, npc)
    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:step() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end
    if me:has_items("널", 1) then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end

    local button = me:dialog(npc, text('SCRIPT_NPC_356_537DA8C0'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_356_8835AD11', text('MAP_NAME_10932')), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_356_AF2C9A16'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if me:mkitem("널", 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', text('SCRIPT_NPC_356_A2B9F24C')), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_356_85FACB52', id2npc(356):name()), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('설날') then
            run_seollal(me, npc)
        elseif festival.is('중화절') then
            run_junghwa(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        end
    end
}
