-- npc: 폭노폭노
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_487_4F604C01'),
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
                { '귀환', function(me, ch)
                    local map = id2map(22)
                    if map then
                        me:map(map, math.random(3, 8), math.random(5, 9))
                        return DIALOG_RESULT.NEXT
                    end
                    return me:dialog(ch, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
                end },
            },
        })
    end
}
