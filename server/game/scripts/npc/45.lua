-- npc: 사마귀굴도우미

return {
    on_click = function(me, npc)
        ::NPC_45_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_45_81CE704B'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_45_0010::
        button = me:dialog(npc, text('SCRIPT_NPC_45_8F726A70', id2mob(334):name()), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_45_0001
        end
    end
}
