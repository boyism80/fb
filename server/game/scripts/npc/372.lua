-- npc: 도삭산1000층포목상
local npc = require('lib.npc')
local dosak = require('lib.dosak')

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_372_4F604C01'),
            menu = dosak.with_exit(me, {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
            }),
        })
    end
}
