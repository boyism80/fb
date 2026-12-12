-- npc: 초보사냥터도우미

return {
    on_click = function(me, npc)
        ::NPC_34_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_34_00C3112A'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_34_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_34_231BC579'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_34_0001
        end

        ::NPC_34_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_34_268CC391'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_34_0002
        end
    end
}
