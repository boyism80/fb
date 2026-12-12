-- npc: 말하기도우미
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)

        if q == nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_A49741AD', me:name()),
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
                "그리고 외치기라는 방법도\n있는데, 외치기는 [Shift]+[!]를\n 눌러 할 수 있답니다.\n\n레벨이 2가 넘어야 할 수 있으니 나중에 해보세요.",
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
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_687B9AD0'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_276_948B5404'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step >= 3 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_276_687B9AD0'),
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
                "제가 드린 도톨을 확인하시려면\n[i]를 눌러 아이템창을 열어보시면 된답니다.\n그리고 [e]키를 누른 뒤 도톨이 있는 알파벳을 쓰면 됩니다.\n\n아마 제가 드린 도톨이 a에 있을거에요.",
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
        local btn = me:dialog(npc, text('SCRIPT_NPC_276_687B9AD0'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_276_948B5404'), { prev = false, next = false })
    end
}
