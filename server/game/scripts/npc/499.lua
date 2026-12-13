-- npc: 남북무한도우미

return {
    on_click = function(me, npc)
        ::NPC_499_MENU::
        local sel, list_btn = me:pursuit(npc, text('SCRIPT_NPC_499_4F604C01'), {
            text('SCRIPT_NPC_499_F2C4E7C6'),
            text('SCRIPT_NPC_499_256B24DE'),
            text('SCRIPT_NPC_499_558AB3DC'),
            text('SCRIPT_NPC_499_209C3EC3'),
        })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_499_0A8C9CAF', me:name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_499_37C74E31'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_499_AEA3D6B2'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_499_98576960'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_499_32379107'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_499_DFE8B9B3'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_499_FB4F638C'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_499_1C1D23FA', me:name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_499_MENU
        end

        if sel == 2 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_499_F1421034'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_499_MENU
        end

        if sel == 3 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_499_9DD82A71'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_499_MENU
        end

        if sel == 4 then
            local ns_start = property("ns_start")
            if ns_start == 2 then
                local winner = property("ns_winner_team")
                local btn = me:dialog(npc, text('SCRIPT_NPC_499_93288C6B'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
            else
                if me:dialog(npc, text('SCRIPT_NPC_499_FBDA8088'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
            end
            goto NPC_499_MENU
        end
    end
}
