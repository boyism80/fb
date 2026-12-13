-- npc: 곰굴도우미

return {
    on_click = function(me, npc)
        ::NPC_38_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_38_26CA81AB'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_38_F05538F5', id2mob(613):name(), id2item(3025):name()), { prev = true, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_38_0001
        end
    end
}
