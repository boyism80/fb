-- npc: 절대곰

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_459_D2B124B9'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
