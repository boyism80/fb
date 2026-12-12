-- npc: 백두촌대장장이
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
                { npc.label_repair(), function(me, ch)
                    return npc.show_repair_menu(me, ch)
                end },
                { npc.label_repair_all(), function(me, ch)
                    return npc.show_repair_all_menu(me, ch)
                end },
                { npc.label_rename_weapon(), function(me, ch)
                    return npc.show_rename_weapon_menu(me, ch)
                end },
            },
        })
    end
}
