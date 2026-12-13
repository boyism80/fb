-- npc: 말하기도우미
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)

        if q == nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_46D2A0D5', me:name(), id2npc(276):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_6EBBE0BF'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_082C59E4'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_FF3B08DF'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_276_6D8D3573'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_D08886DE'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_BEGINNER_PATH)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                return
            end
            if q then
                q:step(1)
            end
            return
        end

        if q:completed() then
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_B492D128', id2npc(277):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_276_948B5404'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step >= 3 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_B492D128', id2npc(277):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_276_948B5404'), { prev = false, next = false })
            return
        end

        if step == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_3C585667'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem("도톨", 2) == nil then
                me:dialog(npc, text('SCRIPT_NPC_276_321DE0D0'), { prev = false, next = false })
                return
            end
            q:step(2)
            me:add_exp(100)
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_276_A93918A0'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_276_7C49BB87'),
                { prev = false, next = false })
            return
        end

        if me:has_items("도톨", 1) then
            me:dialog(npc, text('SCRIPT_NPC_276_7C49BB87'),
                { prev = false, next = false })
            return
        end

        q:step(3)
        me:add_exp(100)
        local btn = me:dialog(npc, text('SCRIPT_NPC_276_60E5EBF9'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_276_B492D128', id2npc(277):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_276_948B5404'), { prev = false, next = false })
    end
}
