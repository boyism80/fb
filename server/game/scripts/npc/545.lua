-- npc: 흉노장로2

local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JINHWANG)
        if q == nil or q:step() ~= 3 then
            return
        end

        if not me:has_items("천상복숭아", 1) then
            me:dialog(npc, text('SCRIPT_NPC_545_B38F14AB'), { prev = false, next = false })
            return
        end

        ::NPC_545_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_545_C507456D'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_545_0001::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_545_F1513FB9'), {
            text('SCRIPT_NPC_545_46843987'),
            text('SCRIPT_NPC_545_379AC56A'),
        }, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_545_0000
        end
        if sel == nil or sel ~= 1 then
            return
        end

        ::NPC_545_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_545_A226179B'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_545_0001
        end

        ::NPC_545_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_545_691072A0'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_545_0002
        end

        ::NPC_545_0004::
        button = me:dialog(npc, text('SCRIPT_NPC_545_CB781649'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_545_0003
        end

        local code = me:exchange({ ['item'] = { ["천상복숭아"] = 1 } },
            { ['item'] = { ["진랑검"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_545_196A0B2F'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        me:push_achievement(511, text('SCRIPT_NPC_545_F7E22373'), 7, 20)
        q:step(4)
    end
}
