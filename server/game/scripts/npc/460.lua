-- npc: 어리버리한곰
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if property("check") == 25 and me:has_items("훈제연어", 5) then
            local btn = me:dialog(npc, text('SCRIPT_NPC_460_26F135F8'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_460_69F6A2FD'), {
                text('SCRIPT_NPC_460_C67F0C75'),
                text('SCRIPT_NPC_460_BD3B8055'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local code = me:exchange({ ['item'] = { ["훈제연어"] = 5 } },
                    { ['item'] = { ["당근케이크"] = 10 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_460_47FECCCF'), { prev = false, next = false })
                    return
                elseif code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_460_FD4A3E95'), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_460_006AA111'), { prev = false, next = false })
            end
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_460_00D8FE43'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_460_BCDE9291'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_460_E8861946'), {
            text('SCRIPT_NPC_460_767CCFF2'),
            text('SCRIPT_NPC_460_C67F0C75'),
            text('SCRIPT_NPC_460_365505CF'),
            text('SCRIPT_NPC_460_4BAC5A5A'),
            text('SCRIPT_NPC_460_ACC8FB1D'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 5 then
            me:dialog(npc, text('SCRIPT_NPC_460_CDF472BC'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_460_C2261CC9'), { prev = false, next = false })
    end
}
