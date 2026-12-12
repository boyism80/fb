-- npc: 유령화화

return {
    on_click = function(me, npc)
        ::NPC_380_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_380_85713567'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_380_0002::
        btn = me:dialog(npc, text('SCRIPT_NPC_380_5A55CB99'),
            { prev = true, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_380_0001
        end
    end
}
