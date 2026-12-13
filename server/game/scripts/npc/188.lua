-- npc: 고균도선착행자
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_SAILOR)

        if q ~= nil and q:step() == 3 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_188_E21DD921'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(4)
            return
        end

        if q ~= nil and q:step() == 7 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_188_D7EF3B11'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem('정령인형', 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_188_73BF16CB', id2item(2119):name()), { prev = false, next = false })
                return
            end
            q:step(8)
            me:dialog(npc,
                text('SCRIPT_NPC_188_EDE91F41'),
                { prev = false, next = false })
            return
        end

        me:dialog(npc, '....', { prev = false, next = false })
    end
}
