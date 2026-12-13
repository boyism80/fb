-- npc: 미궁화투패판매상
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
                { text('SCRIPT_NPC_303_19C060ED'), function(me, ch)
                    return npc.show_hold_money_menu(me, ch)
                end },
                { text('SCRIPT_NPC_303_31A77264'), function(me, ch)
                    return npc.show_hold_item_menu(me, ch)
                end },
                { text('SCRIPT_NPC_303_8B256164'), function(me, ch)
                    return npc.show_return_money_menu(me, ch)
                end },
                { text('SCRIPT_NPC_303_32F1B860'), function(me, ch)
                    return npc.show_return_item_menu(me, ch)
                end },
            },
        })
    end
}
