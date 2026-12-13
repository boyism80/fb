-- npc: 만리장성잡화상06

return {
    on_click = function(me, npc)
        ::NPC_399_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_399_2B9041AE'), { text('SCRIPT_NPC_399_5F89435D'), text('SCRIPT_NPC_399_DC9EE4D9') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local button = me:dialog(npc,
                text('SCRIPT_NPC_399_BB03AC88'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_399_6BE56154'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc,
                text('SCRIPT_NPC_399_228A4601'),
                { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        elseif sel == 2 then
            local messages = {
                text('SCRIPT_NPC_399_4356E9A9'),
                text('SCRIPT_NPC_399_1E22B1D8', text('MAP_NAME_14'), text('MAP_NAME_14')),
                text('SCRIPT_NPC_399_37986E17', text('MAP_NAME_673')),
                text('SCRIPT_NPC_399_8B5643B7'),
                text('SCRIPT_NPC_399_69F41054'),
            }
            local msg = messages[math.random(1, #messages)]
            local button = me:dialog(npc, msg, { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_399_0000
    end
}
