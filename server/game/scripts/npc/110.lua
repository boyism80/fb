-- npc: 도주영
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAEYOUNG_HERB)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_110_8474F7E1'), { prev = false, next = false })
            return
        end

        if q:step() < 5 then
            me:dialog(npc, text('SCRIPT_NPC_110_8474F7E1'), { prev = false, next = false })
            return
        end

        if q:step() == 5 then
            ::NPC_110_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_110_BE7F928B', me:name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_110_0010::
            btn = me:dialog(npc,
                '이곳 도삭산은 외로운 곳이랍니다. 사람들도 그리 많이 오가지 않고.. 그래서 저는 400층까지의 길을 만리향 꽃으로 가득찬 길로 만들겠다는 생각을 하게 되었죠.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_110_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_110_0011::
            btn = me:dialog(npc,
                '하지만 얼마전에 정성들여 모으던 만리향 씨앗들을 해파리 괴물들에게 빼앗기고 말았어요.\n\n그래서 말인데 제 부탁을 좀 들어주세요. 해파리 괴물들에게 제 만리향 씨앗을 빼앗아 400층까지 가는길 곳곳에 심어 주시면 됩니다.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_110_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_110_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_110_1ADD3F4D'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_110_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_110_741E2C79'), { text('SCRIPT_NPC_110_876EEF23'), text('SCRIPT_NPC_110_F029342A') }, { prev = false })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                return
            end
            q:step(6)
            me:push_achievement(9, text('SCRIPT_NPC_110_D835F480'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_110_A5FBBA9A'), { prev = false, next = false })
            return
        end

        if q:step() == 6 then
            local progress = q:progress()
            if progress < 10 then
                me:dialog(npc, text('SCRIPT_NPC_110_C612DBF1'), { prev = false, next = false })
                return
            end

            local reward_name = '동인각'
            local reward_count = 5
            if progress >= 1000 then
                reward_name = '적막의목걸이'
                reward_count = 1
            elseif progress >= 100 then
                reward_name = '은인각'
                reward_count = 1
            end

            if me:mkitem(reward_name, reward_count) == nil then
                me:dialog(npc, text('SCRIPT_NPC_110_F790317A', reward_name),
                    { prev = false, next = false })
                return
            end
            q:step(7)
            me:push_achievement(9, text('SCRIPT_NPC_110_7A7D6A98'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_110_15DC33E4'), { prev = false, next = false })
            return
        end

        if q:step() >= 7 then
            me:dialog(npc, text('SCRIPT_NPC_110_78900C38'), { prev = false, next = false })
        end
    end
}
