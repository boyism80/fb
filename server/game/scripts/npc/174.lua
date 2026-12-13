-- npc: 진백랑
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local diary_names = {
            '선장의일기1', '선장의일기2', '선장의일기3', '선장의일기4', '선장의일기5',
            '선장의일기6', '선장의일기7', '선장의일기8', '선장의일기9', '선장의일기겉표지',
        }
        local q = me:quest(quest.QUEST_LIGHTHOUSE)
        local btn

        if q == nil then
            ::NPC_174_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_174_8BE32213'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_174_30309A58'), { text('SCRIPT_NPC_174_37096927'), text('SCRIPT_NPC_174_ED494B6A') },
                { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            ::NPC_174_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_174_3DF28D1C'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_174_0004::
            btn = me:dialog(npc, text('SCRIPT_NPC_174_9C14B9E8'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_174_0003
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_174_6A881292'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_LIGHTHOUSE)
            if q == nil then
                return
            end
            q:step(1)
            me:push_achievement(32, text('SCRIPT_NPC_174_704534AE', id2npc(174):name()), 7, 1)
            return
        end

        if q:step() == 0 then
            ::NPC_174_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_174_8BE32213'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_174_30309A58'), { text('SCRIPT_NPC_174_37096927'), text('SCRIPT_NPC_174_ED494B6A') },
                { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            ::NPC_174_0011::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_174_3DF28D1C'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_174_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_174_9C14B9E8'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_174_0011
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_174_6A881292'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_LIGHTHOUSE)
            if q == nil then
                return
            end
            q:step(1)
            me:push_achievement(32, text('SCRIPT_NPC_174_704534AE', id2npc(174):name()), 7, 1)
            return
        end

        if q:completed() then
            me:dialog(npc, '......', { prev = false, next = false })
            return
        end

        do
            local give_table = {}
            for _, name in ipairs(diary_names) do
                give_table[name] = 1
            end
            if not me:has_items(give_table) then
                me:dialog(npc, text('SCRIPT_NPC_174_FA899302'), { prev = false, next = false })
                return
            end
            ::NPC_174_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_174_430E8F9E'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_174_0021::
            btn = me:dialog(npc, text('SCRIPT_NPC_174_EF84381F'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_174_0020
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_174_33D36CB8'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = give_table },
                { ['item'] = { ['선장의일기장'] = 1, ['등대빛의검'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_174_FA899302'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_168_14463891'), { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(32, text('SCRIPT_NPC_174_A0F190B9', id2item(107):name()), 6, 1)
            return
        end
    end
}
