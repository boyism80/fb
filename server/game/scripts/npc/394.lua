-- npc: 만리장성잡화상01

return {
    on_click = function(me, npc)
        ::NPC_394_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_394_3B78F230'), { text('SCRIPT_NPC_394_5D568875'), text('SCRIPT_NPC_394_4481FD30') },
            { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local button = me:dialog(npc, text('SCRIPT_NPC_394_AF693E7A'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc,
                text('SCRIPT_NPC_394_77C3371F', text('MAP_NAME_862')),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_394_1F1CF0CA'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_394_D251ED42'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_394_B87D0A8D'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_394_0D996CE8'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_394_40224170'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_394_9113D911'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        elseif sel == 2 then
            local button = me:dialog(npc, text('SCRIPT_NPC_394_5166A98F'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_394_0000
    end
}
