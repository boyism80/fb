-- npc: 똘똘이도우미

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_278_7EECAF6D'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_278_B2F06650'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_278_055DE0A4'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_278_2E339E8B'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local faq = {
            text('SCRIPT_NPC_278_2ACD1CE4'),
            text('SCRIPT_NPC_278_CA7947B7'),
            text('SCRIPT_NPC_278_BD86D2A8'),
            text('SCRIPT_NPC_278_68FED555'),
            text('SCRIPT_NPC_278_C672B532'),
            text('SCRIPT_NPC_278_3B863462'),
            text('SCRIPT_NPC_278_C178DC2C'),
            text('SCRIPT_NPC_278_903D02A7'),
            text('SCRIPT_NPC_278_F6FCBD4B'),
            text('SCRIPT_NPC_278_6E3CD0DA'),
            text('SCRIPT_NPC_278_A5C180E7'),
        }
        local answers = {
            text('SCRIPT_NPC_278_B5BD75B2'),
            text('SCRIPT_NPC_278_33E34014'),
            text('SCRIPT_NPC_278_B3BEF26F'),
            text('SCRIPT_NPC_278_18EDE46A'),
            text('SCRIPT_NPC_278_68126BB3'),
            text('SCRIPT_NPC_278_0D30E66C'),
            text('SCRIPT_NPC_278_1E0C6D30'),
            text('SCRIPT_NPC_278_18ED08D2'),
            text('SCRIPT_NPC_278_DD455F85'),
            text('SCRIPT_NPC_278_36D133DC'),
        }

        ::NPC_278_LIST::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_278_36B38412'), faq, { prev = false, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil or sel == 11 then
            return
        end

        if sel == 8 then
            button = me:dialog(npc, text('SCRIPT_NPC_278_4F721587'),
                { prev = false, next = true, wide = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_278_34CE5743'),
                { prev = false, next = true, wide = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            button = me:dialog(npc, text('SCRIPT_NPC_278_C55CB426'), { prev = false, next = true, wide = true })
        else
            button = me:dialog(npc, answers[sel], { prev = false, next = true, wide = true })
        end
        if button == DIALOG_RESULT.QUIT then
            return
        end
        goto NPC_278_LIST
    end
}
