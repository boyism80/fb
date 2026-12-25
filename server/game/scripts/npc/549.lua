-- npc: 만월늑대인간
local quest = require('lib.quest')
local REQUIRED_ITEMS = {
    { "해골왕의뼈", 1, id2item(20054):name() },
    { "유성지의보패", 1, id2item(20055):name() },
    { "철광석", 1, text('SCRIPT_NPC_549_A86A937A') },
    { "불의수정", 1, id2item(20053):name() },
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
                { text('SCRIPT_NPC_549_E085A967'), text('SCRIPT_NPC_549_10668F8D') }, { prev = false })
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
                { text('SCRIPT_NPC_549_D4155556') }, { prev = false })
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
                { text('SCRIPT_NPC_549_CF0168C0') }, { prev = false })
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
                { text('SCRIPT_NPC_549_FC8030EE') }, { prev = false })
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
                { text('SCRIPT_NPC_549_E4B1C717'), text('SCRIPT_NPC_549_99110A01') }, { prev = false })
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
                { text('SCRIPT_NPC_549_FE3D780F') }, { prev = false })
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
                text('SCRIPT_NPC_549_D8A1D77E'), { text('SCRIPT_NPC_549_0A78A91C') },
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
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_549_5C57E9B3', id2mob(1141):name(), id2mob(1129):name()),
                { text('SCRIPT_NPC_549_F4E8639E') }, { prev = false })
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
                { text('SCRIPT_NPC_549_41436CDC') }, { prev = false })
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
                text('SCRIPT_NPC_549_F56EEC80', id2mob(1141):name(), id2item(20054):name(), id2mob(1129):name(), id2item(20055):name(), id2item(20053):name()),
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
            local name, count, label = REQUIRED_ITEMS[i][1], REQUIRED_ITEMS[i][2], REQUIRED_ITEMS[i][3]
            if not me:has_items(name, count) then
                me:dialog(npc, text('SCRIPT_NPC_549_4C8D0F2E', label), { prev = false, next = false })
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
            local name, count, label = REQUIRED_ITEMS[i][1], REQUIRED_ITEMS[i][2], REQUIRED_ITEMS[i][3]
            if not me:rmitem(name, count, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_549_67757C51', label), { prev = false, next = false })
                return
            end
        end

        if q then
            q:completed()
        end
        local x, y = npc:position()
        me:dialog(npc, text('SCRIPT_NPC_549_3F8E1352'), { prev = false, next = false })
        npc:destroy()
        me:spawn_mob("만월늑대인간", x, y, { owned = false })
    end
}
