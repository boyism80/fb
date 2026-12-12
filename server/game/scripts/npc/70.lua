-- npc: 부여경비병

return {
    on_click = function(me, npc)
        me:dialog(npc, text('SCRIPT_NPC_70_0EF505E7'), { prev = false, next = false })
    end
}
