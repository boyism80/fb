-- npc: 돌순이
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q_jingo = me:quest(quest.QUEST_JINGOGYUN)
        if q_jingo and q_jingo:step() == 5 then
            ::NPC_133_0001::
            local b = me:dialog(npc, text('SCRIPT_NPC_133_19F46C55'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_133_0010::
            b = me:dialog(npc, text('SCRIPT_NPC_133_BA5388A4'), { prev = true, next = true })
            if b == DIALOG_RESULT.PREV then
                goto NPC_133_0001
            end
            if b == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_133_0011::
            b = me:dialog(npc, text('SCRIPT_NPC_133_5633D3BA'), { prev = true, next = true })
            if b == DIALOG_RESULT.PREV then
                goto NPC_133_0010
            end
            if b == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_133_0012::
            b = me:dialog(npc, text('SCRIPT_NPC_133_D63384DE'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            q_jingo:step(6)
            return
        end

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
                q:step(2)
                me:dialog(npc, text('SCRIPT_NPC_133_508492AA'), { prev = false, next = false })
            elseif sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_133_C9CB174D'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_133_774BB670'), { prev = false, next = false })
            end
            return
        end

        if step == 11 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_133_E5956FF3'), {
                text('SCRIPT_NPC_133_C6ACDEA7'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_133_A67B0366'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                q:step(12)
                me:dialog(npc, text('SCRIPT_NPC_133_903E95C4'), { prev = false, next = false })
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
