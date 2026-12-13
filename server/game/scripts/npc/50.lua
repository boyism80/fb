-- npc: 자호굴도우미

return {
    on_click = function(me, npc)
        ::NPC_50_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_50_DA0BB531'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_50_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_50_6C9C6540', id2mob(326):name(), id2item(3028):name()), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_50_0001
        end
    end
}
