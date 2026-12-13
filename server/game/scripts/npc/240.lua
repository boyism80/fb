-- npc: 보약의달인
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local quest_mother = me:quest(quest.QUEST_SICK_CHILD)
        local q = me:quest(quest.QUEST_SAMJEONSIN)

        if quest_mother == nil or quest_mother:step() ~= 1 then
            me:dialog(npc, text('SCRIPT_NPC_240_59238CA8'), { prev = false, next = false })
            return
        end

        if q == nil then
            local sel, lb = me:list(npc, text('SCRIPT_NPC_240_07E94D66'), { text('SCRIPT_NPC_240_703A81A0'), text('SCRIPT_NPC_240_B72344B8') },
                { prev = false })
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_240_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_240_753D79D1', id2item(10266):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_240_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_240_02ED251E', id2item(10266):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_240_0001
            end
            ::NPC_240_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_240_51F14AB0', text('MAP_NAME_927')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_240_0002
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_240_484C031C'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_SAMJEONSIN)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(36, text('SCRIPT_NPC_240_46A4387B'), 7, 1)
            return
        end

        if q:completed() then
            me:dialog(npc, '....', { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            local sel, lb = me:list(npc, text('SCRIPT_NPC_240_07E94D66'), { text('SCRIPT_NPC_240_703A81A0'), text('SCRIPT_NPC_240_B72344B8') },
                { prev = false })
            if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_240_0005::
            local btn = me:dialog(npc, text('SCRIPT_NPC_240_753D79D1', id2item(10266):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_240_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_240_02ED251E', id2item(10266):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_240_0005
            end
            ::NPC_240_0007::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_240_51F14AB0', text('MAP_NAME_927')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_240_0006
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_240_484C031C'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(1)
            me:push_achievement(36, text('SCRIPT_NPC_240_46A4387B'), 7, 1)
            return
        end

        if q:step() == 2 and me:has_items('삼전신보탕', 1) then
            me:dialog(npc, text('SCRIPT_NPC_240_553DB1EF', id2item(10266):name()), { prev = false, next = false })
            return
        end

        if q:step() == 1 or q:step() == 2 then
            local materials = { ['감초'] = 1, ['녹용'] = 1, ['국광'] = 1 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_240_19E61872'),
                    { prev = false, next = false })
                return
            end
            ::NPC_240_0009::
            local btn = me:dialog(npc, text('SCRIPT_NPC_240_0C608850', id2item(10266):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_240_4F70FC66'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = materials },
                { ['item'] = { ['삼전신보탕'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_240_19E61872'),
                    { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_240_9EA56727', id2item(10266):name()), { prev = false, next = false })
                return
            end
            if q:step() == 1 then
                q:step(2)
                me:push_achievement(36, text('SCRIPT_NPC_240_1477702E'), 7, 1)
            end
            return
        end

        me:dialog(npc, '....', { prev = false, next = false })
    end
}
