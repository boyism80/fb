-- npc: 만리장성잡화상10

return {
    on_click = function(me, npc)
        local messages = {
            text('SCRIPT_NPC_403_4C9DD265', id2npc(7):name()),
            text('SCRIPT_NPC_403_C27F4F6C', text('MAP_NAME_10932')),
            text('SCRIPT_NPC_403_3EE3957F'),
            text('SCRIPT_NPC_403_47E22E92', id2npc(68):name()),
            text('SCRIPT_NPC_403_D93CA1C8'),
        }
        local msg = messages[math.random(1, #messages)]
        local button = me:dialog(npc, msg, { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
