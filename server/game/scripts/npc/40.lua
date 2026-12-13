-- npc: 인형굴도우미

return {
    on_click = function(me, npc)
        ::NPC_40_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_40_6A2F2C95'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_40_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_40_EDD54575', id2mob(332):name(), id2item(10056):name()), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_40_0001
        end
    end
}
