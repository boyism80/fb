-- npc: 선착행자
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_SAILOR)
        local btn

        if q ~= nil and q:step() == 6 then
            ::NPC_136_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_136_CF494C53'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_136_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_136_D6F1D79D'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_136_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(7)
            return
        end

        if q == nil or q:step() ~= 2 then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end

        ::NPC_136_0020::
        btn = me:dialog(npc, text('SCRIPT_NPC_136_839FE38E'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_136_0021::
        btn = me:dialog(npc, text('SCRIPT_NPC_136_55C1833A'), { prev = false, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_136_0020
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        q:step(3)
    end
}
