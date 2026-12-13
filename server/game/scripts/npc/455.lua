-- npc: 현무제단지기

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_455_99B45C6E', me:name(), id2mob(60018):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc,
            text('SCRIPT_NPC_455_471F796E', id2item(10732):name()),
            { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
