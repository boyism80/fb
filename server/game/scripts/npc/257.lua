-- npc: 도삭산600층주모
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_257_4F604C01'),
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
                { text('SCRIPT_NPC_257_19C060ED'), function(me, ch)
                    return npc.show_hold_money_menu(me, ch)
                end },
                { text('SCRIPT_NPC_257_7D0CBE35'), function(me, ch)
                    return npc.show_return_money_menu(me, ch)
                end },
                { text('SCRIPT_NPC_257_31A77264'), function(me, ch)
                    return npc.show_hold_item_menu(me, ch)
                end },
                { text('SCRIPT_NPC_257_971FAD5E'), function(me, ch)
                    return npc.show_return_item_menu(me, ch)
                end },
            },
        })
    end
}
