-- npc: 만리장성잡화상12

return {
    on_click = function(me, npc)
        local messages = {
            text('SCRIPT_NPC_405_3EE3957F'),
            text('SCRIPT_NPC_405_73CEF917'),
            text('SCRIPT_NPC_405_398BB830', text('MAP_NAME_861'), id2mob(532):name()),
            text('SCRIPT_NPC_405_872C377A'),
            text('SCRIPT_NPC_405_FCCA13B2'),
        }
        local msg = messages[math.random(1, #messages)]
        local button = me:dialog(npc, msg, { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
