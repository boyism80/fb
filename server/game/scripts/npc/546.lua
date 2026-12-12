-- npc: 칠중하종료

return {
    on_click = function(me, npc)
        local map = name2map("칠중하입구")
        if map == nil then
            me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
            return
        end
        local x = math.random(4, 30)
        local y = math.random(9, 12)
        me:mkitem("십억경보상비", 1)
        me:map(map, x, y)
    end
}
