-- npc: 신규낙랑
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)
        if q and (q:step() == 7 or q:completed()) then
            me:dialog(npc, text('SCRIPT_NPC_279_5722390A', id2item(4000):name()), { prev = false, next = false })
            return
        end

        ::NPC_279_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_279_34C35C6C'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_279_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_279_D64C5042'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_279_0001
        end

        ::NPC_279_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_279_8478D2D2'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_279_0002
        end

        ::NPC_279_0004::
        button = me:dialog(npc, text('SCRIPT_NPC_279_EB6FA696', id2item(4000):name()), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_279_0003
        end

        ::NPC_279_0005::
        button = me:dialog(npc, text('SCRIPT_NPC_279_24B7CF1F', id2item(4000):name()), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_279_0004
        end

        ::NPC_279_0006::
        button = me:dialog(npc, text('SCRIPT_NPC_279_C36F1F2E'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_279_0005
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

        me:dialog(npc, text('SCRIPT_NPC_279_75A0F9B5', id2item(4000):name()), { prev = false, next = false })
    end
}
