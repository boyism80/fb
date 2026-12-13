-- npc: 서천좌상
local quest = require('lib.quest')
local rewards = {
    [1] = { threshold = 10, items = { { name = '국내성비서', count = 5 }, { name = '장안성비서', count = 5 } } },
    [2] = { threshold = 50, items = { { name = '토깽이변신시약', count = 1 } } },
    [3] = { threshold = 100, items = { { name = '청의태자변신시약', count = 1 } } },
    [4] = { threshold = 1000, items = { { name = '회호박결정', count = 1 } } },
    [5] = { threshold = 10000, items = { { name = '천풍선', count = 1 } } },
}

local function seocheon_give_tier_reward(me, step)
    local tier = rewards[step]
    if tier == nil or tier.items == nil then
        return nil
    end
    local items_table = {}
    for _, it in ipairs(tier.items) do
        items_table[it.name] = it.count
    end
    return me:mkitem(items_table) ~= nil
end

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_GREATWALL)

        if q == nil then
            ::NPC_215_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_215_E96FEB9C'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_215_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_215_A64350B2'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_215_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_215_3BC77452'),
                { text('SCRIPT_NPC_215_149A7326'), text('SCRIPT_NPC_215_F029342A') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_GREATWALL)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(21, text('SCRIPT_NPC_215_04C90F89'), 7, 1)
            me:dialog(npc,
                text('SCRIPT_NPC_215_E0632BA0', text('MAP_NAME_22')),
                { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            ::NPC_215_0020::
            local btn = me:dialog(npc, text('SCRIPT_NPC_215_E96FEB9C'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_215_0021::
            btn = me:dialog(npc, text('SCRIPT_NPC_215_A64350B2'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_215_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_215_3BC77452'),
                { text('SCRIPT_NPC_215_149A7326'), text('SCRIPT_NPC_215_F029342A') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            q:step(1)
            me:push_achievement(21, text('SCRIPT_NPC_215_04C90F89'), 7, 1)
            me:dialog(npc,
                text('SCRIPT_NPC_215_E0632BA0', text('MAP_NAME_22')),
                { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_215_0992A1DB'),
                { prev = false, next = false })
            return
        end

        local step = q:step()
        local progress = q:progress()
        local tier = rewards[step]
        if tier == nil then
            q:complete()
            me:push_achievement(21, text('SCRIPT_NPC_215_AD52313F'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_215_0992A1DB'),
                { prev = false, next = false })
            return
        end

        if progress < tier.threshold then
            me:dialog(npc, text('SCRIPT_NPC_215_4A247E44'), { prev = false, next = false })
            return
        end
        if seocheon_give_tier_reward(me, step) == nil then
            me:dialog(npc, text('SCRIPT_NPC_215_78075790'), { prev = false, next = false })
            return
        end

        local next_step = step + 1
        q:step(next_step)
        if rewards[next_step] == nil then
            q:complete()
            me:push_achievement(21, text('SCRIPT_NPC_215_AD52313F'), 7, 1)
        end
        me:dialog(npc, text('SCRIPT_NPC_215_61FC62C4'), { prev = false, next = false })
    end
}
