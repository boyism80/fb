-- npc: 만월늑대인간
local quest = require('lib.quest')
local REQUIRED_ITEMS = {
    { "해골왕의뼈", 1 },
    { "유성지의보패", 1 },
    { "철광석", 1 },
    { "불의수정", 1 },
}

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_WOLF_CURSE)
        if q and q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_549_6DF5B6C2'), { prev = false, next = false })
            return
        end
        local step = (q and q:step()) or 0

        if step == 0 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_7CB89F51'), { text('SCRIPT_NPC_549_65CAC388') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                q = me:start_quest(quest.QUEST_WOLF_CURSE)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                    return
                end
                if q then
                    q:step(1)
                end
            end
            return
        end

        if step == 1 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_8DED0728'),
                { "올라오는 길에 살펴보니,", "다른 비슷한 늑대인간이 있던데요." }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(2)
            end
            return
        end

        if step == 2 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_F4FA8ECE'),
                { "당신은 어떻게 저와 얘기를 나눌 수 있죠?" }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(3)
            end
            return
        end

        if step == 3 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_6052BD26'),
                { "그런 일이..." }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(4)
            end
            return
        end

        if step == 4 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_95C9902D'),
                { "저런, 안타까운 일이로군요." }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(5)
            end
            return
        end

        if step == 5 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_4B9DF026'),
                { "음의기운... 양의기운...", "어려운 말이로군요." }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(6)
            end
            return
        end

        if step == 6 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_2B1C8ADA'),
                { "그런 불행한 일이..." }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(7)
            end
            return
        end

        if step == 7 then
            local sel, list_btn = me:list(npc,
                "그런데... 최근들어 저주받은 자, 망령된 자들이 저주의 기운을 더욱 강화 시키고 있다네. 조금이나마 저주가 덜어진다면 바랄게 없겠지.", { "제가 도와드릴 일이라도?" },
                { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(8)
            end
            return
        end

        if step == 8 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_A2177AF6'),
                { "신궁에서 보았던 자 들이로군요..." }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(9)
            end
            return
        end

        if step == 9 then
            local sel, list_btn = me:list(npc,
                text('SCRIPT_NPC_549_B3353E23'),
                { "알겠습니다. 무엇을 가져오면 될까요?" }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(10)
            end
            return
        end

        if step == 10 then
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_549_5E31AF37'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if q then
                q:step(11)
            end
            return
        end

        for i = 1, #REQUIRED_ITEMS do
            local name, count = REQUIRED_ITEMS[i][1], REQUIRED_ITEMS[i][2]
            if not me:has_items(name, count) then
                me:dialog(npc, text('SCRIPT_NPC_549_4C8D0F2E', name), { prev = false, next = false })
                return
            end
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_50345583'), { text('SCRIPT_NPC_549_060FB310') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel ~= 1 then
            return
        end

        for i = 1, #REQUIRED_ITEMS do
            local name, count = REQUIRED_ITEMS[i][1], REQUIRED_ITEMS[i][2]
            if not me:rmitem(name, count, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_549_67757C51', name), { prev = false, next = false })
                return
            end
        end

        if q then
            q:completed()
        end
        local x, y = npc:position()
        me:dialog(npc, text('SCRIPT_NPC_549_3F8E1352'), { prev = false, next = false })
        npc:destroy()
        me:spawn_mob("만월늑대인간", x, y, false)
    end
}
