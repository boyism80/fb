-- npc: 뭉치
local npc = require('lib.npc')

local SELL_CATEGORIES = {
    { text('SCRIPT_NPC_15_7C80A08A'), 11 },
    { text('SCRIPT_NPC_15_24D2E375'), 12 },
    { text('SCRIPT_NPC_15_8077F84A'), 13 },
    { text('SCRIPT_NPC_15_758CBA3E'), 14 },
    { text('SCRIPT_NPC_15_4FF73DAD'), 15 },
    { text('SCRIPT_NPC_15_A4DDE459'), 16 },
    { text('SCRIPT_NPC_15_A443792F'), 17 },
    { text('SCRIPT_NPC_15_98008D49'), 18 },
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
