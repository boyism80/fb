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
            text('SCRIPT_NPC_486_A3488D42'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        btn = me:dialog(npc, text('SCRIPT_NPC_486_27BD2A1A', id2item(10237):name()),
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
