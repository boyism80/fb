-- npc: 물망동도우미

return {
    on_click = function(me, npc)
        ::NPC_48_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_48_D7C830CC'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_48_0010::
        button = me:dialog(npc, text('SCRIPT_NPC_47_F03629D1', id2mob(371):name(), id2mob(372):name()), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_48_0001
        end
    end
}
