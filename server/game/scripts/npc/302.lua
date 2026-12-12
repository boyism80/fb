-- npc: 미궁장기알판매상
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
                { '금전 맡기기', function(me, ch)
                    return npc.show_hold_money_menu(me, ch)
                end },
                { '물건 맡기기', function(me, ch)
                    return npc.show_hold_item_menu(me, ch)
                end },
                { '금전 찾기', function(me, ch)
                    return npc.show_return_money_menu(me, ch)
                end },
                { '물건 찾기', function(me, ch)
                    return npc.show_return_item_menu(me, ch)
                end },
            },
        })
    end
}
