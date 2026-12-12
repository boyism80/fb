-- npc: 부롱또또
local JOIN_MONEY = 100

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_486_86567227'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        btn = me:dialog(npc,
            "현재 [누적상금]전 의 상금이 \\n누적되어 있습니다. \\n\\n매주 발표되는 실제 로또번호를 기반으로 당첨자가 결정됩니다.\\n\\n월요일부터 금요일까지 참여가 가능합니다.",
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        btn = me:dialog(npc, text('SCRIPT_NPC_486_BBA31952'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_486_48F826FC', JOIN_MONEY), {
            text('SCRIPT_NPC_486_77476FAC'),
            text('SCRIPT_NPC_486_708A2805'),
            "=============================================",
            text('SCRIPT_NPC_486_7C878575'),
            text('SCRIPT_NPC_486_73D9D929'),
            text('SCRIPT_NPC_486_6CC089D9'),
            "=============================================",
            text('SCRIPT_NPC_486_F7A34690'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 or sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_486_EE66BC9D'), { prev = false, next = false })
        elseif sel == 4 or sel == 5 or sel == 6 or sel == 7 then
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        elseif sel == 8 then
            me:dialog(npc, text('SCRIPT_NPC_486_2C6E682A'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        end
    end
}
