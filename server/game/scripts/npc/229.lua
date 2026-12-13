-- npc: 호위무사
local REQUIRED_ITEMS = {
    '해골왕의뼈',
    '유성지의보패',
    '하선녀의실타래',
    '불의수정',
}

local WARP_MAP_ID = 1842
local WARP_X_MIN, WARP_X_MAX = 13, 16
local WARP_Y_MIN, WARP_Y_MAX = 35, 38

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_229_5F1C0906', id2item(20054):name(), id2item(20055):name(), id2item(20060):name(), id2item(20053):name()),
            { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local required_table = {}
        for _, name in ipairs(REQUIRED_ITEMS) do
            required_table[name] = 1
        end
        if not me:has_items(required_table) then
            me:dialog(npc, text('SCRIPT_NPC_229_F0ABD35B'), { prev = false, next = false })
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_229_B6A81B01'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local map = id2map(WARP_MAP_ID)
        if map == nil then
            me:dialog(npc, text('MESSAGE_ASSET_INVALID_MAP_NAME'), { prev = false, next = false })
            return
        end
        local x = math.random(WARP_X_MIN, WARP_X_MAX)
        local y = math.random(WARP_Y_MIN, WARP_Y_MAX)
        me:map(map, { x, y })
    end
}
