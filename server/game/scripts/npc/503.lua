-- npc: 보름달

return {
    on_click = function(me, npc)
        me:dialog(npc, text('SCRIPT_NPC_503_1CF3BB90'), { prev = false, next = false })
    end
}
