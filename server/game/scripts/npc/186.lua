-- npc: 천선도사

local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_ALCOHOLIC_DRINK)
        local btn

        if q ~= nil and q:step() == 3 then
            if me:has_items('청심사주', 1) then
                ::NPC_186_0001::
                btn = me:dialog(npc, text('SCRIPT_NPC_186_99285E93', id2npc(241):name(), id2item(2210):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_186_0002::
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_186_B07990CA', id2item(10268):name()),
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_186_0001
                end
                local code = me:exchange({ ['item'] = { ['청심사주'] = 1 } },
                    { ['item'] = { ["고대금속조각'음"] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_186_15C898CC', id2item(2210):name()), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', id2item(10268):name()),
                        { prev = false, next = false })
                    return
                end
                q:step(4)
                me:push_achievement(40, text('SCRIPT_NPC_186_42C3FBC8', id2item(2210):name(), id2npc(186):name()), 7, 20)
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_186_17C2394D', text('MAP_NAME_670')), { prev = false, next = false })
    end
}
