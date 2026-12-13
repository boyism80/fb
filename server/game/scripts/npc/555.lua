-- npc: 률
local quest = require('lib.quest')
local server = require('lib.server')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)
        if q and (q:step() == 7 or q:completed()) then
            server.warp_to_return_map(me)
            return
        end

        ::NPC_555_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_555_09DD55EC'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_555_0010::
        button = me:dialog(npc, text('SCRIPT_NPC_279_D64C5042'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_555_0001
        end

        ::NPC_555_0011::
        button = me:dialog(npc, text('SCRIPT_NPC_279_8478D2D2'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_555_0010
        end

        ::NPC_555_0012::
        button = me:dialog(npc, text('SCRIPT_NPC_279_EB6FA696', id2item(4000):name()), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_555_0011
        end

        ::NPC_555_0013::
        button = me:dialog(npc, text('SCRIPT_NPC_279_24B7CF1F', id2item(4000):name()), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_555_0012
        end

        ::NPC_555_0014::
        button = me:dialog(npc, text('SCRIPT_NPC_279_C36F1F2E'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_555_0013
        end

        if me:mkitem("노란비서", 20) == nil then
            me:dialog(npc, text('SCRIPT_NPC_279_51EBE817', id2item(4000):name()), { prev = false, next = false })
            return
        end

        if q == nil then
            q = me:start_quest(quest.QUEST_BEGINNER_PATH)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                return
            end
        end
        q:step(7)
        me:add_exp(300)

        server.warp_to_return_map(me)
    end
}
