-- npc: 장안성백성
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        if me:level() < 50 then
            return
        end

        local q = me:quest(quest.QUEST_JINHWANG)

        if q == nil then
            ::NPC_539_0000::
            local button = me:dialog(npc,
                text('SCRIPT_NPC_539_D0373136'),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_539_0001::
            button = me:dialog(npc, text('SCRIPT_NPC_539_B9A65A6E'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_539_0000
            end

            ::NPC_539_0002::
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_539_50E117C1'), {
                text('SCRIPT_NPC_539_22961C25'),
                text('SCRIPT_NPC_539_4DAA9997'),
            }, { prev = true })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if list_btn == DIALOG_RESULT.PREV then
                goto NPC_539_0001
            end
            if sel == nil or sel ~= 1 then
                return
            end

            q = me:start_quest(quest.QUEST_JINHWANG)
            if q == nil then
                return
            end
            q:step(1)
            me:push_achievement(511, text('SCRIPT_NPC_539_CC0A51F1', id2npc(541):name()), 7, 20)

            me:dialog(npc, text('SCRIPT_NPC_539_FE654F4D', id2npc(541):name()), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_539_6B83D77D'), { prev = false, next = false })
            return
        end

        local step = q:step()

        if step >= 1 and step <= 3 then
            me:dialog(npc, text('SCRIPT_NPC_539_FE654F4D', id2npc(541):name()), { prev = false, next = false })
            return
        end

        if step == 4 then
            ::NPC_539_0004::
            local button = me:dialog(npc, text('SCRIPT_NPC_539_DF56ADC8', id2item(12417):name(), id2item(12418):name()),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_539_0005::
            button = me:dialog(npc, text('SCRIPT_NPC_539_D6B3B8AF', id2item(12418):name(), text('MAP_NAME_862')),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_539_0004
            end

            ::NPC_539_0006::
            button = me:dialog(npc, text('SCRIPT_NPC_539_3F3CA892', id2item(12417):name()), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_539_0005
            end

            q:step(5)
            return
        end

        if step == 5 then
            me:dialog(npc, text('SCRIPT_NPC_539_3F3CA892', id2item(12417):name()), { prev = false, next = false })
            return
        end

        if step == 10 then
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_539_0A1F8473'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:push_achievement(511, text('SCRIPT_NPC_539_760DFC74'), 7, 20)
            q:complete()
            return
        end
    end
}
