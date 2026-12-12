-- npc: 떡쇠마누라
local enum = require('lib.enum')

local ITEM_FRUIT_SALAD = '과일화채'
local REPAIRS = {
    { input = '웨딩드레스1', output = '웨딩드레스5' },
    { input = '웨딩드레스2', output = '웨딩드레스6' },
    { input = '웨딩드레스3', output = '웨딩드레스7' },
}

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_237_F1D6984F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_237_DFE04724'), {
            text('SCRIPT_NPC_237_32BE7729'),
            text('SCRIPT_NPC_237_09BE867F'),
            text('SCRIPT_NPC_237_7849D535'),
            text('SCRIPT_NPC_237_BB074698'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil or sel == 4 then
            return
        end
        if sel < 1 or sel > 3 then
            return
        end

        local r = REPAIRS[sel]
        local code = me:exchange({ ['item'] = { [ITEM_FRUIT_SALAD] = 1, [r.input] = 1 } },
            { ['item'] = { [r.output] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_237_9A068250'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_237_52F4A9EB'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_237_C93267F8'), { prev = false, next = false })
    end
}
