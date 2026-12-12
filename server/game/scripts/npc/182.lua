-- npc: 마타
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local ACHIEVEMENT_GHOST = 29
        local q = me:quest(quest.QUEST_GHOST)

        if q == nil or q:step() ~= 2 then
            me:dialog(npc, text('SCRIPT_NPC_182_6C7B1BF0'), { prev = false, next = false })
            return
        end

        ::NPC_182_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_182_E464D674'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_182_0010::
        btn = me:dialog(npc, text('SCRIPT_NPC_182_84FDE5FF'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_182_0001
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if me:mkitem('귀신퇴치부적', 5) == nil then
            me:dialog(npc, text('SCRIPT_NPC_181_E974898D'), { prev = false, next = false })
            return
        end
        q:step(3)
        q:progress(0)
        me:push_achievement(ACHIEVEMENT_GHOST, text('SCRIPT_NPC_182_B04EB48C'), 7, 1)
    end
}
