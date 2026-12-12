-- npc: 전갈굴도우미

return {
    on_click = function(me, npc)
        ::NPC_46_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_46_4A7CEF23'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_46_574375F3'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_46_0001
        end
    end
}
