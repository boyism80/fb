-- npc: 견우

return {
    on_click = function(me, npc)
        if me:gender() == GENDER.FEMALE then
            local button = me:dialog(npc, text('SCRIPT_NPC_558_B4D5FD98'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        local button = me:dialog(npc,
            text('SCRIPT_NPC_558_FF93FD40', me:name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_558_6A6C51E4'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_558_B696D2A3'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if me:mkitem('견우의지팡이', 1) == nil then
            return
        end

        local village = id2map(10932)
        if village ~= nil then
            me:map(village, math.random(52, 59), math.random(46, 50))
        end
    end
}
