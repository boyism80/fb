-- npc: 돼지굴도우미

return {
    on_click = function(me, npc)
        ::NPC_37_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_37_1E781173'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_37_0010::
        button = me:dialog(npc, text('SCRIPT_NPC_37_9C80C762', id2item(3038):name()), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_37_0001
        end
    end
}
