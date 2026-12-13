-- npc: 여방

return {
    on_click = function(me, npc)
        me:dialog(npc, text('SCRIPT_NPC_387_F1EEC421', id2item(1007):name()),
            { prev = false, next = false })
    end
}
