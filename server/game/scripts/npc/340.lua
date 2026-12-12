-- npc: 복불복도우미
local server = require('lib.server')

return {
    on_click = function(me, npc)
        if me:role() >= ROLE.ADMIN then
            local sel, btn = me:list(npc, text('SCRIPT_NPC_310_05CA9BC1'), {
                text('SCRIPT_NPC_340_0852838E'),
                text('SCRIPT_NPC_310_AAD244DD'),
                text('SCRIPT_NPC_340_FF75B4FF'),
            }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_338_DDEDAEE0'), {
            text('SCRIPT_NPC_338_CEFF402E'),
            text('SCRIPT_NPC_338_17A6E2DA'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            if server.warp_to_return_map(me) ~= true then
                me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
            end
        elseif sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_338_11D51930'), { prev = false, next = false })
        end
    end
}
