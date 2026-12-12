-- npc: 백호제단지기

return {
    on_click = function(me, npc)
        local d = me:dialog(npc, text('SCRIPT_NPC_452_A70F16B8', me:name()),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        d = me:dialog(npc, text('SCRIPT_NPC_452_38A6268B'),
            { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        local list_msg = "그대는 나에게 바라는 것이 무엇인가?\n\n나의 백호제단 기여순위: -위\n현재 백호제단 기여총점: -/1250 마력"
        local sel, btn = me:list(npc, list_msg, {
            text('SCRIPT_NPC_452_3E44F88B'),
            text('SCRIPT_NPC_452_40F98F65'),
            text('SCRIPT_NPC_452_4F68D682'),
            text('SCRIPT_NPC_452_09BC2821'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            me:dialog(npc, text('SCRIPT_NPC_452_E2C46B23'), { prev = false, next = false })
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_452_183A0D5D'), { prev = false, next = false })
            return
        end
        if sel == 3 then
            me:dialog(npc, text('SCRIPT_NPC_452_32664C03'), { prev = false, next = false })
            return
        end
        if sel == 4 then
            me:dialog(npc, text('SCRIPT_NPC_452_0181F404'), { prev = false, next = false })
            return
        end
    end
}
