-- npc: 백호의육체

return {
    on_click = function(me, npc)
        if me:class() ~= CLASS.ROGUE then
            me:dialog(npc, ".....zZZ", { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_429_A17D4F47'), { prev = false, next = false })
    end
}
