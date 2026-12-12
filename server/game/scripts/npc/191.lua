-- npc: 도태연
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_400 = 12
local REQUIRED_ITEMS = {
    ['도삭산코뿔소발톱'] = 1,
    ['도삭산코뿔소이빨'] = 1,
    ['도삭산코뿔소뿔'] = 1,
}
local REWARD_400 = '도삭산황금봉'

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOTAEYEON)

        if q == nil then
            ::NPC_191_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_191_15B7B63B'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_191_0010::
            btn = me:dialog(npc,
                '코뿔소의 이빨,발톱,뿔은 무기나 갑옷을 만드는데 정말 좋은 재료가 되지. 그중에서도 도삭산코뿔소는 내가 지금까지 본 것들중에서 제일이더군.\n\n그래서 요즘 도삭산코뿔소를 사냥하고 있는데 놈들이 워낙 사나워서 사냥이 매우 위험하다오.',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_191_0001
            end
            ::NPC_191_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_191_B3A14F79'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_191_0010
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_191_434B7C30'), { text('SCRIPT_NPC_191_E7301724'), text('SCRIPT_NPC_191_F25D191D') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                return
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_DOTAEYEON)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                    return
                end
            end
            q:step(1)
            me:push_achievement(ACHIEVEMENT_400, text('SCRIPT_NPC_191_EAF9EEB2'), 7, 1)
            me:dialog(npc,
                text('SCRIPT_NPC_191_E8EF9FDF'),
                { prev = false, next = false })
            return
        end

        local step = q:step()
        if q:completed() or step > 1 then
            me:dialog(npc, text('SCRIPT_NPC_191_2BAAC1D5'), { prev = false, next = false })
        end

        if step == 1 then
            ::NPC_191_0020::
            local btn = me:dialog(npc, text('SCRIPT_NPC_191_57AEF255'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if not me:has_items(REQUIRED_ITEMS) then
                me:dialog(npc, text('SCRIPT_NPC_191_711B3DBB'), { prev = false, next = false })
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_191_0CEC1806'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = REQUIRED_ITEMS },
                { ['item'] = { [REWARD_400] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_191_711B3DBB'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', REWARD_400),
                    { prev = false, next = false })
                return
            end
            me:push_achievement(ACHIEVEMENT_400, text('SCRIPT_NPC_191_422B6931'), 7, 1)
            q:step(2)
            btn = me:dialog(npc, text('SCRIPT_NPC_191_03F40174'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end
    end
}
