-- npc: 부여-일본섬뱃사공

return {
    on_click = function(me, npc)
        local t = datetime()
        local minute = t.minute
        if minute >= 40 then
            -- Arrival window is time-gated: do not allow QUIT to skip disembark.
            me:dialog(npc, text('SCRIPT_NPC_195_34AA45F5'), { prev = false, next = false })
            local map = id2map(1822)
            if map ~= nil then
                me:map(map, { 54, 14 })
            end
        elseif minute >= 10 then
            -- Arrival window is time-gated: do not allow QUIT to skip disembark.
            me:dialog(npc, text('SCRIPT_NPC_205_A1A0971C'), { prev = false, next = false })
            local map = id2map(1822)
            if map ~= nil then
                me:map(map, { 194, 14 })
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_195_62AA5BBD'), { prev = false, next = false })
        end
    end
}
