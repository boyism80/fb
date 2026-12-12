-- npc: 나무꾼
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if me:level() < 30 then
            me:dialog(npc, text('SCRIPT_NPC_180_9BC3BDE7'), { prev = false, next = false })
            return
        end

        local q = me:quest(quest.QUEST_NAMGUN)

        if q == nil then
            ::NPC_180_0001::
            local button = me:dialog(npc, text('SCRIPT_NPC_180_2B03D01E'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_180_0002::
            button = me:dialog(npc, text('SCRIPT_NPC_180_0ADAA8AA'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_180_0001
            end

            local selected, list_button = me:list(npc,
                '괜찮다면 내 도끼를 주겠소이다. 나는 마침 나무를 다 하고 쉬는 중이라, 필요가 없다오. 집에 도끼는 잔뜩 있고 말이오.', { '예, 빌려주세요.', '고맙지만 사양할께요.' },
                { prev = false })
            if list_button == DIALOG_RESULT.QUIT then
                return
            end

            if selected == 1 then
                if me:mkitem('쇠도끼', 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
                    return
                end

                local q = me:start_quest(quest.QUEST_NAMGUN)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                    return
                end
                me:push_achievement(28, text('SCRIPT_NPC_180_2F748B2C'), 7, 5)
                me:dialog(npc, text('SCRIPT_NPC_180_3FD666D6'), { prev = false, next = false })
            end
            return
        end

        if q:completed() then
            me:dialog(npc, 'zzZ...zzZ...', { prev = false, next = false })
            return
        end

        local selected, list_button = me:list(npc, text('SCRIPT_NPC_180_CE66EEA1'),
            { '다시 빌려주세요.', '필요없어요.' }, { prev = false })
        if list_button == DIALOG_RESULT.QUIT then
            return
        end
        if list_button == DIALOG_RESULT.PREV then
            return
        end
        if selected ~= 1 then
            return
        end

        local code = me:exchange({ ['money'] = 10000 },
            { ['item'] = { ['쇠도끼'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_180_CF013179'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_180_35C550E3'), { prev = false, next = false })
    end
}
