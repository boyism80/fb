-- npc: 장명지

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_360_1B0ADDE2'), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local t = datetime()
        local month = (t and t.month) and t.month or 1
        if month < 1 or month > 12 then
            month = 1
        end
        me:dialog(npc, text('SCRIPT_NPC_358_B3844D29', tostring(month)), { prev = false, next = false })
    end
}
