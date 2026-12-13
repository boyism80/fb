-- npc: 도삭산대신선
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAECHUN)
        if q == nil then
            return
        end
        if q:completed() then
            return
        end
        if q:step() ~= 1 then
            return
        end

        if not me:has_items("신선의책", 1) then
            return
        end

        ::NPC_368_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_368_1D8A4032', id2item(20134):name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_368_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_368_9D287C35', id2item(20134):name(), text('MAP_NAME_976')),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_368_0000
        end

        ::NPC_368_0002::
        button = me:dialog(npc,
            text('SCRIPT_NPC_368_ABC94A5B', id2item(20134):name(), text('MAP_NAME_976'), id2item(20107):name(), text('MAP_NAME_976')),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_368_0001
        end

        button = me:dialog(npc, text('SCRIPT_NPC_368_DBB4327A'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { ["신선의책"] = 1 } },
            { ['item'] = { ["도삭산의서"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_368_A5637DEF', id2item(20134):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_368_8D36395C'), { prev = false, next = false })
            return
        end

        local map = id2map(1034)
        if map then
            me:map(map, { 14, 14 })
        end

        me:push_achievement(47, text('SCRIPT_NPC_368_1AAF2B6C', text('MAP_NAME_976')), 6, 25)
        q:complete()
    end
}
