-- npc: 노란비서상인

return {
    on_click = function(me, npc)
        local item_name = "노란비서"
        if me:has_items(item_name, 1) then
            local button = me:dialog(npc, text('SCRIPT_NPC_491_7B7F1E81', me:name(), name2item(item_name):name()),
                { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_491_41FDCBF9', name2item(item_name):name()),
            { text('SCRIPT_NPC_491_47E1686A'), text('SCRIPT_NPC_491_FD183A85') })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            if me:mkitem(item_name, 1) == nil then
                return
            end
            local button = me:dialog(npc, text('SCRIPT_NPC_491_729D746F'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
