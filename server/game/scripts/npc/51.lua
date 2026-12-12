-- npc: 비밀세작도우미

return {
    on_click = function(me, npc)
        ::NPC_51_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_51_F166DC1A'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_51_F38A4B80'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_51_0001
        end
    end
}
