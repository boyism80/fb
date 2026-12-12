-- npc: 고구려-일본섬뱃사공

return {
    on_click = function(me, npc)
        local t = datetime()
        local minute = t.minute
        if minute >= 40 and minute <= 59 then
            -- Arrival window is time-gated: do not allow QUIT to skip disembark.
            me:dialog(npc, text('SCRIPT_NPC_197_B9797E80'), { prev = false, next = false })
            local map = id2map(1809)
            if map ~= nil then
                me:map(map, { 54, 14 })
            end
        elseif minute >= 0 and minute <= 19 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_195_62AA5BBD'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        elseif minute >= 20 and minute <= 40 then
            -- Arrival window is time-gated: do not allow QUIT to skip disembark.
            me:dialog(npc, text('SCRIPT_NPC_205_A1A0971C'), { prev = false, next = false })
            local map = id2map(1811)
            if map ~= nil then
                me:map(map, { 1, 44 })
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_195_62AA5BBD'), { prev = false, next = false })
        end
    end
}
