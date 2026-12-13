-- npc: 주작제단지기

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_453_D6D4671D', me:name(), id2mob(60018):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc,
            text('SCRIPT_NPC_453_DA27E0F8', id2item(10732):name()),
            { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
