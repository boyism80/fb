-- npc: 먹염
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local food_rewards = {
            ['바나나다발'] = { item = nil, item_count = 0, money = 500 },
            ['영양반찬'] = { item = nil, item_count = 0, money = 5000 },
            ['영양음료'] = { item = nil, item_count = 0, money = 5000 },
            ['영양통구이'] = { item = nil, item_count = 0, money = 0 },
            ['초보도시락'] = { item = '북천황변신시약', item_count = 1, money = 0 },
            ['기분전환반찬'] = { item = nil, item_count = 0, money = 0 },
            ['기분전환음료'] = { item = nil, item_count = 0, money = 30000 },
            ['기분전환통구이'] = { item = nil, item_count = 0, money = 30000 },
            ['활력충전통구이'] = { item = nil, item_count = 0, money = 50000 },
            ['활력충전반찬'] = { item = nil, item_count = 0, money = 0 },
            ['활력충전음료'] = { item = nil, item_count = 0, money = 50000 },
            ['궁극의도시락'] = { item = '양첨목봉', item_count = 1, money = 0 },
            ['생장촉진통구이'] = { item = '청의태자변신시약', item_count = 1, money = 0 },
            ['생장촉진반찬'] = { item = nil, item_count = 0, money = 0 },
            ['생장촉진음료'] = { item = nil, item_count = 0, money = 0 },
            ['전설의도시락'] = { item = '흑형도', item_count = 1, money = 0 },
            ['생명보존통구이'] = { item = '토깽이변신시약', item_count = 2, money = 0 },
            ['생명보존반찬'] = { item = nil, item_count = 0, money = 0 },
            ['생명보존음료'] = { item = nil, item_count = 0, money = 0 },
            ['환상의도시락'] = { item = '천풍선', item_count = 1, money = 0 },
            ['1차도시락'] = { item = '암흑왕변신시약', item_count = 1, money = 0 },
            ['2차도시락'] = { item = '진명삼지창', item_count = 1, money = 0 },
            ['3차도시락'] = { item = '칠교칠선', item_count = 1, money = 0 },
            ['4차도시락'] = { item = '금마반지', item_count = 2, money = 0 },
            ['비장의도시락'] = { item = '이가닌자의검', item_count = 1, money = 0 },
        }

        local q = me:quest(quest.QUEST_MEOKYEOM)
        local btn

        if q == nil then
            ::NPC_168_0001::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_168_B35DDDDD'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_168_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_168_810EC48B'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_168_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_168_1E299119'),
                { text('SCRIPT_NPC_168_FF90389E'), text('SCRIPT_NPC_168_1BF51D9D') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel == 2 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_168_CAAEB8B1'), { prev = false, next = false })
                end
                return
            end
            if sel ~= 1 then
                return
            end
            if not me:start_quest(quest.QUEST_MEOKYEOM) then
                return
            end
            q = me:quest(quest.QUEST_MEOKYEOM)
            q:step(1)
            ::NPC_168_0020::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_168_54342113'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_168_0021::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_168_A9E0B68A'),
                { prev = true, next = false, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_168_0020
            end
            return
        end

        if q:step() == 0 then
            ::NPC_168_0030::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_168_B35DDDDD'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_168_0031::
            btn = me:dialog(npc, text('SCRIPT_NPC_168_810EC48B'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_168_0030
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_168_1E299119'),
                { text('SCRIPT_NPC_168_FF90389E'), text('SCRIPT_NPC_168_1BF51D9D') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel == 2 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_168_CAAEB8B1'), { prev = false, next = false })
                end
                return
            end
            if sel ~= 1 then
                return
            end
            if not me:start_quest(quest.QUEST_MEOKYEOM) then
                return
            end
            q = me:quest(quest.QUEST_MEOKYEOM)
            q:step(1)
            ::NPC_168_0040::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_168_54342113'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_168_0041::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_168_A9E0B68A'),
                { prev = true, next = false, wide = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_168_0040
            end
            return
        end

        ::NPC_168_0050::
        local sel = me:list(npc, text('SCRIPT_NPC_168_981CA995'), { text('SCRIPT_NPC_168_FAEBE741'), text('SCRIPT_NPC_168_2BA93EE9') })
        if sel == nil then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_168_27B31A97'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end

        ::NPC_168_0051::
        btn = me:dialog(npc, text('SCRIPT_NPC_168_E32D4117'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_168_0050
        end
        local food_name = me:input(npc, text('SCRIPT_NPC_168_328DD39E'),
            { top = text('SCRIPT_NPC_168_2781968A'), bottom = text('SCRIPT_LIB_NPC_D6951045'), maxlen = 25, prev = true })
        if food_name == DIALOG_RESULT.QUIT then
            return
        end
        if food_name == DIALOG_RESULT.PREV then
            goto NPC_168_0051
        end
        if type(food_name) ~= 'string' or food_name == '' then
            return
        end

        local food = name2item(food_name, { locale = locale() })
        local row = nil
        for name, reward in pairs(food_rewards) do
            if food ~= nil and food:named(name) then
                row = reward
            end
        end
        if row == nil then
            me:dialog(npc, text('SCRIPT_NPC_168_1CE0DE11', food_name),
                { prev = false, next = false })
            return
        end

        local has_reward_item = (row.item ~= nil and row.item_count > 0)
        local has_reward_money = (row.money ~= nil and row.money > 0)

        if not has_reward_item and not has_reward_money then
            if not me:rmitem(food, 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_168_1CE0DE11', food_name),
                    { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_168_67E4C93F'), { prev = false, next = false })
            return
        end

        local reward = {}
        if has_reward_item then
            reward['item'] = { [row.item] = row.item_count }
        end
        if has_reward_money then
            reward['money'] = row.money
        end

        local code = me:exchange({ ['item'] = { [food] = 1 } },
            reward
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_168_1CE0DE11', food_name),
                { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_168_14463891'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_168_67E4C93F'), { prev = false, next = false })
    end
}
