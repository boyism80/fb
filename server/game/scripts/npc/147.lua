-- npc: 북천황신수
local MOB_NAME = '북천황'
local SPAWN_X, SPAWN_Y = 10, 9

return {
    on_click = function(me, npc)
        ::NPC_147_0001::
        local northern_emperor_name = id2mob(1051):name()
        local btn = me:dialog(npc, text('SCRIPT_NPC_147_817CF5E6', northern_emperor_name), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_147_0010::
        btn = me:dialog(npc, text('SCRIPT_NPC_147_F0E5471F', northern_emperor_name), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_147_0001
        end
        ::NPC_147_0011::
        btn = me:dialog(npc, text('SCRIPT_NPC_147_B265E69E', northern_emperor_name), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_147_0010
        end
        ::NPC_147_0012::
        btn = me:dialog(npc, text('SCRIPT_NPC_147_48FF5067', northern_emperor_name, northern_emperor_name, id2item(20017):name()), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_147_0011
        end
        ::NPC_147_0013::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_147_0A6BF16C', id2item(20017):name()), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }, { prev = false })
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
            me:dialog(npc, text('SCRIPT_NPC_147_00C3DE74', id2item(20017):name()), { prev = false, next = false })
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_147_C408F4B4', id2item(20017):name(), northern_emperor_name), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not me:rmitem(required_table, ITEM_DELETE_TYPE.GIVE) then
            me:dialog(npc, text('SCRIPT_NPC_147_00C3DE74', id2item(20017):name()), { prev = false, next = false })
            return
        end
        me:spawn_mob(MOB_NAME, SPAWN_X, SPAWN_Y, { owned = false })
        me:dialog(npc, text('SCRIPT_NPC_147_B37189B8', northern_emperor_name), { prev = false, next = false })
    end
}
