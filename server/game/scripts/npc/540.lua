-- npc: 장안성백성2
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JINHWANG)
        if q == nil or q:step() ~= 5 then
            me:dialog(npc, text('SCRIPT_NPC_540_91D4426D'), { prev = false, next = false })
            return
        end

        ::NPC_540_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_540_89D8D1C0'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_540_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_540_2E87DE43'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_540_0000
        end

        ::NPC_540_0002::
        button = me:dialog(npc, text('SCRIPT_NPC_540_826F9873'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_540_0001
        end

        me:push_achievement(511, text('SCRIPT_NPC_540_2B1F2701'), 7, 20)
        q:step(6)
    end
}
