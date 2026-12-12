-- npc: 현무의육체

return {
    on_click = function(me, npc)
        if me:class() ~= CLASS.WARRIOR then
            me:dialog(npc, ".....zZZ", { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_429_A17D4F47'), { prev = false, next = false })
    end
}
