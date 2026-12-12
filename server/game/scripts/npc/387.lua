-- npc: 여방

return {
    on_click = function(me, npc)
        me:dialog(npc, text('SCRIPT_NPC_387_62DD5EEF'),
            { prev = false, next = false })
    end
}
