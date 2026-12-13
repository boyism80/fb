-- npc: 하문주

return {
    on_click = function(me, npc)
        me:dialog(npc, text('SCRIPT_NPC_192_3C1D0B57', id2mob(532):name()), { prev = false, next = false })
    end
}
