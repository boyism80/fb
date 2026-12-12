-- npc: 회상틈새의백호

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
