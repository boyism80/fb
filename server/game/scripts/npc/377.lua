-- npc: 중국대장장이
local enum = require('lib.enum')
local npc = require('lib.npc')

local YIN_FRAGMENT = "고대금속조각'음"
local YANG_FRAGMENT = "고대금속조각'양"

local YIN_RECIPES = {
    { count = 10, reward = '비취의목걸이', success = text('SCRIPT_NPC_377_F1BCD8FC') },
    { count = 30, reward = '연청투구', success = text('SCRIPT_NPC_377_A936D078') },
    { count = 50, reward = '외강의복', success = text('SCRIPT_NPC_377_F1BCD8FC') },
}

local YANG_RECIPES = {
    { count = 10, reward = '수정의목걸이', success = text('SCRIPT_NPC_377_F1BCD8FC') },
    { count = 30, reward = '연홍투구', success = text('SCRIPT_NPC_377_A936D078') },
    { count = 50, reward = '내강의복', success = text('SCRIPT_NPC_377_F1BCD8FC') },
}

local function craft_fragment(me, npc_obj, fragment_name, recipes, menu_prompt)
    local labels = {}
    for i = 1, #recipes do
        labels[i] = text('SCRIPT_NPC_377_573B23B8', name2item(recipes[i].reward):name())
    end

    local selected = me:list(npc_obj, menu_prompt, labels)
    if selected == nil then
        return
    end

    local recipe = recipes[selected]
    if recipe == nil then
        return
    end

    if not me:has_items({ [fragment_name] = recipe.count }) then
        me:dialog(npc_obj, text('SCRIPT_NPC_377_8090799A', recipe.count),
            { prev = false, next = false })
        return
    end

    local code = me:exchange({ ['item'] = { [fragment_name] = recipe.count } },
        { ['item'] = { [recipe.reward] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        local btn = me:dialog(npc_obj, text('SCRIPT_NPC_377_8090799A', recipe.count),
            { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
    elseif code == enum.exchange_result.LACK_CAPACITY then
        local btn = me:dialog(npc_obj, text('SCRIPT_NPC_345_41956E2D', name2item(recipe.reward):name()),
            { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
    else
        me:dialog(npc_obj, recipe.success, { prev = false, next = false })
    end
end

local function craft_yin_and_yang_blade(me, npc_obj)
    if not me:has_items({ [YIN_FRAGMENT] = 50, [YANG_FRAGMENT] = 50 }) then
        me:dialog(npc_obj,
            text('SCRIPT_NPC_377_8CFFE7D1'),
            { prev = false, next = false })
        return
    end

    ::NPC_377_0001::
    local btn = me:dialog(npc_obj, text('SCRIPT_NPC_377_F6DB4FC0', id2item(10269):name(), id2item(10268):name(), id2item(104):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    ::NPC_377_0002::
    local selected, list_btn = me:list(npc_obj, text('SCRIPT_NPC_377_6316F982', id2item(10269):name(), id2item(10268):name(), id2item(104):name()), {
        text('SCRIPT_NPC_377_006A7DC8'),
        text('SCRIPT_NPC_377_C7A69279'),
    }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_377_0001
    end
    if selected == nil or selected == 2 then
        return
    end

    local cost = { ['item'] = { [YIN_FRAGMENT] = 50, [YANG_FRAGMENT] = 50 } }
    local reward = nil
    if math.random(1, 100) <= 60 then
        reward = { ['item'] = { ['음양도'] = 1 } }
    end

    local code = me:exchange(cost, reward)
    if code == enum.exchange_result.LACK_COST then
        local btn = me:dialog(npc_obj,
            text('SCRIPT_NPC_377_8CFFE7D1'),
            { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
    elseif code == enum.exchange_result.LACK_CAPACITY then
        local btn = me:dialog(npc_obj, text('SCRIPT_NPC_345_41956E2D', id2item(104):name()),
            { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
    elseif reward == nil then
        local btn = me:dialog(npc_obj, text('SCRIPT_NPC_377_406602F2'), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
    else
        me:dialog(npc_obj, text('SCRIPT_NPC_377_B9DB94B3', id2item(104):name()),
            { prev = false, next = false })
    end
end

local function show_ancient_craft_menu(me, npc_obj)
    local selected = me:list(npc_obj, text('SCRIPT_NPC_377_0C496535'), {
        text('SCRIPT_NPC_377_E252CB0C', id2item(10268):name()),
        text('SCRIPT_NPC_377_E252CB0C', id2item(10269):name()),
        text('SCRIPT_NPC_377_2A528259'),
    })
    if selected == nil then
        return
    end

    if selected == 1 then
        craft_fragment(me, npc_obj, YIN_FRAGMENT, YIN_RECIPES, text('SCRIPT_NPC_377_EDECFC98', id2item(10268):name()))
    elseif selected == 2 then
        craft_fragment(me, npc_obj, YANG_FRAGMENT, YANG_RECIPES, text('SCRIPT_NPC_377_EDECFC98', id2item(10269):name()))
    elseif selected == 3 then
        craft_yin_and_yang_blade(me, npc_obj)
    end
end

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_377_4F604C01'),
            menu = {
                { npc.label_repair(), function(ch, shop_npc)
                    return npc.show_repair_menu(ch, shop_npc)
                end },
                { npc.label_repair_all(), function(ch, shop_npc)
                    return npc.show_repair_all_menu(ch, shop_npc)
                end },
                { text('SCRIPT_NPC_377_B8D7478B'), function(ch, shop_npc)
                    show_ancient_craft_menu(ch, shop_npc)
                    return DIALOG_RESULT.NEXT
                end },
            },
        })
    end,
}
