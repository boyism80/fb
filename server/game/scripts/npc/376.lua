-- npc: 금권
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = '안녕하세요. 어떻게 오셨나요?',
            menu = {
                { npc.label_buy(), function(me, ch)
                    return me:dialog(ch, text('SCRIPT_NPC_376_EF3BEA51'), { prev = false, next = false })
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
            },
        })
    end
}
