-- npc: 남문행자

local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_SAILOR)
        local btn

        if q ~= nil and q:step() == 5 then
            ::NPC_135_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_135_8C954616'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_135_0004::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_135_33AAA354'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_135_0003
            end
            q:step(6)
            return
        end

        if q == nil or q:step() ~= 1 then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end

        ::NPC_135_0001::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_135_66735829'),
            { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_135_0002::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_135_826D4987'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_135_0001
        end

        q:step(2)
    end
}
