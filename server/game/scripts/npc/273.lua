-- npc: 마타제자
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_PAMASPIRI)
        if q == nil then
            ::NPC_273_0001::
            local sel, btn = me:list(npc, text('SCRIPT_NPC_273_9EE3283D'),
                { text('SCRIPT_NPC_273_2F663D5C'), text('SCRIPT_NPC_273_00E62162') }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel == 2 then
                return
            end

            ::NPC_273_0010::
            local button = me:dialog(npc, text('SCRIPT_NPC_273_9631C2D2'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_273_0001
            end

            ::NPC_273_0011::
            button = me:dialog(npc, text('SCRIPT_NPC_273_8CCE8140', id2item(20209):name()),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_273_0010
            end

            ::NPC_273_0012::
            sel, btn = me:list(npc, text('SCRIPT_NPC_273_856EFCE0'),
                { text('SCRIPT_NPC_273_062A37DB'), text('SCRIPT_NPC_273_E6231313') }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_273_0011
            end
            if sel == nil or sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_273_3271F2F1'), { prev = false, next = false })
                return
            end

            q = me:start_quest(quest.QUEST_PAMASPIRI)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                return
            end
            if q then
                q:step(1)
            end
            me:push_achievement(48, text('SCRIPT_NPC_273_B63135E1'), 7, 1)

            ::NPC_273_0020::
            button = me:dialog(npc, text('SCRIPT_NPC_273_F2602EF9'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_273_0021::
            button = me:dialog(npc,
                text('SCRIPT_NPC_273_D8A9DF95'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_273_0020
            end

            ::NPC_273_0022::
            me:dialog(npc, text('SCRIPT_NPC_273_14BAC4BC'),
                { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_273_17671FFC', me:name(), id2item(20209):name()),
                { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 4 then
            if not me:has_items("파마의피리", 1) then
                me:dialog(npc, text('SCRIPT_NPC_273_3327B823', id2item(20209):name(), id2item(2143):name()), { prev = false, next = false })
                return
            end

            ::NPC_273_0030::
            local button = me:dialog(npc, text('SCRIPT_NPC_273_B25B8E79', id2item(20209):name()), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_273_0031::
            button = me:dialog(npc, text('SCRIPT_NPC_273_19162417', id2item(2143):name()), { prev = false, next = true })
            if button == DIALOG_RESULT.PREV then
                goto NPC_273_0030
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end

            local code = me:exchange({ ['item'] = { ["파마의피리"] = 1 } },
                { ['item'] = { ["마반경"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_273_8852CFC2', id2item(20209):name()), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_235_E44C598C'), { prev = false, next = false })
                return
            end

            q:complete()
            me:push_achievement(48, text('SCRIPT_NPC_273_B336E2E1'), 7, 1)

            me:dialog(npc, text('SCRIPT_NPC_273_E27F3310', id2item(20209):name()), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_273_974D9E2D', id2item(20209):name()), { prev = false, next = false })
    end
}
