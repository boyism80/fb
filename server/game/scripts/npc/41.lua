-- npc: 해골굴도우미

return {
    on_click = function(me, npc)
        ::NPC_41_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_41_1F7394DA'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_41_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_41_B01EAF77'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_41_0001
        end
    end
}
