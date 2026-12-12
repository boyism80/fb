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
                me:dialog(npc, text('SCRIPT_NPC_188_91C1DA23'), { prev = false, next = false })
                return
            end
            q:step(8)
            me:dialog(npc,
                '그렇지, 이렇게 계속 만나는 것도 인연인데 그냥 보내긴 섭섭하구만, 이건 여기 특산품일세. 신비한 힘이 느껴지는 인형이지. 선물용으로 좋으려나? 허허... 그럼 난 함숨 자봐야겠네. 즐거운 여행 하시게나...',
                { prev = false, next = false })
            return
        end

        me:dialog(npc, '....', { prev = false, next = false })
    end
}
