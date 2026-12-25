-- npc: 어리버리한곰
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local smoked_salmon_name = id2item(60053):name()
        if property("check") == 25 and me:has_items("훈제연어", 5) then
            local btn = me:dialog(npc, text('SCRIPT_NPC_460_26F135F8'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_460_A608A2E6', smoked_salmon_name), {
                id2item(10610):name(),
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
                    me:dialog(npc, text('SCRIPT_NPC_460_57984CE1', smoked_salmon_name, smoked_salmon_name), { prev = false, next = false })
                    return
                elseif code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_460_CED7909D', id2item(10610):name()), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_460_0C85B5A2', id2item(10610):name()), { prev = false, next = false })
            end
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_460_00D8FE43'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_460_7C95A5D1', id2item(60054):name(), smoked_salmon_name), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_460_6680C96E', smoked_salmon_name), {
            text('SCRIPT_NPC_460_767CCFF2'),
            id2item(10610):name(),
            text('SCRIPT_NPC_460_365505CF'),
            id2item(12442):name(),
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
