-- npc: 만리장성잡화상04

return {
    on_click = function(me, npc)
        local messages = {
            text('SCRIPT_NPC_397_4356E9A9'),
            text('SCRIPT_NPC_397_37986E17', text('MAP_NAME_673')),
            text('SCRIPT_NPC_397_D63596BC'),
            text('SCRIPT_NPC_397_8B5643B7'),
            text('SCRIPT_NPC_397_E2E1D917', text('MAP_NAME_862')),
        }
        local msg = messages[math.random(1, #messages)]
        local button = me:dialog(npc, msg, { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
    end
}
