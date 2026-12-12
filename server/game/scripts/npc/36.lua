-- npc: 사슴굴도우미

return {
    on_click = function(me, npc)
        ::NPC_36_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_36_8B53ECFD'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_36_45E6405E'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_36_0000
        end
    end
}
