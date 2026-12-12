-- npc: 장안경비대장

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_601_1D082839'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
