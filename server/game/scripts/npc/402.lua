-- npc: 만리장성잡화상09

return {
    on_click = function(me, npc)
        ::NPC_402_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_402_5160EE34'), { text('SCRIPT_NPC_402_E7E46419'), text('SCRIPT_NPC_402_A13012DB') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local button = me:dialog(npc, text('SCRIPT_NPC_402_FB79E8CD'),
                { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        elseif sel == 2 then
            local messages = {
                text('SCRIPT_NPC_399_8B5643B7'),
                text('SCRIPT_NPC_402_8114D0FF'),
                text('SCRIPT_NPC_402_8A914EA3'),
                text('SCRIPT_NPC_402_1E22B1D8', text('MAP_NAME_22'), text('MAP_NAME_22')),
                text('SCRIPT_NPC_402_D93CA1C8'),
            }
            local msg = messages[math.random(1, #messages)]
            local button = me:dialog(npc, msg, { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_402_0000
    end
}
