-- npc: 자철공
local quest = require('lib.quest')
local enum = require('lib.enum')
local REQUIRED_ITEMS = { ["자철석"] = 1, ["무슈후슈의뿔"] = 10 }

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BLUEEAR)

        if q == nil then
            ::NPC_562_0000::
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_562_FAAAB873'), {
                text('SCRIPT_NPC_562_71F2F2EC'),
                text('SCRIPT_NPC_562_6EBD7314'),
                text('SCRIPT_NPC_562_D58FC1CC'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_79ACB69E'),
                    { prev = false, next = false })
                if dialog_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if dialog_btn == DIALOG_RESULT.PREV then
                    goto NPC_562_0000
                end
                return
            end
            if sel == 3 then
                me:dialog(npc, text('SCRIPT_NPC_562_B290803C'), { prev = false, next = false })
                return
            end
            if sel == 2 then
                ::NPC_562_0001::
                local dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_7C0C8D88'),
                    { prev = true, next = true })
                if dialog_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if dialog_btn == DIALOG_RESULT.PREV then
                    goto NPC_562_0000
                end
                ::NPC_562_0002::
                dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_3114043D'),
                    { prev = true, next = true })
                if dialog_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if dialog_btn == DIALOG_RESULT.PREV then
                    goto NPC_562_0001
                end
                ::NPC_562_0003::
                dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_AC375A82'),
                    { prev = true, next = true })
                if dialog_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if dialog_btn == DIALOG_RESULT.PREV then
                    goto NPC_562_0002
                end
                ::NPC_562_0004::
                dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_14F512BF'), { prev = true, next = true })
                if dialog_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if dialog_btn == DIALOG_RESULT.PREV then
                    goto NPC_562_0003
                end
                ::NPC_562_0005::
                dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_526F2B4E'), { prev = false, next = true })
                if dialog_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if dialog_btn == DIALOG_RESULT.PREV then
                    goto NPC_562_0004
                end
                q = me:start_quest(quest.QUEST_BLUEEAR)
                if q == nil then
                    return
                end
                if q then
                    q:step(1)
                end
            end
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_562_31D47419'), { prev = false, next = false })
            return
        end

        if q:step() == 1 then
            if not me:has_items(REQUIRED_ITEMS) then
                me:dialog(npc, text('SCRIPT_NPC_562_526F2B4E'), { prev = false, next = false })
                return
            end
            ::NPC_562_0010::
            local dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_F249DC8D'), { prev = false, next = true })
            if dialog_btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_562_0011::
            dialog_btn = me:dialog(npc, text('SCRIPT_NPC_562_5E2297CA'), { prev = false, next = true })
            if dialog_btn == DIALOG_RESULT.QUIT then
                return
            end
            if dialog_btn == DIALOG_RESULT.PREV then
                goto NPC_562_0010
            end
            local code = me:exchange({ ['item'] = REQUIRED_ITEMS },
                { ['item'] = { ["지남침"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_357_AE11DC64'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_562_60EAB85A'), { prev = false, next = false })
                return
            end
            q:complete()
            return
        end
    end
}
