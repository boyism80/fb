-- npc: 환상의섬대장장이
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
            },
        })
    end
}
