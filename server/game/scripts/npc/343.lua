-- npc: 부롱대미궁입장

return {
    on_click = function(me, npc)
        local sel = me:list(npc, text('SCRIPT_NPC_343_E01E60B7'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
        if sel == nil then
            return
        end

        if sel == 1 then
            local map = name2map("부롱대미궁")
            if map then
                me:map(map, math.random(1, 6), math.random(1, 6))
            end
            return
        end

        if sel == 2 then
            local button = me:dialog(npc, text('SCRIPT_NPC_343_6C68F3E1'), { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
