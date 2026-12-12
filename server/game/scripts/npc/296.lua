-- npc: 고윷사

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_291_47E12C77'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
