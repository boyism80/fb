-- npc: 말도
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)

        if q == nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_445_E87F0266', me:name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_445_8D2379EE'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_445_C1E35D7D'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_445_E9A95DE0'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            npc:chat(text('SCRIPT_NPC_445_E9A95DE0'))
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
            me:dialog(npc, text('SCRIPT_NPC_445_333FF3BA'),
                { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_445_C1E35D7D'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_445_E9A95DE0'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            npc:chat(text('SCRIPT_NPC_445_E9A95DE0'))
            return
        end

        if step == 2 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_445_59DC0BF0'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:add_exp(300)
            q:step(3)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_445_333FF3BA'), { prev = false, next = false })
    end
}
