-- npc: 털보죄수
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_SILENCE)

        if q ~= nil then
            local param = q:param() or ""
            local solved = param:match("^%d+,%d+,(%d+)$")
            if solved == "1" then
                if me:mkitem("담배", 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_392_36080454'), { prev = false, next = false })
                    return
                end
                q:param("")
                local btn = me:dialog(npc, text('SCRIPT_NPC_392_484BCE36', id2npc(393):name()),
                    { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
        end

        if q == nil or q:param() == "" or not q:param():match("^%d+,%d+,0$") then
            local btn = me:dialog(npc, text('SCRIPT_NPC_392_29BF2864'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_392_59AFA0AE', id2npc(393):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_392_13E43395', id2npc(393):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            local a = math.random(1, 1000)
            local b = math.random(1, 1000)
            if q == nil then
                q = me:start_quest(quest.QUEST_SILENCE)
                if q == nil then
                    return
                end
            end
            if q then
                q:param(string.format("%d,%d,0", a, b))
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_392_8D337973', a, b),
                { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        local param = q:param() or ""
        local a, b = param:match("^(%d+),(%d+),0$")
        if a and b then
            a = tonumber(a)
            b = tonumber(b)
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_392_8D337973', a, b),
                { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
