-- npc: 파바로
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local GRILL_ITEMS = { '감자', '고구마', '늑대고기' }
        local GRILL_COST = 2

        local btn = me:dialog(npc, text('SCRIPT_NPC_187_6A9F0B3C'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_187_0002::
        local list = me:list(npc, text('SCRIPT_NPC_187_4CF0C773'),
            { id2item(3044):name(), id2item(3045):name(), id2item(3081):name(), text('SCRIPT_NPC_187_6CD511DA') })
        if list == nil then
            return
        end
        if list == 4 then
            return
        end
        if list < 1 or list > 3 then
            return
        end

        local item_name = GRILL_ITEMS[list]
        ::NPC_187_0003::
        btn = me:dialog(npc, text('SCRIPT_NPC_187_F9C31825', name2item(item_name):name()), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_187_0002
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_187_D33E3EF1'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_187_0003
        end

        local code = me:exchange({ ['item'] = { [item_name] = GRILL_COST } },
            { ['item'] = { ['구운' .. item_name] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_187_319B680B', name2item(item_name):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_187_3E41F6F9'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_187_E111E518'),
            { prev = false, next = false })
    end
}
