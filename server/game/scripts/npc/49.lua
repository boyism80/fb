-- npc: 흉가도우미

return {
    on_click = function(me, npc)
        ::NPC_49_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_49_355CAF78'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_49_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_49_6E67ACE6', id2item(10056):name()),
            { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_49_0001
        end
    end
}
