-- npc: 금화상인

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_386_F63D8DD1', id2npc(383):name()), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_386_932AEF08'), {
            text('SCRIPT_NPC_386_F7102EC9'),
            text('SCRIPT_NPC_386_B73CD773'),
            text('SCRIPT_NPC_386_33FBCA33'),
            text('SCRIPT_NPC_386_7377F7E1'),
            text('SCRIPT_NPC_386_8A798666'),
            text('SCRIPT_NPC_386_11C68C03')
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
