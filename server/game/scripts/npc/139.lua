-- npc: 천금장인
local enum = require('lib.enum')

local DRAGON_LOW_LINES = {
    { type_name = id2mob(1111):name(), check_items = { '용마제일검', '용마제이검', '용마제삼검', '용마제사검', '용마제오검' }, success_items = { '용마제이검', '용마제삼검', '용마제사검', '용마제오검', '용마제육검' } },
    { type_name = id2mob(1112):name(), check_items = { '용천제일검', '용천제이검', '용천제삼검', '용천제사검', '용천제오검' }, success_items = { '용천제이검', '용천제삼검', '용천제사검', '용천제오검', '용천제육검' } },
    { type_name = id2mob(1110):name(), check_items = { '용랑제일봉', '용랑제이봉', '용랑제삼봉', '용랑제사봉', '용랑제오봉' }, success_items = { '용랑제이봉', '용랑제삼봉', '용랑제사봉', '용랑제오봉', '용랑제육봉' } },
    { type_name = id2mob(1109):name(), check_items = { '용겸제일봉', '용겸제이봉', '용겸제삼봉', '용겸제사봉', '용겸제오봉' }, success_items = { '용겸제이봉', '용겸제삼봉', '용겸제사봉', '용겸제오봉', '용겸제육봉' } },
}

local SUCCESS_RATES = { 85, 70, 50, 40, 25 }

return {
    on_click = function(me, npc)
        ::NPC_139_0000::
        local sel, btn = me:pursuit(npc, text('SCRIPT_NPC_139_4F604C01'), { text('SCRIPT_NPC_139_E0B59765') })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel ~= 1 then
            return
        end

        ::NPC_139_0001::
        local d = me:dialog(npc,
            text('SCRIPT_NPC_139_E148D697', id2npc(140):name()),
            { prev = true, next = true, wide = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        if d == DIALOG_RESULT.PREV then
            goto NPC_139_0000
        end

        ::NPC_139_0002::
        d = me:dialog(npc,
            text('SCRIPT_NPC_139_B6D925A1'),
            { prev = true, next = true, wide = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        if d == DIALOG_RESULT.PREV then
            goto NPC_139_0001
        end

        ::NPC_139_0003::
        d = me:dialog(npc,
            text('SCRIPT_NPC_139_E702632C', id2item(20046):name()),
            { prev = true, next = true, wide = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end
        if d == DIALOG_RESULT.PREV then
            goto NPC_139_0002
        end

        ::NPC_139_0004::
        local confirm_sel, confirm_btn = me:list(npc,
            text('SCRIPT_NPC_139_CC66311C'),
            { text('SCRIPT_NPC_139_D63A86A1'), text('SCRIPT_NPC_139_9BEE45B1') }, { prev = true, wide = true })
        if confirm_btn == DIALOG_RESULT.QUIT then
            return
        end
        if confirm_btn == DIALOG_RESULT.PREV then
            goto NPC_139_0003
        end
        if confirm_sel == nil then
            return
        end
        if confirm_sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_139_C2F5BE2F'), { prev = false, next = false, wide = true })
            return
        end
        if confirm_sel ~= 1 then
            return
        end

        ::NPC_139_0005::
        local type_opts = {}
        for _, line in ipairs(DRAGON_LOW_LINES) do
            type_opts[#type_opts + 1] = line.type_name
        end
        local type_sel, type_btn = me:list(npc, text('SCRIPT_NPC_139_DA2E2060'), type_opts, { prev = true, wide = true })
        if type_btn == DIALOG_RESULT.QUIT then
            return
        end
        if type_btn == DIALOG_RESULT.PREV then
            goto NPC_139_0004
        end
        if type_sel == nil or type_sel < 1 or type_sel > #DRAGON_LOW_LINES then
            return
        end

        local line = DRAGON_LOW_LINES[type_sel]
        local grade_options = {}
        for i, name in ipairs(line.check_items) do
            grade_options[i] = name2item(name):name()
        end
        local grade_sel, grade_btn = me:list(npc, text('SCRIPT_NPC_139_149BA4BE'), grade_options, { prev = false })
        if grade_btn == DIALOG_RESULT.QUIT then
            return
        end
        if grade_btn == DIALOG_RESULT.PREV then
            goto NPC_139_0005
        end
        if grade_sel == nil or grade_sel < 1 or grade_sel > #line.check_items then
            return
        end

        local check_item = line.check_items[grade_sel]
        local success_item = line.success_items[grade_sel]
        local rate = SUCCESS_RATES[grade_sel]

        local cost = { ['item'] = { ['은나무가지'] = 1, [check_item] = 1 } }
        local roll = math.random(1, 100)
        local reward = (roll <= rate) and { ['item'] = { [success_item] = 1 } } or nil
        local code = me:exchange(cost, reward)
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_139_A1815509'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_139_C8BFB727', name2item(success_item):name()),
                { prev = false, next = false })
            return
        end
        if reward ~= nil then
            broadcast(text('SCRIPT_NPC_139_2E78A5A7', me:name(), name2item(check_item):name()), MESSAGE_TYPE.WORLD,
                BROADCAST_TYPE.WORLD)
            local btn = me:dialog(npc, text('SCRIPT_NPC_139_2222A515', name2item(success_item):name()),
                { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            broadcast(text('SCRIPT_NPC_139_EA802DB4', me:name(), name2item(check_item):name()), MESSAGE_TYPE.WORLD,
                BROADCAST_TYPE.WORLD)
            me:dialog(npc, text('SCRIPT_NPC_139_7F0133A5'), { prev = false, next = false })
        end
    end
}
