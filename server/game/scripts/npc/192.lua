-- npc: 하문주

return {
    on_click = function(me, npc)
        me:dialog(npc, text('SCRIPT_NPC_192_3291D958'), { prev = false, next = false })
    end
}
