-- npc: 채희
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_238_7217B9DD'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local cost = { ['홍옥'] = 5, ['국광'] = 5, ['깨끗한얼음'] = 10, ['참수박'] = 2 }
        local code = me:exchange({ ['item'] = cost },
            { ['item'] = { ['과일화채'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_238_EE825895', id2item(10042):name(), id2item(3033):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_238_5E49A0C5', id2item(20255):name()), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_238_1F3CEB75', id2item(20255):name()), { prev = false, next = false })
    end
}
