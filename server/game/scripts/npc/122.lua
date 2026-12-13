-- npc: 통통대감
local quest = require('lib.quest')
local enum = require('lib.enum')
local npc_lib = require('lib.npc')

return {
    on_click = function(me, npc)
        local dq = me:quest(quest.QUEST_DETECTIVE)
        if dq and not dq:completed() and dq:step() == 5 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_122_176FF5D2'), {
                text('SCRIPT_NPC_122_7DA9396E'),
                text('SCRIPT_NPC_122_6B2C0070'),
                text('SCRIPT_NPC_122_00B1E1E3'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                ::NPC_122_0000::
                local btn = me:dialog(npc, text('SCRIPT_NPC_122_F966A8D5'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_122_F59B051A'),
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_122_0000
                end
                dq:step(6)
                me:dialog(npc, text('SCRIPT_NPC_122_A637D559'), { prev = false, next = false })
            elseif sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_122_9EEBB166'), { prev = false, next = false })
            end
            return
        end

        local q = me:quest(quest.QUEST_TONGTONG)
        local lighthouse = me:quest(quest.QUEST_LIGHTHOUSE)

        if q ~= nil and q:completed() and lighthouse ~= nil and not lighthouse:completed() and npc_lib.reissue_quest_item(me, npc, '선장의일기3', { ['망치'] = 1 }, id2item(20068):name()) then
            return
        end

        if lighthouse == nil or lighthouse:completed() or lighthouse:step() ~= 3 then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end

        if q == nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_122_0CAE3DD9'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_122_667708EC'), { text('SCRIPT_NPC_122_CC8593E6'), text('SCRIPT_NPC_122_3BB636CC') })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            local q = me:start_quest(quest.QUEST_TONGTONG)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_122_7BC07F20'), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_122_F1784D78'), { prev = false, next = false })
            return
        end

        if not me:has_items('망치', 1) then
            me:dialog(npc, text('SCRIPT_NPC_122_2CF8ABEA'), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_122_8FE420FE'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ['망치'] = 1 } },
            { ['item'] = { ['선장의일기3'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_122_2CF8ABEA'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_122_73BF16CB', id2item(20146):name()), { prev = false, next = false })
            return
        end
        q:complete()
        lighthouse:step(4)
        me:push_achievement(32, text('SCRIPT_NPC_122_52747DFB', id2npc(174):name()), 7, 1)
        me:dialog(npc, text('SCRIPT_NPC_122_86478D1A'), { prev = false, next = false })
    end
}
