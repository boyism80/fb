-- npc: 곰굴도우미

return {
    on_click = function(me, npc)
        ::NPC_38_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_38_26CA81AB'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_38_55A49E43'), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_38_0001
        end
    end
}
