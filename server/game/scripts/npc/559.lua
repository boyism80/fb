-- npc: 직녀

return {
    on_click = function(me, npc)
        if me:gender() == GENDER.MALE then
            local button = me:dialog(npc, text('SCRIPT_NPC_559_D3C7AD15'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        local button = me:dialog(npc,
            text('SCRIPT_NPC_559_27995087', me:name()),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_559_A262F4B8'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        button = me:dialog(npc, text('SCRIPT_NPC_558_B696D2A3'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if me:mkitem('직녀의옷', 1) == nil then
            return
        end

        local village = id2map(10932)
        if village ~= nil then
            me:map(village, math.random(52, 59), math.random(46, 50))
        end
    end
}
