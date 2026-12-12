-- npc: 주막행자
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_SAILOR)
        local btn

        if q ~= nil and q:step() == 4 then
            ::NPC_105_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_105_47A34103'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_105_55E85F5D'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(5)
            return
        end

        if q ~= nil then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end

        ::NPC_105_0001::
        btn = me:dialog(npc,
            '환상의 섬에 가 본적이 있는가? 요즘 다들 한번 가 보자고 난리던데, 다녀온 사람들은 여행하기 딱 좋은 곳이라고 하더군.\n\n특히 전망대에서 내려다보는 풍경이 좋다고 하더구만!',
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_105_0002::
        btn = me:dialog(npc, text('SCRIPT_NPC_105_A1273474'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_105_0001
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_105_BF336AB4'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        q = me:start_quest(quest.QUEST_SAILOR)
        if q == nil then
            return
        end
        q:step(1)
    end
}
