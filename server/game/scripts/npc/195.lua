-- npc: 부여-섬뱃사공

return {
    on_click = function(me, npc)
        local t = datetime()
        local minute = t.minute
        if minute >= 40 and minute <= 59 then
            -- Arrival window is time-gated: do not allow QUIT to skip disembark.
            me:dialog(npc, text('SCRIPT_NPC_195_34AA45F5'), { prev = false, next = false })
            local map = id2map(1744)
            if map ~= nil then
                me:map(map, { 14, 26 })
            end
        elseif minute >= 0 and minute <= 19 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_195_62AA5BBD'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        elseif minute >= 20 and minute <= 40 then
            -- Arrival window is time-gated: do not allow QUIT to skip disembark.
            me:dialog(npc, text('SCRIPT_NPC_195_AE958DAA', text('MAP_NAME_1596')), { prev = false, next = false })
            local map = id2map(1744)
            if map ~= nil then
                me:map(map, { 14, 240 })
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_195_62AA5BBD'), { prev = false, next = false })
        end
    end
}
