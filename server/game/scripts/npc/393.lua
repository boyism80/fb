-- npc: 여자죄수
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_SILENCE)
        if q == nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_393_8E42FDA1'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        local param = q:param() or ""
        local a, b, solved = param:match("^(%d+),(%d+),(%d+)$")
        if not a or not b or solved ~= "0" then
            local btn = me:dialog(npc, text('SCRIPT_NPC_393_8E42FDA1'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        a = tonumber(a)
        b = tonumber(b)
        local expected = a + b

        local raw = me:input(npc, text('SCRIPT_NPC_393_338B96BA', id2npc(392):name()),
            { top = text('SCRIPT_NPC_393_9B3EB442'), bottom = text('SCRIPT_NPC_393_5BE593C8'), maxlen = 8, prev = false })
        if raw == DIALOG_RESULT.QUIT then
            return
        end
        if raw == nil or raw == "" then
            return
        end

        local answer = tonumber(raw)
        if answer == expected then
            q:param(string.format("%d,%d,1", a, b))
            local btn = me:dialog(npc, text('SCRIPT_NPC_393_0D19FD67', id2npc(392):name()),
                { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            local btn = me:dialog(npc, text('SCRIPT_NPC_393_9E6D3DF2'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
