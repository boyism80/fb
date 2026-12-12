-- npc: 와산종료

return {
    on_click = function(me, npc)
        local map = id2map(27874)
        if map == nil then
            me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
            return
        end
        local x = 10 + math.random(1, 4)
        local y = 33
        me:mkitem("십억경보상비", 1)
        me:map(map, x, y)
    end
}
