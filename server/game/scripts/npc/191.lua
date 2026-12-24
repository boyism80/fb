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
            local btn = me:dialog(npc, text('SCRIPT_NPC_191_15B7B63B'), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_191_0010::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_191_3A74D708', id2mob(430):name()),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_191_0001
            end
            ::NPC_191_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_191_B3A14F79'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_191_0010
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_191_434B7C30'), { text('SCRIPT_NPC_191_E7301724'), text('SCRIPT_NPC_191_F25D191D') }, { prev = false, wide = true })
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
            me:push_achievement(ACHIEVEMENT_400, text('SCRIPT_NPC_191_96C2C521', id2npc(191):name()), 7, 1)
            me:dialog(npc,
                text('SCRIPT_NPC_191_E8EF9FDF'),
                { prev = false, next = false })
            return
        end

        local step = q:step()
        if q:completed() or step > 1 then
            if me:dialog(npc, text('SCRIPT_NPC_191_2BAAC1D5'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end
        end

        if step == 1 then
            ::NPC_191_0020::
            local btn = me:dialog(npc, text('SCRIPT_NPC_191_15FA1CF9', id2mob(430):name()), { prev = false, next = true })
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
                me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', name2item(REWARD_400):name()),
                    { prev = false, next = false })
                return
            end
            me:push_achievement(ACHIEVEMENT_400, text('SCRIPT_NPC_191_FB0E7A03', text('MAP_NAME_976')), 7, 1)
            q:step(2)
            btn = me:dialog(npc, text('SCRIPT_NPC_191_40874342', text('MAP_NAME_976')), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end
    end
}
