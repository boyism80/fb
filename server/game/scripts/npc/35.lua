-- npc: 쥐굴도우미

return {
    on_click = function(me, npc)
        ::NPC_35_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_35_2AB84211'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_35_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_35_BE658635'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_35_0001
        end

        ::NPC_35_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_35_D28AF039'),
            { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_35_0002
        end
    end
}
