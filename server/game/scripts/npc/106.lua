-- npc: 황만령
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_500 = 13
local REQUIRED_ITEMS = {
    ['도삭산살쾡이가죽'] = 300,
    ['도삭산악어비늘'] = 200,
}
local REWARD_500 = '수정의귀걸이'

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOTAEYEON)
        if q == nil then
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_106_74867891'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 2 then
            ::NPC_106_0001::
            local btn = me:dialog(npc, me:name() .. '씨 아닌가, 400층의 아들이 코뿔소의 뿔등을 얻었다고 굉장히 좋아하더구만.',
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_106_0002::
            btn = me:dialog(npc,
                '그런데 이 근처에 갑자기 사나운 동물들이 늘어나고 있어. 내 손녀는 자꾸 나가 놀겠다고 조르는데..\n\n얼마전부터 살쾡이와 악어가 늘어나기 시작해서 이제는 아예 집으로 들어오기도 할 정도란 말이지.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_106_0001
            end
            ::NPC_106_0003::
            btn = me:dialog(npc,
                '어른들도 함부로 대들지 못하는터라 다들 집에서 꼼짝못하고 있다우\n\n원래 도삭산 동물들은 온순해서 사람에게 해를 끼치는건 생각도 못했는데 왜 갑자기 이러는 건지..',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_106_0002
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_106_C1CDEAF8'),
                { '그러죠. 제가 처리하겠습니다!!', '저보다 나은 적임자가 분명 있을겁니다.' }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_106_D09FCF95'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q:step(3)
            me:push_achievement(ACHIEVEMENT_500, text('SCRIPT_NPC_106_CAF0214D'), 7, 1)
            ::NPC_106_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_106_F6B1AA21'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_106_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_106_09C3B4E2'),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_106_0005
            end
            return
        end

        if step == 3 then
            if not me:has_items(REQUIRED_ITEMS) then
                me:dialog(npc, text('SCRIPT_NPC_106_E5EF7F26'),
                    { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_106_ABD9AC5C'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = REQUIRED_ITEMS },
                { ['item'] = { [REWARD_500] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_106_E5EF7F26'),
                    { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', REWARD_500),
                    { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(ACHIEVEMENT_500, text('SCRIPT_NPC_106_29FDF114'), 7, 1)
            btn = me:dialog(npc, text('SCRIPT_NPC_106_31383587'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_106_74686C99'), { prev = false, next = false })
    end
}
