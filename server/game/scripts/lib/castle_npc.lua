-- Castle NPC menus: 문파성선생, 신수의옷, 대장장이, 수련스승, 일반 상점.
local npc = require('lib.npc')
local castle_lib = require('lib.castle')
local clan_fund = require('lib.clan_fund')
local enum = require('lib.enum')
local dragon_weapon = require('lib.dragon_weapon')

local M = {}

local DRAGON_WEAPON_REPAIR_MINIMUM = 1

local DIVINE_BEAST_BY_CASTLE_MAP_ID = {
    [2001] = DIVINE_BEAST.VERMILION_BIRD,
    [2002] = DIVINE_BEAST.VERMILION_BIRD,
    [2004] = DIVINE_BEAST.BLACK_TORTOISE,
    [2005] = DIVINE_BEAST.BLACK_TORTOISE,
    [1998] = DIVINE_BEAST.AZURE_DRAGON,
    [1999] = DIVINE_BEAST.AZURE_DRAGON,
    [2042] = DIVINE_BEAST.WHITE_TIGER,
    [2044] = DIVINE_BEAST.WHITE_TIGER,
}

local SECRETARIES = {
    { 4002, 100 }, -- 장안성비서
    { 4003, 100 }, -- 부여성비서
    { 4004, 100 }, -- 국내성비서
    { 4008, 50 },  -- 귀환비서
    { 4025, 500 }, -- 신부여성비서
}

local SPELL_BY_DIVINE_BEAST = {
    [DIVINE_BEAST.BLACK_TORTOISE] = '현무마법진',
    [DIVINE_BEAST.WHITE_TIGER] = '백호마법진',
    [DIVINE_BEAST.VERMILION_BIRD] = '주작마법진',
    [DIVINE_BEAST.AZURE_DRAGON] = '청룡마법진',
}

local function armor_sell_categories()
    return {
        { text('SCRIPT_LIB_CASTLE_NPC_7C80A08A'), 11 },
        { text('SCRIPT_LIB_CASTLE_NPC_24D2E375'), 12 },
        { text('SCRIPT_LIB_CASTLE_NPC_8077F84A'), 13 },
        { text('SCRIPT_LIB_CASTLE_NPC_758CBA3E'), 14 },
        { text('SCRIPT_LIB_CASTLE_NPC_4FF73DAD'), 15 },
        { text('SCRIPT_LIB_CASTLE_NPC_A4DDE459'), 16 },
        { text('SCRIPT_LIB_CASTLE_NPC_A443792F'), 17 },
    }
end

local function weapon_sell_categories()
    return {
        { text('SCRIPT_LIB_CASTLE_NPC_374259D3'), 22 },
    }
end

local function cloth_sell_categories()
    return {
        { text('SCRIPT_LIB_CASTLE_NPC_93E4E9DC'), 19 },
    }
end

local function food_sell_categories()
    return {
        { text('SCRIPT_LIB_CASTLE_NPC_66619146'), 20 },
    }
end

local function map_divine_beast(me)
    local map = me:map()
    if map == nil then
        return nil
    end
    local divine = DIVINE_BEAST_BY_CASTLE_MAP_ID[map:model():id()]
    if divine ~= nil then
        return divine
    end
    return select(2, castle_lib.totem_of_map(map))
end

local function owns_this_castle(me)
    local clan = me:clan()
    local divine = map_divine_beast(me)
    if clan == nil or divine == nil then
        return false, clan, divine
    end
    local castle_obj = castle(divine)
    if castle_obj == nil or castle_obj:owner_clan() ~= clan:id() then
        return false, clan, divine
    end
    return true, clan, divine
end

local function buy_clan_sword(me, npc_obj)
    local clan = me:clan()
    if clan == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_A85C6F25'), { prev = false, next = false })
        return
    end
    if clan:role(me:name()) ~= CLAN_ROLE.MASTER then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_29923FD3'), { prev = false, next = false })
        return
    end

    local owns, _, divine_beast = owns_this_castle(me)
    if not owns then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_EC42E223'), { prev = false, next = false })
        return
    end

    local weapon_id = castle_lib.WEAPON_ID_BY_DIVINE_BEAST[divine_beast]
    local model = id2item(weapon_id)
    if model == nil then
        return
    end
    if castle_lib.has_item_id(me, weapon_id) then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_F635C78F'), { prev = false, next = false })
        return
    end
    local price = model:price()

    ::BUY_INTRO_1::
    local button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_F4BE8E73'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    ::BUY_INTRO_2::
    button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_7B79DB44'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto BUY_INTRO_1
    end

    ::BUY_CONFIRM::
    local selected, list_btn = me:list(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_534759B2', price),
        { text('SCRIPT_LIB_CASTLE_NPC_4184E629'), text('SCRIPT_LIB_CASTLE_NPC_F62D78CC') }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto BUY_INTRO_2
    end
    if selected ~= 1 then
        return
    end

    if me:money() < price then
        button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_446D5383'), { prev = true, next = false })
        if button == DIALOG_RESULT.PREV then
            goto BUY_CONFIRM
        end
        return
    end

    local still_owns, still_clan, still_divine_beast = owns_this_castle(me)
    if not still_owns or still_clan:role(me:name()) ~= CLAN_ROLE.MASTER or still_divine_beast ~= divine_beast or castle_lib.has_item_id(me, weapon_id) then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_52F17220'), { prev = false, next = false })
        return
    end

    local code = me:exchange({ money = price }, { item = { [model] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_446D5383'), { prev = true, next = false })
        if button == DIALOG_RESULT.PREV then
            goto BUY_CONFIRM
        end
        return
    elseif code ~= enum.exchange_result.OK then
        button = me:dialog(npc_obj, text('SCRIPT_ITEM_1_3CB4E680'), { prev = true, next = false })
        if button == DIALOG_RESULT.PREV then
            goto BUY_CONFIRM
        end
        return
    end
    button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_7C832426'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_F5B9D9F9'), { prev = false, next = false })
end

local function buy_secretary(me, npc_obj)
    local labels = {}
    for i, pair in ipairs(SECRETARIES) do
        labels[i] = text('SCRIPT_LIB_CASTLE_NPC_70AEB7B9', id2item(pair[1]):name(), pair[2])
    end

    local selected, button = me:list(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_C325EA37'), labels)
    if button == DIALOG_RESULT.QUIT or selected == nil then
        return
    end

    local secretary = SECRETARIES[selected]
    if secretary == nil then
        return
    end
    local item_id, price = table.unpack(secretary)
    local item_model = id2item(item_id)
    if item_model == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_92D07C17'), { prev = false, next = false })
        return
    end
    local item_name = item_model:name()
    local code = me:exchange({ money = price }, { item = { [item_model] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc_obj, text('MESSAGE_NOT_ENOUGH_MONEY'), { prev = false, next = false })
        return
    elseif code ~= enum.exchange_result.OK then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_82119633'), { prev = false, next = false })
        return
    end
    me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_CDEB9237', item_name, price), { prev = false, next = false })
end

local function revive_ghost(me, npc_obj)
    if me:state() ~= STATE.GHOST then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_9F936450'), { prev = false, next = false })
        return
    end

    local button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_04909DF7'), { prev = false, next = true })
    if me:revive() ~= true then
        return
    end
    npc_obj:chat(text('SCRIPT_LIB_CASTLE_NPC_62E68D5C'))
    if button == DIALOG_RESULT.QUIT then
        return
    end
    me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_62E68D5C'), { prev = false, next = false })
end

local function clan_vault(me, npc_obj)
    local clan = me:clan()
    if clan == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_A85C6F25'), { prev = false, next = false })
        return
    end

    local is_master = clan:role(me:name()) == CLAN_ROLE.MASTER
    local menu = { text('SCRIPT_LIB_CASTLE_NPC_19A20E62'), text('SCRIPT_LIB_CASTLE_NPC_93612AA1') }
    if is_master then
        table.insert(menu, text('SCRIPT_LIB_CASTLE_NPC_AF44693F'))
    end

    local selected, button = me:pursuit(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_0AD0A787', clan:money()), menu)
    if button == DIALOG_RESULT.QUIT then
        return
    end

    if selected == 1 then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_3974C203', clan:money()), { prev = false, next = false })
        return
    end

    if selected == 2 then
        local amount = me:input(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_5EB360C1'))
        if amount == nil then
            return
        end
        amount = math.tointeger(tonumber(amount))
        if amount == nil or amount <= 0 then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_F8E21E1A'), { prev = false, next = false })
            return
        end
        if me:money() < amount then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_36C4F920'), { prev = false, next = false })
            return
        end
        local applied = me:deposit_clan_money(amount)
        if applied == nil then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_37A9F947'), { prev = false, next = false })
        elseif applied == false then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_1E2C45AA'), { prev = false, next = false })
        else
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_B4C1D0E5', amount), { prev = false, next = false })
        end
        return
    end

    if selected == 3 then
        local intro = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_04AA7EB3'),
            { prev = false, next = true })
        if intro == DIALOG_RESULT.QUIT then
            return
        end
        if not is_master then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_9FB03F9D'), { prev = false, next = false })
            return
        end
        clan_fund.withdraw(me, npc_obj, clan)
    end
end

function M.on_sensei_click(me, npc_obj)
    local selected, button = me:pursuit(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_CA257AD0'), {
        text('SCRIPT_LIB_CASTLE_NPC_C583515B'),
        text('SCRIPT_LIB_CASTLE_NPC_AE404ADC'),
        text('SCRIPT_LIB_CASTLE_NPC_DC6CC35C'),
        text('SCRIPT_LIB_CASTLE_NPC_E88556F5'),
    })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    if selected == 1 then
        buy_secretary(me, npc_obj)
    elseif selected == 2 then
        buy_clan_sword(me, npc_obj)
    elseif selected == 3 then
        revive_ghost(me, npc_obj)
    elseif selected == 4 then
        clan_vault(me, npc_obj)
    end
end

function M.buy_clothes(me, npc_obj)
    local owns, clan, divine_beast = owns_this_castle(me)
    if clan == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_A85C6F25'), { prev = false, next = false })
        return
    end
    if not owns then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_95DB5070'), { prev = false, next = false })
        return
    end

    for _, clothes_id in ipairs(castle_lib.ALL_CLOTHES_IDS) do
        if castle_lib.has_item_id(me, clothes_id) then
            me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_FB17C03B'), { prev = false, next = false })
            return
        end
    end

    local clothes_id = castle_lib.CLOTHES_ID_BY_DIVINE_BEAST[divine_beast]
    local clothes_model = id2item(clothes_id)
    if clothes_model == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_92D07C17'), { prev = false, next = false })
        return
    end
    local clothes_name = clothes_model:name()

    local price = 50000
    ::CLOTHES_INTRO_1::
    local button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_65DFCA48', me:name()), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    ::CLOTHES_INTRO_2::
    button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_9AB2879F', clothes_name),
        { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto CLOTHES_INTRO_1
    end

    ::CLOTHES_INTRO_3::
    button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_7614F51A', clothes_name),
        { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto CLOTHES_INTRO_2
    end

    button = me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_7D2BB9F0'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto CLOTHES_INTRO_3
    end

    local selected = me:pursuit(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_38469AF2', clothes_name, price),
        { text('SCRIPT_LIB_CASTLE_NPC_4D359EC0'), text('SCRIPT_LIB_CASTLE_NPC_365E09D0') })
    if selected == 2 then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_A4365CE8'), { prev = false, next = false })
        return
    end
    if selected ~= 1 then
        return
    end
    if me:money() < price then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_A6390B20'), { prev = false, next = false })
        return
    end

    local still_owns, _, still_divine_beast = owns_this_castle(me)
    local still_wearing = false
    for _, id in ipairs(castle_lib.ALL_CLOTHES_IDS) do
        if castle_lib.has_item_id(me, id) then
            still_wearing = true
            break
        end
    end
    if not still_owns or still_divine_beast ~= divine_beast or still_wearing then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_52F17220'), { prev = false, next = false })
        return
    end

    local code = me:exchange({ money = price }, { item = { [clothes_model] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_A6390B20'), { prev = false, next = false })
        return
    elseif code ~= enum.exchange_result.OK then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_82119633'), { prev = false, next = false })
        return
    end
    me:message(text('SCRIPT_LIB_CASTLE_NPC_9FB0030C', clothes_name), MESSAGE_TYPE.NOTIFY)
    me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_63BBB5C1', clothes_name), { prev = false, next = false })
end

function M.repair_dragon_weapon(me, npc_obj)
    if me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_C15CDFC8'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end

    local weapon = me:weapon()
    if weapon == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_D7140B62'), { prev = false, next = false })
        return
    end

    local name = weapon:model():name()
    local unit_price = dragon_weapon.repair_price(weapon:model())
    if unit_price == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_4FCFE14B'), { prev = false, next = false })
        return
    end

    local entries = { { weapon, unit_price * 2 } }
    local price = me:repair_cost(entries, DRAGON_WEAPON_REPAIR_MINIMUM)
    if price == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_E82F96C0'), { prev = false, next = false })
        return
    end

    local selected = me:pursuit(npc_obj,
        text('SCRIPT_LIB_CASTLE_NPC_F52302A3', name, price),
        { text('SCRIPT_LIB_CASTLE_NPC_F9933017'), text('SCRIPT_LIB_CASTLE_NPC_5EC4462F') })
    if selected ~= 1 then
        return
    end

    local result = me:repair(entries, price, DRAGON_WEAPON_REPAIR_MINIMUM)
    if result == 'changed' then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_926978F8'), { prev = false, next = false })
    elseif result == 'money' then
        me:dialog(npc_obj, text('MESSAGE_NOT_ENOUGH_MONEY'), { prev = false, next = false })
    elseif result ~= 'done' then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_1B6530BC'), { prev = false, next = false })
    else
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_05F84149'), { prev = false, next = false })
    end
end

function M.on_armor_shop_click(me, npc_obj)
    npc.shop(me, npc_obj, {
        greeting = text('SCRIPT_LIB_CASTLE_NPC_6D9A3A94'),
        menu = {
            { npc.label_buy(), function(ch, shop_npc)
                return npc.show_sell_menu(ch, shop_npc, armor_sell_categories())
            end },
            { npc.label_sell(), function(ch, shop_npc)
                return npc.show_buy_menu(ch, shop_npc)
            end },
            { text('SCRIPT_LIB_CASTLE_NPC_90225742'), function(ch, shop_npc)
                M.buy_clothes(ch, shop_npc)
                return DIALOG_RESULT.NEXT
            end },
        },
    })
end

function M.on_blacksmith_click(me, npc_obj)
    npc.shop(me, npc_obj, {
        greeting = text('SCRIPT_LIB_CASTLE_NPC_6E663423'),
        menu = {
            { npc.label_buy(), function(ch, shop_npc)
                return npc.show_sell_menu(ch, shop_npc, weapon_sell_categories())
            end },
            { npc.label_sell(), function(ch, shop_npc)
                return npc.show_buy_menu(ch, shop_npc)
            end },
            { npc.label_repair(), function(ch, shop_npc)
                return npc.show_repair_menu(ch, shop_npc)
            end },
            { npc.label_repair_all(), function(ch, shop_npc)
                return npc.show_repair_all_menu(ch, shop_npc)
            end },
            { text('SCRIPT_LIB_CASTLE_NPC_5FAB5550'), function(ch, shop_npc)
                M.repair_dragon_weapon(ch, shop_npc)
                return DIALOG_RESULT.NEXT
            end },
        },
    })
end

function M.on_cloth_shop_click(me, npc_obj)
    npc.shop(me, npc_obj, {
        greeting = text('SCRIPT_LIB_CASTLE_NPC_DA0E2F67'),
        menu = {
            { npc.label_buy(), function(ch, shop_npc)
                return npc.show_sell_menu(ch, shop_npc, cloth_sell_categories())
            end },
            { npc.label_sell(), function(ch, shop_npc)
                return npc.show_buy_menu(ch, shop_npc)
            end },
        },
    })
end

function M.on_butcher_click(me, npc_obj)
    npc.shop(me, npc_obj, {
        greeting = text('SCRIPT_LIB_CASTLE_NPC_DA0E2F67'),
        menu = {
            { npc.label_buy(), function(ch, shop_npc)
                return npc.show_sell_menu(ch, shop_npc, food_sell_categories())
            end },
            { npc.label_sell(), function(ch, shop_npc)
                return npc.show_buy_menu(ch, shop_npc)
            end },
        },
    })
end

function M.on_trainer_click(me, npc_obj)
    local _, divine = castle_lib.totem_of_map(me:map())
    local totem_name = castle_lib.TOTEM_BY_DIVINE_BEAST[divine]
    if totem_name == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_93FCBF4C'), { prev = false, next = false })
        return
    end

    local selected, button = me:pursuit(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_335A01A7'), {
        text('SCRIPT_LIB_CASTLE_NPC_36F78FB0', name2mob(totem_name):name()),
        text('SCRIPT_LIB_CASTLE_NPC_040BF3CA', name2mob(totem_name):name()),
        text('SCRIPT_LIB_CASTLE_NPC_8A1AF009', name2mob(totem_name):name()),
    })
    if button == DIALOG_RESULT.QUIT then
        return
    end

    if selected == 2 or selected == 3 then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_93FCBF4C'), { prev = false, next = false })
        return
    end
    if selected ~= 1 then
        return
    end

    if me:class() ~= CLASS.MAGE and me:class() ~= CLASS.POET then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_3492FEDD'), { prev = false, next = false })
        return
    end

    local spell_name = SPELL_BY_DIVINE_BEAST[divine]
    local spell_model = name2spell(spell_name)
    if spell_model == nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_93FCBF4C'), { prev = false, next = false })
        return
    end
    if me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_7D2ABD73'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end

    local confirm = me:pursuit(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_407C4CE8'), {
        text('SCRIPT_LIB_CASTLE_NPC_CAE6E4E5'),
        text('SCRIPT_LIB_CASTLE_NPC_427D99E7'),
    })
    if confirm == 2 then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_3BDC237E'), { prev = false, next = false })
        return
    end
    if confirm ~= 1 then
        return
    end
    if me:spell(spell_model) ~= nil then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_99EDD550'), { prev = false, next = false })
        return
    end

    local code = me:exchange({ ['money'] = 500000 }, { ['spell'] = { spell_name } })
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
    elseif code == enum.exchange_result.LACK_COST then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_FE1DB2BA'), { prev = false, next = false })
    else
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_D485ECC6', spell_model:name()), { prev = false, next = false })
    end
end

return M
