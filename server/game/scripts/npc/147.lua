-- npc: 북천황신수
local MOB_NAME = '북천황'
local SPAWN_X, SPAWN_Y = 10, 9

return {
    on_click = function(me, npc)
        ::NPC_147_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_147_497A2ABE'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_147_0010::
        btn = me:dialog(npc, text('SCRIPT_NPC_147_EC1B25A7'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_147_0001
        end
        ::NPC_147_0011::
        btn = me:dialog(npc, text('SCRIPT_NPC_147_1B4E2016'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_147_0010
        end
        ::NPC_147_0012::
        btn = me:dialog(npc, text('SCRIPT_NPC_147_05CD664A'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_147_0011
        end
        ::NPC_147_0013::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_147_6E12858C'), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_147_0012
        end
        if sel == nil or sel ~= 1 then
            return
        end
        local required_table = { ['현철'] = 1, ['오독산'] = 1 }
        if not me:has_items(required_table) then
            me:dialog(npc, text('SCRIPT_NPC_147_74F0F04B'), { prev = false, next = false })
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_147_7A7D508E'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not me:rmitem(required_table, ITEM_DELETE_TYPE.GIVE) then
            me:dialog(npc, text('SCRIPT_NPC_147_74F0F04B'), { prev = false, next = false })
            return
        end
        me:spawn_mob(MOB_NAME, SPAWN_X, SPAWN_Y, false)
        me:dialog(npc, text('SCRIPT_NPC_147_FAC920ED'), { prev = false, next = false })
    end
}
