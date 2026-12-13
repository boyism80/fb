-- npc: 사천족제사장
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_HOLYTREE = 5
local COOLDOWN_SEC = 86400

local HOLYTREE_ITEMS = {
    { name = '백현목', exp = 926000000 },
    { name = '자현목', exp = 1353000000 },
    { name = '노송의가지', exp = 1550000000 },
    { name = '천년묵은가지', exp = 2100000000 },
}

return {
    on_click = function(me, npc)
        if me:level() < 99 then
            me:dialog(npc, text('SCRIPT_NPC_209_E16FE09A'), { prev = false, next = false })
            return
        end

        local q = me:quest(quest.QUEST_HOLYTREE)
        if q == nil then
            q = me:start_quest(quest.QUEST_HOLYTREE)
            if q == nil then
                return
            end
        end

        local next_time = tonumber(q:param() or '') or 0
        local nt = now()

        if q:step() == 0 then
            if next_time > 0 and nt < next_time then
                me:dialog(npc, text('SCRIPT_NPC_209_EC286809', (next_time - nt)), { prev = false, next = false })
                return
            end
            ::NPC_209_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_209_DFBE9C49'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_209_0010::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_209_DC784825', id2item(20027):name(), id2item(20023):name(), id2item(20025):name(), id2item(20026):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_209_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_209_AC26087B'), { text('SCRIPT_NPC_209_69E6C7F9'), text('SCRIPT_NPC_209_FDC56B22') },
                { prev = false })
            if sel == nil then
                return
            end
            if sel == 2 then
                goto NPC_209_0001
            end
            if sel == 1 then
                q:step(1)
                me:dialog(npc, text('SCRIPT_NPC_209_A5F1D135'),
                    { prev = false, next = false })
            end
            return
        end

        if q:step() == 1 then
            ::NPC_209_0020::
            local options = {}
            for i, t in ipairs(HOLYTREE_ITEMS) do
                options[i] = text('SCRIPT_NPC_209_8AA4FD58', name2item(t.name):name())
            end
            local list2 = me:list(npc, text('SCRIPT_NPC_209_D067E57E'), options, { prev = false })
            if list2 == nil or list2 < 1 or list2 > #HOLYTREE_ITEMS then
                return
            end
            local item = HOLYTREE_ITEMS[list2]
            local confirm = me:list(npc, text('SCRIPT_NPC_209_7D3EAF7A', name2item(item.name):name()),
                { text('SCRIPT_NPC_209_1512BAC5'), text('SCRIPT_NPC_209_E5F2974E') }, { prev = false })
            if confirm == nil then
                return
            end
            if confirm ~= 1 then
                return
            end
            if me:group() ~= nil then
                me:dialog(npc, text('SCRIPT_NPC_209_123DBD1F'), { prev = false, next = false })
                return
            end

            local code = me:exchange({ ['item'] = { [item.name] = 1 } },
                { ['exp'] = item.exp }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_209_C0B8F0B6', name2item(item.name):name()), { prev = false, next = false })
                return
            end

            q:param(tostring(nt + COOLDOWN_SEC))
            q:progress(q:progress() + 1)
            q:step(0)
            local count = q:progress()
            me:push_achievement(ACHIEVEMENT_HOLYTREE, text('SCRIPT_NPC_209_C9926331', count), 7, count)
            me:dialog(npc, text('SCRIPT_NPC_209_7CD94066'),
                { prev = false, next = false })
        end
    end
}
