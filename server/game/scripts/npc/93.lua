-- npc: 파괴왕
local SUMMON_ITEMS = {
    '해골왕의뼈',
    '유성지의보패',
    '불의수정',
    '하선녀의실타래',
}

return {
    on_click = function(me, npc)
        local sel = me:list(npc, '....', { text('SCRIPT_NPC_93_4BA20F74') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        local items = {}
        for _, name in ipairs(SUMMON_ITEMS) do
            items[name] = 1
        end
        if not me:has_items(items) then
            me:dialog(npc, text('SCRIPT_NPC_93_06135D5F'), { prev = false, next = false })
            return
        end
        if not me:rmitem(items, ITEM_DELETE_TYPE.GIVE) then
            me:dialog(npc, text('SCRIPT_NPC_93_06135D5F'), { prev = false, next = false })
            return
        end
        local x, y = npc:position()
        npc:destroy()
        me:spawn_mob('파괴왕', x, y, { owned = false })
    end
}
