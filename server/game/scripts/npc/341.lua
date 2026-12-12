-- npc: 토토입장

return {
    on_click = function(me, npc)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_341_30B0CD93'), { text('SCRIPT_NPC_341_30EEF53D'), text('SCRIPT_NPC_341_20A6AA03') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local map = name2map("복불복몬스터토토")
            if map then
                me:map(map, math.random(20, 25), math.random(10, 20))
            end
        elseif sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_341_573B6538'), { prev = false, next = false })
        end
    end
}
