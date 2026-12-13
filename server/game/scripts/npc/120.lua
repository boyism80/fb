-- npc: 탕탕대감
local quest = require('lib.quest')
local enum = require('lib.enum')
local npc_lib = require('lib.npc')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_TANGTANG)
        local lighthouse = me:quest(quest.QUEST_LIGHTHOUSE)

        if q ~= nil and q:completed() and lighthouse ~= nil and not lighthouse:completed() and npc_lib.reissue_quest_item(me, npc, '선장의일기4', { ['태존도'] = 1 }, id2item(82):name()) then
            return
        end

        if lighthouse == nil or lighthouse:completed() or lighthouse:step() ~= 4 then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end

        if q == nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_120_8BB0A4EB', id2item(82):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            local selected = me:list(npc, text('SCRIPT_NPC_120_EE610A43', id2item(82):name()), { text('SCRIPT_NPC_120_693179F3'), text('SCRIPT_NPC_120_D4B46C31') })
            if selected == nil or selected ~= 1 then
                return
            end

            local q = me:start_quest(quest.QUEST_TANGTANG)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_120_5B9F7F93'), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_120_3FF652D1', id2item(82):name()), { prev = false, next = false })
            return
        end

        if not me:has_items('태존도', 1) then
            me:dialog(npc, text('SCRIPT_NPC_120_839FB821', id2item(82):name()), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_120_DCE712DE'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ['태존도'] = 1 } },
            { ['item'] = { ['선장의일기4'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_120_839FB821', id2item(82):name()), { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_120_C829F920', id2item(20147):name()), { prev = false, next = false })
            return
        end
        q:complete()
        lighthouse:step(5)
        me:push_achievement(32, text('SCRIPT_NPC_120_EC3C4C42', id2npc(174):name()), 7, 1)
        me:dialog(npc, text('SCRIPT_NPC_120_2A2A9BF1'), { prev = false, next = false })
    end
}
