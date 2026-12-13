-- npc: 원주민주술사
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local suffixes = { '장갑', '팔찌', '반지', '선류', '방패', '투구' }
        local btn

        ::NPC_177_0001::
        btn = me:dialog(npc, text('SCRIPT_NPC_177_A135519C'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_177_0002::
        local sel, button = me:list(npc, text('SCRIPT_NPC_177_69DA5EE8'), {
            text('SCRIPT_NPC_177_F6E418D5', id2item(1633):name()),
            text('SCRIPT_NPC_177_F6E418D5', id2item(1631):name()),
            text('SCRIPT_NPC_177_F6E418D5', id2item(1629):name()),
            text('SCRIPT_NPC_177_F6E418D5', id2item(1627):name()),
            text('SCRIPT_NPC_177_F6E418D5', id2item(1008):name()),
            text('SCRIPT_NPC_177_F6E418D5', id2item(4048):name()),
        }, { prev = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_177_0001
        end
        if sel < 1 or sel > #suffixes then
            return
        end

        local suffix = suffixes[sel]
        local item_tainted = '문신' .. suffix
        local item_result = '주술' .. suffix

        ::NPC_177_0003::
        btn = me:dialog(npc, text('SCRIPT_NPC_177_2F4C45B7'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local materials = { [item_tainted] = 1, ['향료'] = 1, ['기름'] = 1 }
        local code = me:exchange({ ['item'] = materials },
            { ['item'] = { [item_result] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_177_5EDE9852'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', name2item(item_result):name()),
                { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_177_390EDCD9', name2item(item_tainted):name(), id2mob(1121):name()),
            { prev = false, next = false })
    end
}
