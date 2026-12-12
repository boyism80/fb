-- npc: 날씨알려주는돌

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_554_F8A074EA'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local sel, btn = me:list(npc, "...", { text('SCRIPT_NPC_554_096CB114') })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            button = me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
