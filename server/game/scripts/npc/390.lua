-- npc: 어버이날
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_390_F0713C53', id2item(60019):name()),
            menu = {
                { text('SCRIPT_NPC_390_8DAB5BA4'), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
            },
        })
    end
}
