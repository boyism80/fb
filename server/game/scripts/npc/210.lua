-- npc: 산소소탕병사

return {
    on_click = function(me, npc)
        local r = math.random(1, 3)
        if r == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_210_AE42D01F'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        elseif r == 2 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_210_D83A612B'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_210_994AC195'), { prev = false, next = false })
        end
    end
}
