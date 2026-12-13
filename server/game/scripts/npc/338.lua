-- npc: 귀환도우미
local server = require('lib.server')

return {
    on_click = function(me, npc)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_338_DDEDAEE0'), { text('SCRIPT_NPC_338_CEFF402E'), text('SCRIPT_NPC_338_17A6E2DA') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            if not me:has_items("노란비서", 1) then
                me:dialog(npc, text('SCRIPT_NPC_338_181E6719', id2item(4000):name()), { prev = false, next = false })
                return
            end
            if server.warp_to_return_map(me, server.item_cost('scripts/npc/338.lua', "노란비서")) ~= true then
                me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
            end
        elseif sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_338_11D51930'), { prev = false, next = false })
        end
    end,

    on_before_warp = function(me, name)
        return server.pay_item(me, name)
    end,
}
