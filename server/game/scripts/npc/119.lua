-- npc: 찬찬
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DETECTIVE)
        if q == nil or q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            return
        end
        local step = q:step()

        if step == 13 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_119_D156966B'), {
                text('SCRIPT_NPC_119_41E03952'),
                text('SCRIPT_NPC_119_F0B6A9D3'),
                text('SCRIPT_NPC_119_3BC24EE9'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                ::NPC_119_0001::
                local btn = me:dialog(npc, text('SCRIPT_NPC_119_13643029'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_119_0002::
                btn = me:dialog(npc, text('SCRIPT_NPC_119_C23A3A44'),
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_119_0001
                end
                q:step(14)
                me:dialog(npc, text('SCRIPT_NPC_119_95FB96FF'),
                    { prev = false, next = false })
            elseif sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_119_E0CA168C'), { prev = false, next = false })
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
