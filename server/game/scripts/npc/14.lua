-- npc: 이쁜이
local npc = require('lib.npc')

local SELL_CATEGORIES = {
    { text('SCRIPT_NPC_14_7C80A08A'), 2 },
    { text('SCRIPT_NPC_14_24D2E375'), 3 },
    { text('SCRIPT_NPC_14_8077F84A'), 4 },
    { text('SCRIPT_NPC_14_758CBA3E'), 5 },
    { text('SCRIPT_NPC_14_4FF73DAD'), 6 },
    { text('SCRIPT_NPC_14_A4DDE459'), 7 },
    { text('SCRIPT_NPC_14_A443792F'), 8 },
    { text('SCRIPT_NPC_14_1FB719FD'), 9 },
}

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch, SELL_CATEGORIES)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
            },
        })
    end
}
