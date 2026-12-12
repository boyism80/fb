-- npc: 마한종료

return {
    on_click = function(me, npc)
        local map = id2map(27546)
        if map == nil then
            me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
            return
        end
        me:mkitem("십억경보상비", 1)
        me:map(map, 7, 12)
    end
}
