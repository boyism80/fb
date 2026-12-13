-- npc: 백호제단지기

return {
    on_click = function(me, npc)
        local d = me:dialog(npc, text('SCRIPT_NPC_452_5C8711A8', me:name(), id2mob(60018):name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_452_5BD2AF2B', id2item(10732):name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        local list_msg = text('SCRIPT_NPC_452_755F475C')
        local sel, btn = me:list(npc, list_msg, {
            text('SCRIPT_NPC_452_3E44F88B'),
            text('SCRIPT_NPC_452_40F98F65'),
            text('SCRIPT_NPC_452_E7B28A32', id2npc(452):name(), id2item(10732):name()),
            text('SCRIPT_NPC_452_09BC2821'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            me:dialog(npc, text('SCRIPT_NPC_452_EAD61B7A', id2item(10732):name()), { prev = false, next = false })
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_452_183A0D5D'), { prev = false, next = false })
            return
        end
        if sel == 3 then
            me:dialog(npc, text('SCRIPT_NPC_452_F223F623', id2item(10732):name()), { prev = false, next = false })
            return
        end
        if sel == 4 then
            me:dialog(npc, text('SCRIPT_NPC_452_0181F404'), { prev = false, next = false })
            return
        end
    end
}
