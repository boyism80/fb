-- npc: 부여경비병

return {
    on_click = function(me, npc)
        me:dialog(npc, text('SCRIPT_NPC_70_5573DD3A', id2npc(31):name()), { prev = false, next = false })
    end
}
