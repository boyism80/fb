-- npc: 쥐굴도우미

return {
    on_click = function(me, npc)
        ::NPC_35_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_35_2AB84211'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_35_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_35_2FF72246', id2item(3019):name()), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_35_0001
        end

        ::NPC_35_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_35_C2A100AB', id2item(3020):name()),
            { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_35_0002
        end
    end
}
