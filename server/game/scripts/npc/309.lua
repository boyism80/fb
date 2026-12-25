-- npc: 사용자오엑스
local npc = require('lib.npc')

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_309_FF3AFDB8'),
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { text('SCRIPT_NPC_309_E617F9CD'), function(me, ch)
                    local map = id2map(10565)
                    if map then
                        me:map(map, math.random(13, 15), math.random(2, 4))
                        return DIALOG_RESULT.NEXT
                    end
                    return me:dialog(ch, text('SCRIPT_NPC_309_EF731C02'), { prev = false, next = false })
                end },
                { text('SCRIPT_NPC_309_17887308'), function(me, ch)
                    if property('oxquiz_open') == 1 then
                        local map = id2map(1480)
                        if map then
                            me:map(map, math.random(13, 15), math.random(2, 4))
                            return DIALOG_RESULT.NEXT
                        end
                        return me:dialog(ch, text('SCRIPT_NPC_309_EF731C02'), { prev = false, next = false })
                    end
                    return me:dialog(ch, text('SCRIPT_NPC_309_FFDDB3AD'), { prev = false, next = false })
                end },
            },
        })
    end
}
