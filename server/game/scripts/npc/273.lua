-- npc: 마타제자
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_PAMASPIRI)
        if q == nil then
            ::NPC_273_0001::
            local sel, btn = me:list(npc, text('SCRIPT_NPC_273_9EE3283D'),
                { "무슨 잃어버린 물건이라도 있습니까?", "난 가던 길이나 가야지..." }, { prev = false })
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
            button = me:dialog(npc, text('SCRIPT_NPC_273_111D023A'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_273_0010
            end

            ::NPC_273_0012::
            sel, btn = me:list(npc, text('SCRIPT_NPC_273_856EFCE0'),
                { "저도 찾는 것을 돕겠습니다.", "그러게 평소에 조심하셨어야죠. 전 이만..." }, { prev = false })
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
            me:dialog(npc, text('SCRIPT_NPC_273_69076F9A', me:name()),
                { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 4 then
            if not me:has_items("파마의피리", 1) then
                me:dialog(npc, text('SCRIPT_NPC_273_BE6D4316'), { prev = false, next = false })
                return
            end

            ::NPC_273_0030::
            local button = me:dialog(npc, text('SCRIPT_NPC_273_7E6B5E4C'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_273_0031::
            button = me:dialog(npc, text('SCRIPT_NPC_273_D34188BC'), { prev = false, next = true })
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
                me:dialog(npc, text('SCRIPT_NPC_273_067AE695'), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_235_E44C598C'), { prev = false, next = false })
                return
            end

            q:complete()
            me:push_achievement(48, text('SCRIPT_NPC_273_B336E2E1'), 7, 1)

            me:dialog(npc, text('SCRIPT_NPC_273_03AB17B1'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_273_43F083AA'), { prev = false, next = false })
    end
}
