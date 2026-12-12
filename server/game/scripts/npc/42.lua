-- npc: 유령굴도우미

return {
    on_click = function(me, npc)
        ::NPC_42_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_42_1A119A4C'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_42_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_42_6025B644'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_42_0001
        end
    end
}
