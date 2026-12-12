-- npc: 장안경비병

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_602_8F182CC2'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
