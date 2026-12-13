-- npc: 남팀워프

return {
    on_click = function(me, npc)
        if property("ns_start") ~= 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_500_74C2CA69'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local map = id2map(22)
            if map then
                me:map(map, math.random(192, 202), math.random(103, 112))
            end
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_500_41C70114', me:name()),
            { text('SCRIPT_NPC_501_A65EBAC9'), text('SCRIPT_NPC_501_1100D297') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            me:map(129, math.random(13, 17), math.random(45, 47))
        end
    end
}
