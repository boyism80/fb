-- npc: 청룡제단지기

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_454_D370BB18', me:name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc,
            text('SCRIPT_NPC_454_0E795B80', id2item(10732):name()),
            { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
