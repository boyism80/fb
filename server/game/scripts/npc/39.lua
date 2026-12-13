-- npc: 여우굴도우미

return {
    on_click = function(me, npc)
        ::NPC_39_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_39_160B360F'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_39_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_39_C1404209', id2mob(319):name(), id2item(3022):name()), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_39_0001
        end
    end
}
