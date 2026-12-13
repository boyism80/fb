-- npc: 돌돌이
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DETECTIVE)
        if q == nil or q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            return
        end
        local step = q:step()

        if step == 1 or step == 2 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_133_E7950C55'), {
                text('SCRIPT_NPC_133_E55D0EFD'),
                text('SCRIPT_NPC_133_55EDDD66'),
                text('SCRIPT_NPC_133_8EBFEE06'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_133_80222EEE'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_133_6BB5DBB4'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                q:step(3)
                me:dialog(npc, text('SCRIPT_NPC_133_508492AA'), { prev = false, next = false })
            elseif sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_133_C9CB174D'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_133_774BB670'), { prev = false, next = false })
            end
            return
        end

        if step == 8 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_134_2BD829F4'), {
                text('SCRIPT_NPC_134_7E8EC652'),
                text('SCRIPT_NPC_134_D23B6CFE'),
                text('SCRIPT_NPC_134_0898E49B'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_134_4B1A21D8'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                q:step(9)
                me:dialog(npc, text('SCRIPT_NPC_134_8FE10C0D'), { prev = false, next = false })
            elseif sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_134_F8EF1BAC', id2npc(134):name()), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_134_789852F4'), { prev = false, next = false })
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
