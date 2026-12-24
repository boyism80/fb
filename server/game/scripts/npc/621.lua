-- npc: 백두촌포목상
local npc = require('lib.npc')
local enum = require('lib.enum')

local function do_craft(me, ch, need_items, money_needed, product_name, rate_percent)
    local req_msg = text('SCRIPT_NPC_621_8B158CE9', name2item(product_name):name(), rate_percent)
    local btn = me:dialog(ch, req_msg, { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end

    btn = me:dialog(ch, text('SCRIPT_NPC_621_0B6B6976'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end
    if btn == DIALOG_RESULT.PREV then
        return do_craft(me, ch, need_items, money_needed, product_name, rate_percent)
    end

    local cost = { ['item'] = need_items, ['money'] = money_needed }
    local reward = nil
    if math.random(1, 100) <= rate_percent then
        reward = { ['item'] = { [product_name] = 1 } }
    end

    local code = me:exchange(cost, reward)
    if code == enum.exchange_result.LACK_COST then
        for item_name, need_count in pairs(need_items) do
            if not me:has_items(item_name, need_count) then
                return me:dialog(ch, text('SCRIPT_NPC_16_1E1D578B', item_name), { prev = false, next = false })
            end
        end
        return me:dialog(ch, text('SCRIPT_NPC_621_D05C66FF'), { prev = false, next = false })
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        return me:dialog(ch, text('SCRIPT_NPC_621_DE8138A6'), { prev = false, next = false })
    end
    if reward == nil then
        return me:dialog(ch, text('SCRIPT_NPC_621_C93F8494'), { prev = false, next = false })
    end
    return me:dialog(ch,
        text('SCRIPT_NPC_621_7B1A9DF8', name2item(product_name):name(), name2item(product_name):name()),
        { prev = false, next = false })
end

local function craft_with_rate_intro(me, ch, product, need_items, money_needed, rate_percent, req_detail)
    local btn = me:dialog(ch, req_detail, { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end

    btn = me:dialog(ch, text('SCRIPT_NPC_621_BF4048E8', rate_percent), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end
    if btn == DIALOG_RESULT.PREV then
        return craft_with_rate_intro(me, ch, product, need_items, money_needed, rate_percent, req_detail)
    end

    return do_craft(me, ch, need_items, money_needed, product, rate_percent)
end

local function run_craft_menu(me, ch)
    local craft_sel, craft_btn = me:list(ch, text('SCRIPT_NPC_621_7C6484EE'), {
        id2item(2926):name(),
        id2item(2927):name(),
        text('SCRIPT_NPC_621_625C1AA0'),
        text('SCRIPT_NPC_621_9FCE9193'),
        id2item(195):name(),
        id2item(194):name(),
    }, { prev = false })
    if craft_btn == DIALOG_RESULT.QUIT then
        return DIALOG_RESULT.NEXT
    end

    if craft_sel == 1 then
        return do_craft(me, ch, { ['올빼미의깃털'] = 100, ['청원앙의깃털'] = 10 }, 500000, '원앙의청', 50)
    elseif craft_sel == 2 then
        return do_craft(me, ch, { ['올빼미의깃털'] = 100, ['적원앙의깃털'] = 10 }, 500000, '원앙의적', 50)
    elseif craft_sel == 3 then
        local sex_name = (me:gender() == GENDER.MALE) and '남자' or '여자'
        local product = sex_name .. '표범가죽옷'
        local req_detail = text('SCRIPT_NPC_621_9E1812D5', name2item(product):name(), name2item(product):name(), id2item(3042):name(), id2item(20231):name(), id2item(10166):name())
        return craft_with_rate_intro(me, ch, product, { ['담비가죽'] = 100, ['흑담비가죽'] = 100, ['표범의가죽'] = 100 }, 2500000, 30,
            req_detail)
    elseif craft_sel == 4 then
        local sex_name = (me:gender() == GENDER.MALE) and '남자' or '여자'
        local product = sex_name .. '곰가죽옷'
        local req_detail = text('SCRIPT_NPC_621_8FF895E9', name2item(product):name(), name2item(product):name(), id2item(3042):name(), id2item(20231):name(), id2item(10130):name())
        return craft_with_rate_intro(me, ch, product, { ['담비가죽'] = 100, ['흑담비가죽'] = 30, ['백두곰가죽'] = 100 }, 1000000, 30,
            req_detail)
    elseif craft_sel == 5 then
        return do_craft(me, ch, { ['올빼미의깃털'] = 100, ['청원앙의깃털'] = 10 }, 2000000, '원앙청선', 10)
    else
        return do_craft(me, ch, { ['올빼미의깃털'] = 100, ['적원앙의깃털'] = 10 }, 2000000, '원앙홍선', 10)
    end
end

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
                { text('SCRIPT_NPC_621_9230CB02'), function(me, ch)
                    return run_craft_menu(me, ch)
                end },
            },
        })
    end
}
