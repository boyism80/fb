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
            local btn = me:dialog(npc, text('SCRIPT_NPC_110_3B148A70', me:name(), id2item(10185):name()),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_110_0010::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_110_DCB05CD5', text('MAP_NAME_976')),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_110_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_110_0011::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_110_88B006C4'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_110_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_110_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_110_1ADD3F4D'), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_110_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_110_741E2C79'), { text('SCRIPT_NPC_110_876EEF23'), text('SCRIPT_NPC_110_F029342A') }, { prev = false, wide = true })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                return
            end
            q:step(6)
            me:push_achievement(9, text('SCRIPT_NPC_110_96C2C521', id2npc(110):name()), 7, 1)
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
                me:dialog(npc, text('SCRIPT_NPC_110_F790317A', name2item(reward_name):name()),
                    { prev = false, next = false })
                return
            end
            q:step(7)
            me:push_achievement(9, text('SCRIPT_NPC_110_051EE2EC', text('MAP_NAME_976')), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_110_15DC33E4'), { prev = false, next = false })
            return
        end

        if q:step() >= 7 then
            me:dialog(npc, text('SCRIPT_NPC_110_3AFE9D1B', text('MAP_NAME_976')), { prev = false, next = false })
        end
    end
}
