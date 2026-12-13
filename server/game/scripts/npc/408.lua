-- npc: 수행간수장
local server = require('lib.server')
local REQUIRED_CIGARETTES = 5

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_408_531B6168', REQUIRED_CIGARETTES),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if not me:has_items("담배", REQUIRED_CIGARETTES) then
            me:dialog(npc, text('SCRIPT_NPC_408_0449E5AC'), { prev = false, next = false })
            return
        end

        btn = me:dialog(npc, text('SCRIPT_NPC_408_90CC946F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_408_1CFCE176', REQUIRED_CIGARETTES),
            { text('SCRIPT_NPC_408_4BBB160D'), text('SCRIPT_NPC_408_C0929689') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_408_8AF40D02'), { prev = false, next = false })
            return
        end
        if not me:has_items("담배", REQUIRED_CIGARETTES) then
            me:dialog(npc, text('SCRIPT_NPC_408_553B9923'), { prev = false, next = false })
            return
        end

        local exit_map = id2map(14)
        if exit_map == nil then
            return
        end

        me:map(exit_map, 70, 140,
            server.item_cost('scripts/npc/408.lua', '담배', REQUIRED_CIGARETTES, ITEM_DELETE_TYPE.GIVE))
    end,

    on_before_warp = function(me, name, count, delete_type)
        return server.pay_item(me, name, count, delete_type)
    end,
}
