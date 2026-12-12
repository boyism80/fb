-- npc: 산소소탕대장
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local ACHIEVEMENT_OXYGEN = 4
        local MIN_LEVEL = 50

        local tiers = {
            { item = '연청산소의뿔', count = 50, money = 3000, next_name = '백산소', next_count = 50, next_legend = '백산소의 뿔을 50개 모아가자.' },
            { item = '백산소의뿔', count = 50, money = 5000, next_name = '황산소', next_count = 30, next_legend = '황산소의 뿔을 30개 모아가자.' },
            { item = '황산소의뿔', count = 30, money = 10000, next_name = '청산소괴', next_count = 30, next_legend = '청산소괴의 뿔을 30개 모아가자.' },
            { item = '청산소괴의뿔', count = 30, money = 15000, next_name = '적산소괴', next_count = 30, next_legend = '적산소괴의 뿔을 30개 모아가자.' },
            { item = '적산소괴의뿔', count = 30, money = 20000, next_name = '녹산소괴', next_count = 30, next_legend = '녹산소괴의 뿔을 30개 모아가자.' },
        }

        local q = me:quest(quest.QUEST_OXYGEN)
        local btn, sel

        if q == nil then
            ::NPC_211_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_211_D4CF8D7A'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_211_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_211_E141A649'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_211_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_211_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_211_4FC3CBE1'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_211_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_211_0012::
            sel, btn = me:list(npc, text('SCRIPT_NPC_211_C4ACDC49'),
                { '좋습니다! 제 힘이 도움이 된다면 기꺼이..', '죄송하지만 갈길이 멀답니다. 이만.' }, { prev = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_211_0011
            end
            if sel == nil or sel ~= 1 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_211_96A76FB8'), { prev = false, next = false })
                end
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_211_F0F1CD6B'), { prev = false, next = true })
            if me:level() < MIN_LEVEL then
                me:dialog(npc, text('SCRIPT_NPC_211_A83B4988'), { prev = false, next = false })
                return
            end
            ::NPC_211_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_211_7C495E54'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_211_0021::
            btn = me:dialog(npc, text('SCRIPT_NPC_211_0F659464'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_211_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_OXYGEN)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(ACHIEVEMENT_OXYGEN, text('SCRIPT_NPC_211_86223736'), 7, 1)
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_211_D4CF8D7A'), { prev = false, next = false })
            return
        end

        local step = q:step()

        if step >= 1 and step <= 5 then
            local t = tiers[step]
            local code = me:exchange({ ['item'] = { [t.item] = t.count } },
                { ['money'] = t.money }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_211_BACF3816', t.item, t.count),
                    { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_211_769ACB61'), { prev = false, next = false })
                return
            end
            q:step(step + 1)
            me:push_achievement(ACHIEVEMENT_OXYGEN, t.next_legend, 7, 1)
            btn = me:dialog(npc,
                text('SCRIPT_NPC_211_E7F6E6CB', t.next_name, t.next_name, t.next_count), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_211_5B5CE871'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if step == 6 then
            if not me:has_items('녹산소괴의뿔', 30) then
                me:dialog(npc, text('SCRIPT_NPC_211_C07F448A'), { prev = false, next = false })
                return
            end
            ::NPC_211_0030::
            btn = me:dialog(npc, text('SCRIPT_NPC_211_4037AA3A'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_211_0031::
            btn = me:dialog(npc, text('SCRIPT_NPC_211_8873A3C2'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_211_0030
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_211_0032::
            sel = me:list(npc, text('SCRIPT_NPC_211_9DFD7E39'), { text('SCRIPT_NPC_211_91CB9ACE'), text('SCRIPT_NPC_211_3518C6DD') }, { prev = false })
            if sel == nil or sel ~= 1 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_211_7266CCCB'), { prev = false, next = false })
                end
                return
            end
            local code2 = me:exchange({ ['item'] = { ['녹산소괴의뿔'] = 30 } },
                { ['money'] = 30000 }
            )
            if code2 == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_211_C07F448A'), { prev = false, next = false })
                return
            elseif code2 == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_211_769ACB61'), { prev = false, next = false })
                return
            end
            q:step(7)
            me:push_achievement(ACHIEVEMENT_OXYGEN, text('SCRIPT_NPC_211_47FDF6C6'), 7, 1)
            me:dialog(npc,
                text('SCRIPT_NPC_211_10FD399F'),
                { prev = false, next = false })
            return
        end

        if step == 7 then
            if not me:has_items('산소괴왕의뿔', 1) then
                me:dialog(npc, text('SCRIPT_NPC_211_16B2CE0C'), { prev = false, next = false })
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_211_F8FE7A09'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code3 = me:exchange({ ['item'] = { ['산소괴왕의뿔'] = 1 } },
                { ['item'] = { ['흑영패도'] = 1 } }
            )
            if code3 == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_211_80857323'), { prev = false, next = false })
                return
            elseif code3 == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_211_6E4645EC'), { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(ACHIEVEMENT_OXYGEN, text('SCRIPT_NPC_211_1F3626D0'), 7, 1)
            btn = me:dialog(npc, text('SCRIPT_NPC_211_0ECBB37B'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_211_76C73EFA'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end
    end
}
