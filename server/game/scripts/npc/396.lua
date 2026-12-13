-- npc: 만리장성잡화상03

return {
    on_click = function(me, npc)
        local messages = {
            text('SCRIPT_NPC_396_8B5643B7'),
            text('SCRIPT_NPC_396_8114D0FF'),
            text('SCRIPT_NPC_396_8A914EA3'),
            text('SCRIPT_NPC_396_1E22B1D8', text('MAP_NAME_22'), text('MAP_NAME_22')),
            text('SCRIPT_NPC_396_E2E1D917', text('MAP_NAME_862')),
        }
        local msg = messages[math.random(1, #messages)]
        local button = me:dialog(npc, msg, { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
