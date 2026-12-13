-- npc: 배전
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q == nil or main_q:step() ~= 10 then
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            return
        end

        ::NPC_32_0001::
        local b = me:dialog(npc, text('SCRIPT_NPC_32_F0CAD3EE'), { prev = false, next = true })
        if b == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_32_0002::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_32_1780EDDA'), { text('SCRIPT_NPC_32_A59ED37A'), text('SCRIPT_NPC_32_5EA04A96') }, { prev = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_32_0001
        end
        if sel ~= 1 then
            return
        end
        ::NPC_32_0003::
        b = me:dialog(npc, text('SCRIPT_NPC_32_1D1FC7CE'), { prev = true, next = true })
        if b == DIALOG_RESULT.QUIT then
            return
        end
        if b == DIALOG_RESULT.PREV then
            goto NPC_32_0002
        end
        ::NPC_32_0004::
        b = me:dialog(npc, text('SCRIPT_NPC_32_00058148'), { prev = true, next = true })
        if b == DIALOG_RESULT.QUIT then
            return
        end
        if b == DIALOG_RESULT.PREV then
            goto NPC_32_0003
        end
        ::NPC_32_0005::
        sel, btn = me:list(npc, text('SCRIPT_NPC_32_872C623A'), { text('SCRIPT_NPC_32_A25EFC6F'), text('SCRIPT_NPC_32_EDB82220') }, { prev = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_32_0004
        end
        if sel ~= 1 then
            return
        end
        local code = me:exchange({ ['money'] = 20000 }, { ['item'] = { ["창힐독본"] = 2 } })
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_32_A53B07BC'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_32_D1E90125', id2item(14006):name()), { prev = false, next = false })
            return
        end
        main_q:step(11)
        me:dialog(npc, text('SCRIPT_NPC_167_41A8EBBA'), { prev = false, next = false })
    end
}
