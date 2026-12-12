-- npc: 좌선녀
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local ACHIEVEMENT_WATER = 18
        local MIN_LEVEL = 36
        local q = me:quest(quest.QUEST_WATER_RING)
        local btn, sel

        if me:level() < MIN_LEVEL then
            me:dialog(npc, text('SCRIPT_NPC_76_BB6BCB8F'), { prev = false, next = false })
            return
        end

        if q == nil then
            ::NPC_76_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_76_6B54C7C2', me:name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_76_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_76_97388DED'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_76_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_76_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_76_AA1EB853'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_76_0002
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_76_0004::
            sel = me:list(npc, text('SCRIPT_NPC_76_B2CC71DD'), { text('SCRIPT_NPC_76_5271B8AA'), text('SCRIPT_NPC_76_E9E52B14') })
            if sel == nil or sel ~= 1 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_76_0753A6A6'), { prev = false, next = false })
                end
                return
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_WATER_RING)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                    return
                end
            end
            q:step(1)
            me:push_achievement(ACHIEVEMENT_WATER, text('SCRIPT_NPC_76_844FF37A'), 7, 1)
            ::NPC_76_0005::
            btn = me:dialog(npc, me:name() .. '님 정말 감사합니다. 부탁드릴 재료는 [게등껍질][게집게][문어다리][해마꼬리]랍니다.',
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_76_F6D0D968'), { prev = false, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_76_0005
            end
            return
        end

        if q:completed() then
            return
        end

        local materials = { ['게등껍질'] = 1, ['게집게'] = 1, ['문어다리'] = 1, ['해마꼬리'] = 1 }
        if not me:has_items(materials) then
            me:dialog(npc, text('SCRIPT_NPC_76_4C0ECCBA'), { prev = false, next = false })
            return
        end

        ::NPC_76_0007::
        btn = me:dialog(npc, text('SCRIPT_NPC_76_8D9AE8A3'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = materials },
            { ['item'] = { ['인어반지'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_76_4C0ECCBA'), { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_76_8281397D'), { prev = false, next = false })
            return
        end
        q:complete()
        me:push_achievement(ACHIEVEMENT_WATER, text('SCRIPT_NPC_76_B5BA46E9'), 7, 1)
        btn = me:dialog(npc, text('SCRIPT_NPC_76_06A6D9EF'), { prev = false, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_76_0007
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_76_22A30E39'), { prev = false, next = false })
    end
}
