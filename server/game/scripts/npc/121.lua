-- npc: 퉁퉁대감
local quest = require('lib.quest')
local enum = require('lib.enum')
local npc_lib = require('lib.npc')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_TUNGTUNG)
        local lighthouse = me:quest(quest.QUEST_LIGHTHOUSE)

        if q ~= nil and q:completed() and lighthouse ~= nil and not lighthouse:completed() and npc_lib.reissue_quest_item(me, npc, '선장의일기2', { ['호박'] = 10 }, text('SCRIPT_NPC_121_69628B8B')) then
            return
        end

        if lighthouse == nil or lighthouse:completed() or lighthouse:step() ~= 2 then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end

        if q == nil then
            local selected = me:list(npc, text('SCRIPT_NPC_121_78AF8FFB'),
                { text('SCRIPT_NPC_121_8313A286'), text('SCRIPT_NPC_121_6F6C8895') })
            if selected == nil or selected ~= 1 then
                return
            end
            local q = me:start_quest(quest.QUEST_TUNGTUNG)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_121_46053FF2'), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_121_228CD905'), { prev = false, next = false })
            return
        end

        if not me:has_items('호박', 10) then
            me:dialog(npc, text('SCRIPT_NPC_121_E1C5FB13'), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_121_8C5FB297'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ['호박'] = 10 } },
            { ['item'] = { ['선장의일기2'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_121_E1C5FB13'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_121_C829F920', id2item(20145):name()), { prev = false, next = false })
            return
        end
        q:complete()
        lighthouse:step(3)
        me:push_achievement(32, text('SCRIPT_NPC_121_3B483D8A', id2npc(174):name()), 7, 1)
        me:dialog(npc, text('SCRIPT_NPC_121_5E81B8FA'), { prev = false, next = false })
    end
}
