local enum = require('lib.enum')
local dragon_weapon = require('lib.dragon_weapon')

local M = {}

M.LABEL_BUY = 'SCRIPT_NPC_159_44C4B767'
M.LABEL_SELL = 'SCRIPT_NPC_159_2F181D76'
M.LABEL_REPAIR = 'SCRIPT_LIB_CASTLE_NPC_21C92FFE'
M.LABEL_REPAIR_ALL = 'SCRIPT_LIB_CASTLE_NPC_7EB9F783'
M.LABEL_RENAME_WEAPON = 'SCRIPT_LIB_NPC_EABD6EA9'

function M.label_buy()
    return text(M.LABEL_BUY)
end

function M.label_sell()
    return text(M.LABEL_SELL)
end

function M.label_repair()
    return text(M.LABEL_REPAIR)
end

function M.label_repair_all()
    return text(M.LABEL_REPAIR_ALL)
end

function M.label_rename_weapon()
    return text(M.LABEL_RENAME_WEAPON)
end


function M.revive(me, npc, discourteous)
    if me:state() ~= STATE.GHOST then
        return true
    end

    if discourteous then
        npc:chat(text('SCRIPT_LIB_NPC_4B29CDCF'))
        return false
    end

    local i = math.random(0, 5)
    if i == 0 then
        npc:chat(text('SCRIPT_LIB_NPC_23488691'))
    elseif i == 1 then
        npc:chat(text('SCRIPT_LIB_NPC_66503F6D'))
    elseif i == 2 then
        npc:chat(text('SCRIPT_LIB_NPC_6CC0BB7B'))
    elseif i == 3 then
        npc:chat(text('SCRIPT_LIB_NPC_E16ABD60'))
    elseif i == 4 then
        npc:chat(text('SCRIPT_LIB_NPC_9D2CE816'))
    else
        npc:chat(text('SCRIPT_LIB_NPC_B5E757F8'))
        sleep(1000)
        if me:revive() ~= true then
            return true
        end
        npc:chat(text('SCRIPT_LIB_NPC_FFC1B33F'))
    end
    return true
end

function M.appreciate(me, npc)
    if me:state() == STATE.GHOST then
        return true
    end

    if me:hp() > 100 then
        return true
    end

    npc:chat(text('SCRIPT_LIB_NPC_DB0BD325'))
    me:hp(me:maxhp())
    return true
end

function M.store_item_count(me, npc, name)
    local model = name2item(name)
    if model == nil then
        return true
    end

    local item = me:stored_item(model)
    if item == nil then
        npc:chat(text('MESSAGE_NO_ITEM_DEPOSITED'))
        return true
    end

    npc:chat(text('SCRIPT_LIB_NPC_609CB575', name, item:count()))
    return true
end

function M.store_item_list(me, npc)
    local items = me:stored_item()
    local count = #items
    if count == 0 then
        npc:chat(text('MESSAGE_NO_ANY_DEPOSITED'))
        return true
    end

    local overflow = count
    local names = {}
    for i = 1, math.min(3, count) do
        table.insert(names, items[i]:model():name())
        overflow = overflow - 1
    end

    local message = table.concat(names, ", ")
    if overflow > 0 then
        message = text('SCRIPT_LIB_NPC_BEEB461C', message, overflow)
    else
        message = text('SCRIPT_LIB_NPC_3687FD56', message)
    end
    npc:chat(message)
    return true
end

function M.rename_weapon(me, npc, from, to)
    local model = name2item(from)
    if model == nil then
        return true
    end

    if model:attr(ITEM_ATTRIBUTE.WEAPON) == false then
        npc:chat(text('SCRIPT_LIB_NPC_814C5057', model:name()))
        return true
    end

    local weapon = me:item(from)
    if weapon == nil then
        npc:chat(text('SCRIPT_LIB_NPC_48E05C71', model:name()))
        return true
    end

    local rename_price = model:rename_price()
    if rename_price == nil then
        npc:chat(text('SCRIPT_LIB_NPC_5937AAB2', model:name()))
        return true
    end

    local renamed, reason = me:rename_weapon(weapon, to)
    if renamed == nil then
        npc:chat(text('SCRIPT_LIB_NPC_48E05C71', model:name()))
    elseif renamed then
        npc:chat(text('SCRIPT_LIB_NPC_DD157F24', from, to))
    elseif reason == 'money' then
        npc:chat(text('MESSAGE_NOT_ENOUGH_MONEY'))
    elseif reason == 'short' then
        npc:chat(text('MESSAGE_WEAWPON_NAME_TOO_SHORT'))
    elseif reason == 'long' then
        npc:chat(text('MESSAGE_WEAPON_NAME_TOO_LONG'))
    else
        npc:chat(text('MESSAGE_INVALID_WEAPON_NAME'))
    end
    return true
end

function M.deposited_money(me, npc)

    local stored = me:deposited_money()
    if stored == 0 then
        npc:chat(text('SCRIPT_LIB_NPC_E15B37A5'))
    else
        npc:chat(text('SCRIPT_LIB_NPC_EBA04095', stored))
    end
    return true
end

function M.deposit_money(me, npc, money)
    local my_money = me:money()
    if money == nil then
        money = my_money
    end
    if math.type(money) ~= 'integer' then
        npc:chat(text('MESSAGE_NOT_ENOUGH_MONEY'))
        return true
    end

    if money == 0 then
        return true
    end

    local result = me:deposit_money(money)
    if result == 'lack_money' then
        npc:chat(text('MESSAGE_NOT_ENOUGH_MONEY'))
        return true
    end
    if result ~= 'done' then
        npc:chat(text('MESSAGE_CANNOT_DEPOSITE_MORE'))
        return true
    end

    npc:chat(text('SCRIPT_LIB_NPC_6641E889', money))
    return true
end

function M.withdraw_money(me, npc, money)
    local deposited = me:deposited_money()
    if money == nil then
        money = deposited
    end
    if math.type(money) ~= 'integer' then
        npc:chat(text('MESSAGE_NOT_DEPOSITED_ENOUGH'))
        return true
    end

    if money == 0 then
        return true
    end

    if deposited == 0 then
        npc:chat(text('MESSAGE_NOT_DEPOSITED_MONEY'))
        return true
    end

    local result = me:withdraw_money(money)
    if result == 'lack_deposited' then
        npc:chat(text('MESSAGE_NOT_DEPOSITED_ENOUGH'))
        return true
    end
    if result ~= 'done' then
        npc:chat(text('MESSAGE_HAVE_MUCH_MONEY'))
        return false
    end

    npc:chat(text('SCRIPT_LIB_NPC_6BBC69E9', money))
    return true
end

local function repair_unit_price(model)
    if model:attr(ITEM_ATTRIBUTE.EQUIPMENT) and not dragon_weapon.is_dragon_weapon(model:name()) then
        return model:repair_price()
    else
        return nil
    end
end

local function repair_price(item)
    local model = item:model()
    local unit_price = repair_unit_price(model)
    if unit_price ~= nil and model:durability() > item:durability() then
        return unit_price
    else
        return nil
    end
end

local function repair_entries(me, name)
    local entries = {}
    local owned = 0
    for _, items in ipairs({ me:items(), me:equipments() }) do
        for _, item in pairs(items) do
            if name == nil or item:model():name() == name then
                owned = owned + 1
                local price = repair_price(item)
                if price ~= nil then
                    table.insert(entries, { item, price })
                end
            end
        end
    end
    return entries, owned
end

function M.repair(me, npc, name)
    local model = nil
    if name ~= nil then
        model = name2item(name)
        if model == nil or not model:attr(ITEM_ATTRIBUTE.EQUIPMENT) then
            npc:chat(text('MESSAGE_REPAIR_INVALID_NAME'))
            return true
        end
    end

    local entries, owned = repair_entries(me, name)
    if model ~= nil and owned == 0 then
        npc:chat(text('MESSAGE_HAVE_NO_ITEM'))
    elseif model ~= nil and repair_unit_price(model) == nil then
        npc:chat(text('SCRIPT_LIB_NPC_B969644D', name))
    elseif model ~= nil and #entries == 0 then
        npc:chat(text('MESSAGE_ALREADY_REPAIRED'))
    elseif #entries == 0 then
        npc:chat(text('MESSAGE_NOT_ANY_REPAIRABLE'))
    else
        local result, price = me:repair(entries)
        if result == 'money' then
            npc:chat(text('MESSAGE_NOT_ENOUGH_MONEY'))
        elseif result ~= 'done' then
            npc:chat(text('MESSAGE_NOT_ANY_REPAIRABLE'))
        elseif price == 0 then
            npc:chat(text('SCRIPT_LIB_NPC_CD6AFCD0'))
        else
            npc:chat(text('SCRIPT_LIB_NPC_319D71C4', price))
        end
    end
    return true
end

function M.store_item(me, npc, name, count)
    local model = name2item(name)
    if model == nil then
        npc:chat(text('SCRIPT_LIB_NPC_300710BE'))
        return true
    end

    local item = me:item(name)
    if item == nil then
        npc:chat(text('MESSAGE_HAVE_NO_ITEM'))
        return true
    end

    if count == nil then
        count = item:count()
    end

    if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        if count <= 0 then
            npc:chat(text('SCRIPT_LIB_NPC_57176B0D'))
            return true
        end

        if count > item:count() then
            npc:chat(text('MESSAGE_NOT_ENOUGH_ITEM_COUNT'))
            return true
        end
    else
        count = 1
    end

    local result = me:store_item(item, count)
    if result == 'done' then
        if count > 1 then
            npc:chat(text('SCRIPT_LIB_NPC_5F5C32B2', name, count))
        else
            npc:chat(text('SCRIPT_LIB_NPC_F66FF2F1', name))
        end
    elseif result == 'lack_money' then
        npc:chat(text('MESSAGE_NOT_ENOUGH_MONEY'))
    elseif result == 'not_storable' then
        npc:chat(text('SCRIPT_LIB_NPC_EEB68F33', name))
    else
        npc:chat(text('SCRIPT_LIB_NPC_129F81B5'))
    end

    return true
end

function M.retrieve_item(me, npc, name, count)
    local model = name2item(name)
    if model == nil then
        npc:chat(text('SCRIPT_LIB_NPC_31F21E42'))
        return true
    end

    local item = me:stored_item(name)
    if item == nil then
        npc:chat(text('MESSAGE_NOT_DEPOSITED_THIS_ITEM'))
        return true
    end

    if count == nil then
        count = item:count()
    end

    if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        if count <= 0 then
            npc:chat(text('SCRIPT_LIB_NPC_EF85D28F'))
            return true
        end

        if count > item:count() then
            npc:chat(text('SCRIPT_LIB_NPC_FA1088ED'))
            return true
        end
    else
        count = 1
    end

    if model:attr(ITEM_ATTRIBUTE.BUNDLE) and count > me:item_free_space(model) then
        npc:chat(text('MESSAGE_ITEM_CANNOT_PICKUP_ANYMORE'))
        return true
    end

    if me:retrieve_item(item, count) == nil then
        npc:chat(text('SCRIPT_LIB_CASTLE_NPC_82119633'))
        return true
    end

    if count > 1 then
        npc:chat(text('SCRIPT_LIB_NPC_EE0E557F', name, count))
    else
        npc:chat(text('SCRIPT_LIB_NPC_AFC45E55', name))
    end

    return true
end

function M.sell(me, npc, model, count, pursuit)
    if not model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        count = 1
    end

    local name = model:name()
    local price = nil
    if pursuit ~= nil then
        price = pursuit_sell_price(pursuit, name)
    else
        price = npc:model():sell_price(name)
    end
    if price == nil then
        return false, '그런 물건은 안 팝니다.'
    end

    price = price * count
    local code = me:exchange({ money = price }, { item = { [name] = count } })
    if code == enum.exchange_result.LACK_COST then
        return false, '돈이 모자랍니다.'
    elseif code ~= enum.exchange_result.OK then
        return false, '더 이상 가질 수 없습니다.'
    end

    if count > 1 then
        return true, text('SCRIPT_LIB_NPC_4B081BF3', name, count, price)
    end
    return true, text('SCRIPT_LIB_CASTLE_NPC_CDEB9237', name, price)
end

function M.buy(me, npc, model, count, item)
    local name = model:name()
    local price = npc:model():buy_price(name)
    if price == nil then
        return false, '그런 물건은 안 삽니다.'
    end

    price = price * count
    local code = me:exchange({ item = { [item or name] = count } }, { money = price }, ITEM_DELETE_TYPE.SELL)
    if code == enum.exchange_result.LACK_CAPACITY then
        return false, '돈이 너무 많습니다.'
    elseif code ~= enum.exchange_result.OK then
        return false, '그만큼 가지고 있지 않습니다.'
    end

    if count > 1 then
        return true, text('SCRIPT_LIB_NPC_9D758A10', name, count, price)
    end
    return true, text('SCRIPT_LIB_NPC_6247F115', name, price)
end

function M.sell_item(me, npc, name, count)
    if count == 0 then
        return true
    end

    local model = name2item(name)
    if model == nil then
        return true
    end

    local ok, message = M.sell(me, npc, model, count)
    npc:chat(message)
    return ok
end

function M.buy_item(me, npc, name, count)
    if count == 0 then
        return true
    end

    local model = name2item(name)
    if model == nil then
        return true
    end

    if count == nil then
        count = M.count_item_by_name(me, name)
        if count == 0 then
            npc:chat(text('SCRIPT_LIB_NPC_F1A9EB98'))
            return false
        end
    end

    local ok, message = M.buy(me, npc, model, count)
    npc:chat(message)
    return ok
end

function M.sell_item_list(me, npc)
    local limit = 3
    local names = {}
    local overflow = false
    for _, sell in pairs(npc:model():sell()) do
        for _, pair in pairs(pursuit_sell(sell)) do
            local item, price = table.unpack(pair)
            if #names < limit then
                table.insert(names, item:name())
            else
                overflow = true
                break
            end
        end
    end

    if #names == 0 then
        return false
    end

    local message = table.concat(names, ", ")
    if overflow then
        npc:chat(text('SCRIPT_LIB_NPC_SELL_MANY', message))
    else
        npc:chat(text('SCRIPT_LIB_NPC_SELL', message))
    end
    return false
end

function M.buy_item_list(me, npc)
    local limit = 3
    local names = {}
    local overflow = false
    for _, pair in pairs(pursuit_buy(npc:model():buy())) do
        local item, price = table.unpack(pair)
        if #names < limit then
            table.insert(names, item:name())
        else
            overflow = true
            break
        end
    end

    local message = table.concat(names, ", ")
    if overflow then
        npc:chat(text('SCRIPT_LIB_NPC_BUY_MANY', message))
    else
        npc:chat(text('SCRIPT_LIB_NPC_BUY', message))
    end
    return false
end

function M.sell_item_price(me, npc, name)
    local price = npc:model():sell_price(name)
    if price == nil then
        npc:chat(text('MESSAGE_ITEM_NOT_SELL'))
        return false
    end

    npc:chat(text('SCRIPT_LIB_NPC_540B10F2', name, price))
    return false
end

function M.buy_item_price(me, npc, name)
    local price = npc:model():buy_price(name)
    if price == nil then
        npc:chat(text('MESSAGE_ITEM_NOT_BUY'))
        return false
    end

    npc:chat(text('SCRIPT_LIB_NPC_6F7D8B96', name, price))
    return false
end

function M.count_item_by_name(me, item_name)
    local total = 0
    local items = me:items()
    if items then
        for _, item in pairs(items) do
            if item:model():name() == item_name then
                total = total + item:count()
            end
        end
    end
    return total
end

function M.reissue_quest_item(me, npc, name, cost, cost_text)
    if me:has_items(name, 1) then
        return false
    end
    local sel, btn = me:list(npc,
        text('SCRIPT_LIB_NPC_97706BFB', name, cost_text),
        { '네, 여기 있습니다.', '아니오.' })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        return false
    end
    local code = me:exchange({ ['item'] = cost }, { ['item'] = { [name] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_LIB_NPC_89E1EB15', cost_text), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', name), { prev = false, next = false })
        return true
    end
    me:dialog(npc, text('SCRIPT_LIB_NPC_7B2A90F1'), { prev = false, next = false })
    return true
end

local function shop_continue(result)
    if result == nil then
        return false
    end
    if result == true then
        return true
    end
    return result == DIALOG_RESULT.NEXT
end

function M.shop(me, npc, config)
    local greeting = config.greeting or text('SCRIPT_NPC_107_B4DE106F')
    local menu = config.menu
    if menu == nil then
        return
    end

    while true do
        local labels = {}
        for i = 1, #menu do
            labels[i] = menu[i][1]
        end

        local selected, button = me:pursuit(npc, greeting, labels)
        if selected == nil or button == DIALOG_RESULT.QUIT then
            return
        end

        local entry = menu[selected]
        if entry == nil then
            return
        end

        if not shop_continue(entry[2](me, npc)) then
            return
        end
    end
end

function M.show_buy_menu(me, npc)
    local purchase_list = {}
    for i, pair in pairs(pursuit_buy(npc:model():buy())) do
        local item, price = table.unpack(pair)
        purchase_list[item:name()] = price
    end

    local slots = {}
    local items = {}
    local my_items = me:items()
    for slot, item in pairs(my_items) do
        local model = item:model()
        local name = model:name()
        if purchase_list[model:name()] ~= nil then
            table.insert(slots, slot)
            items[slot] = item
        end
    end

    ::NPC_BUY_DIALOG_000::
    local slot = me:slot(npc, text('SCRIPT_LIB_NPC_0FBFCCC7'), slots)
    if slot == nil then
        return DIALOG_RESULT.NEXT
    end

    local item = items[slot]
    if item == nil then
        return
    end
    local model = item:model()
    local price = purchase_list[model:name()]
    local count = 1
    if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        count = me:input(npc, text('SCRIPT_LIB_NPC_1B076D43'))
        if count == nil then
            goto NPC_BUY_DIALOG_000
        end

        count = math.tointeger(tonumber(count))
        if count == nil or count <= 0 then
            return me:dialog(npc, text('MESSAGE_TRADE_INVALID_COUNT'), { prev = false, next = true })
        end
    end
    price = price * count

    local message = nil
    if count > 1 then
        message = text('SCRIPT_LIB_NPC_E1042E2C', model:name(), count, price)
    else
        message = text('SCRIPT_LIB_NPC_FC1C799E', model:name(), price)
    end
    if me:menu(npc, message, { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }) == 1 then
        local ok, refusal = M.buy(me, npc, model, count, item)
        if not ok then
            return me:dialog(npc, refusal, { prev = false, next = true })
        end
    end
    return DIALOG_RESULT.NEXT
end

local function show_sell_catalog(me, npc, sell_id)
    local pursuit = sell_id
    if pursuit == nil then
        local sells = npc:model():sell()
        if #sells == 0 then
            pursuit = nil
        elseif #sells == 1 then
            pursuit = sells[1]
        else
            return DIALOG_RESULT.NEXT
        end
    end

    if pursuit == nil then
        return DIALOG_RESULT.NEXT
    end

    local list = pursuit_sell(pursuit)
    ::NPC_SELL_DIALOG_000::
    local selected = me:item(npc, text('SCRIPT_LIB_NPC_FB3CF65A'), list)
    if selected == nil then
        return
    end

    local pair = list[selected]
    if pair == nil then
        return
    end

    local count = 1
    local item = pair[1]
    if item == nil then
        return
    end

    if item:attr(ITEM_ATTRIBUTE.BUNDLE) then
        count = me:input(npc, text('SCRIPT_LIB_NPC_9AF9F5B9'))
        if count == nil then
            goto NPC_SELL_DIALOG_000
        end

        count = math.tointeger(tonumber(count))
        if count == nil or count <= 0 then
            return me:dialog(npc, text('MESSAGE_TRADE_INVALID_COUNT'), { prev = false, next = true })
        end
    end

    local _, message = M.sell(me, npc, item, count, pursuit)
    return me:dialog(npc, message, { prev = false, next = true })
end

function M.show_sell_menu(me, npc, categories)
    if categories ~= nil then
        local labels = {}
        for i = 1, #categories do
            labels[i] = categories[i][1]
        end

        local selected, button = me:pursuit(npc, text('SCRIPT_LIB_NPC_60854BDA'), labels)
        if selected == nil or button == DIALOG_RESULT.QUIT then
            return
        end

        local category = categories[selected]
        if category == nil then
            return
        end
        return show_sell_catalog(me, npc, category[2])
    end

    return show_sell_catalog(me, npc)
end

function M.repairable_slots(me)
    local items = me:items()
    local slots = {}
    local count = 0

    for slot, item in pairs(items) do
        if repair_price(item) ~= nil then
            slots[slot] = item
            count = count + 1
        end
    end

    if count == 0 then
        return nil
    end

    return slots
end



function M.show_repair_menu(me, npc)
    local items = M.repairable_slots(me)
    if items == nil then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_171C9929'), { prev = false, next = true })
    end

    local slots = {}
    for slot, item in pairs(items) do
        table.insert(slots, slot)
    end

    local selected = me:slot(npc, '무엇을 고치시겠습니까?', slots)
    if selected == nil then
        return DIALOG_RESULT.NEXT
    end

    local item = items[selected]
    if item == nil then
        return
    end
    local unit_price = repair_price(item)
    if unit_price == nil then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_171C9929'), { prev = false, next = true })
    end

    local entries = { { item, unit_price } }
    local price = me:repair_cost(entries)
    if price == nil then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_171C9929'), { prev = false, next = true })
    elseif price == 0 then
        me:repair(entries, 0)
        return me:dialog(npc, text('SCRIPT_LIB_NPC_2A22B675'))
    elseif me:menu(npc, text('SCRIPT_LIB_NPC_A0FD2813', price), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }) ~= 1 then
        return DIALOG_RESULT.NEXT
    else
        local result = me:repair(entries, price)
        if result == 'changed' then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_93C4B1A6'), { prev = false, next = true })
        elseif result == 'money' then
            return me:dialog(npc, text('MESSAGE_NOT_ENOUGH_MONEY'), { prev = false, next = true })
        elseif result ~= 'done' then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_171C9929'), { prev = false, next = true })
        else
            return DIALOG_RESULT.NEXT
        end
    end
end



function M.show_repair_all_menu(me, npc)
    local entries = repair_entries(me, nil)
    if #entries == 0 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_171C9929'), { prev = false, next = true })
    end

    local price = me:repair_cost(entries)
    if price == nil then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_171C9929'), { prev = false, next = true })
    elseif price == 0 then
        me:repair(entries, 0)
        return me:dialog(npc, text('SCRIPT_LIB_NPC_2A22B675'))
    elseif me:menu(npc, text('SCRIPT_LIB_NPC_12389082', price), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }) ~= 1 then
        return DIALOG_RESULT.NEXT
    else
        local result = me:repair(entries, price)
        if result == 'changed' then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_93C4B1A6'))
        elseif result == 'money' then
            return me:dialog(npc, text('MESSAGE_NOT_ENOUGH_MONEY'))
        elseif result ~= 'done' then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_171C9929'), { prev = false, next = true })
        else
            return me:dialog(npc, text('SCRIPT_LIB_NPC_46DAFF6A'))
        end
    end
end



function M.show_hold_money_menu(me, npc)
    local count = me:input(npc, text('SCRIPT_LIB_NPC_ADE4EE4D'))
    if count == nil then
        return DIALOG_RESULT.NEXT
    end

    count = math.tointeger(tonumber(count))
    if count == nil or count <= 0 then
        return me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_F8E21E1A'), { prev = false, next = true })
    end

    local result = me:deposit_money(count)
    if result == 'lack_money' then
        return me:dialog(npc, text('MESSAGE_NOT_ENOUGH_MONEY'), { prev = false, next = true })
    end
    if result ~= 'done' then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_06B061EC'), { prev = false, next = true })
    end

    return me:dialog(npc, text('SCRIPT_LIB_NPC_6641E889', count), { prev = false, next = true })
end



function M.show_hold_item_menu(me, npc)
    local slots = {}
    local items = {}
    local my_items = me:items()
    for slot, item in pairs(my_items) do
        local model = item:model()
        if model:storage_fee() ~= nil then
            table.insert(slots, slot)
            items[slot] = item
        end
    end

    local slot = me:slot(npc, '무엇을 맡기시겠습니까?', slots)
    if slot == nil then
        return DIALOG_RESULT.NEXT
    end

    local item = items[slot]
    if item == nil then
        return
    end
    local model = item:model()
    local count = 1
    if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        count = me:input(npc, text('SCRIPT_LIB_NPC_ADE4EE4D'))
        if count == nil then
            return DIALOG_RESULT.NEXT
        end

        count = math.tointeger(tonumber(count))
        if count == nil or count <= 0 then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_C9F9D949'), { prev = false, next = true })
        end

        if item:count() < count then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_5DC60CDB'), { prev = false, next = true })
        end
    end

    local storage_fee = model:storage_fee()
    if storage_fee > 0 then
        local selected = me:menu(npc, text('SCRIPT_LIB_NPC_5522BE9E', storage_fee), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') })
        if selected ~= 1 then
            return DIALOG_RESULT.NEXT
        end
    end

    local result = me:store_item(item, count)
    if result == 'done' then
        if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_D58EDA40', model:name(), count), { prev = false, next = true })
        else
            return me:dialog(npc, text('SCRIPT_LIB_NPC_F66FF2F1', model:name()),
                { prev = false, next = true })
        end
    elseif result == 'lack_money' then
        return me:dialog(npc, text('MESSAGE_NOT_ENOUGH_MONEY'))
    else
        return me:dialog(npc, text('MESSAGE_CANNOT_DEPOSITE_MORE'), { prev = false, next = true })
    end
end



function M.show_return_money_menu(me, npc)
    local deposited_money = me:deposited_money()
    if deposited_money <= 0 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_8BAA1523'), { prev = false, next = true })
    end

    local count = me:input(npc, text('SCRIPT_LIB_NPC_6A3DE8D0', deposited_money))
    if count == nil then
        return DIALOG_RESULT.NEXT
    end

    count = math.tointeger(tonumber(count))
    if count == nil or count <= 0 then
        return me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_F8E21E1A'), { prev = false, next = true })
    end

    local result = me:withdraw_money(count)
    if result == 'lack_deposited' then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_5ECD877A'), { prev = false, next = true })
    end
    if result ~= 'done' then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_C775162A'), { prev = false, next = true })
    end

    return me:dialog(npc, text('SCRIPT_LIB_NPC_6BBC69E9', count), { prev = false, next = true })
end



function M.show_return_item_menu(me, npc)
    local list = {}
    local entries = {}
    for _, stored_item in pairs(me:stored_item()) do
        local model = stored_item:model()
        local count = stored_item:count()
        table.insert(list, { model, count })
        table.insert(entries, stored_item)
    end

    local selected = me:item(npc, '제가 맡고 있는 물건들입니다. 무엇을 찾으시겠습니까?', list)
    if selected == nil then
        return
    end

    local stored_item = entries[selected]
    if stored_item == nil then
        return DIALOG_RESULT.NEXT
    end
    local model = stored_item:model()
    local count = 1
    if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        if stored_item:count() > 1 then
            count = me:input(npc, text('SCRIPT_LIB_NPC_8B4DAB58'))
            if count == nil then
                return DIALOG_RESULT.NEXT
            end
        else
            count = 1
        end

        count = math.tointeger(tonumber(count))
        if count == nil or count <= 0 then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_C9F9D949'), { prev = false, next = true })
        end

        if stored_item:count() < count then
            return me:dialog(npc, text('SCRIPT_LIB_NPC_FA1088ED'), { prev = false, next = true })
        end

        if count > me:item_free_space(model) then
            return me:dialog(npc, text('MESSAGE_ITEM_CANNOT_PICKUP_ANYMORE'), { prev = false, next = true })
        end
    end

    if me:retrieve_item(stored_item, count) == nil then
        return me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_82119633'), { prev = false, next = true })
    end

    if model:attr(ITEM_ATTRIBUTE.BUNDLE) and count > 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_FE2F31BA', model:name(), count), { prev = false, next = true })
    else
        return me:dialog(npc, text('SCRIPT_LIB_NPC_AFC45E55', model:name()), { prev = false, next = true })
    end
end

function M.show_rename_weapon_menu(me, npc)
    local slots = {}
    local items = {}
    for slot, item in pairs(me:items()) do
        local model = item:model()
        if model:attr(ITEM_ATTRIBUTE.WEAPON) and model:rename_price() ~= nil then
            table.insert(slots, slot)
            items[slot] = item
        end
    end

    ::NPC_RENAME_WEAPON_DIALOG_001::
    local slot = me:slot(npc, '어떤 장비에 별칭을 부여하시겠어요?', slots)
    if slot == nil then
        return DIALOG_RESULT.NEXT
    end

    local weapon = items[slot]
    if weapon == nil then
        return
    end
    ::NPC_RENAME_WEAPON_DIALOG_002::
    local name = me:input(npc, text('SCRIPT_LIB_NPC_606BF2DD'))
    if name == nil then
        goto NPC_RENAME_WEAPON_DIALOG_001
    end

    local price = weapon:model():rename_price()
    if price > 0 then
        if me:menu(npc, text('SCRIPT_LIB_NPC_31B3B21F', price), { text('MESSAGE_YES_CASUAL'), text('MESSAGE_NO') }) ~= 1 then
            return DIALOG_RESULT.NEXT
        end
    end

    local renamed, reason = me:rename_weapon(weapon, name)
    if renamed == nil then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_2F1D096D'), { prev = false, next = true })
    elseif renamed then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_DD157F24', weapon:model():name(), name),
            { prev = false, next = true })
    elseif reason == 'money' then
        return me:dialog(npc, text('MESSAGE_MARKETPLACE_INSUFFICIENT_MONEY'), { prev = false, next = true })
    elseif reason == 'short' then
        me:dialog(npc, text('MESSAGE_WEAWPON_NAME_TOO_SHORT'), { prev = false, next = true })
    elseif reason == 'long' then
        me:dialog(npc, text('MESSAGE_WEAPON_NAME_TOO_LONG'), { prev = false, next = true })
    else
        me:dialog(npc, text('SCRIPT_LIB_NPC_0AF0F218', name), { prev = false, next = true })
    end
    goto NPC_RENAME_WEAPON_DIALOG_002
end

-- Dialog button convention:
--   After any dialog builtin, check DIALOG_RESULT.QUIT first → full exit (return).
--   0x2F (pursuit/menu/spell/item/slot): client TOP sends C2S 0x43 (object re-click);
--     server releases the waiting dialog and restarts on_click — do not handle TOP in script.
--   0x30 (dialog/list/input_ext): PREV = previous step, QUIT = exit.
--   After QUIT (or PREV), selected is never nil — do not write `or selected == nil`.
function M.basic_class(me, npc, class, spells)
    local SPELL_DONE_MSG = '수행의 길은 끝이 없는 법. 언제라도 어려운 일이 있으면 나를 찾아오도록 하게.'
    ::NPC_BASIC_CLASS_000::
    local level = me:level()
    local class_name = class2name(class)
    if me:class() == class then
        local selected, menu_btn = me:menu(npc, '험난한 길을 걷는 수행자여, 무슨 일로 저를 찾으셨소?',
            { '마법 알아보기', '마법 배우기', '마법 지우기', '칭호 받기' })
        if menu_btn == DIALOG_RESULT.QUIT then
            return
        end
        if selected == 1 then
            local learned_spells = {}
            for _, spell in pairs(me:spells()) do
                learned_spells[spell:model():name()] = spell
            end

            local preview = {}
            for name, spell in pairs(spells) do
                if learned_spells[name] == nil and spell.level < level + 5 then
                    table.insert(preview, name)
                end
            end

            if #preview == 0 then
                if me:dialog(npc, text('SCRIPT_LIB_NPC_89446C62'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_BASIC_CLASS_000
            end

            table.sort(preview, function(a, b) return spells[a].level < spells[b].level end)
            local selected, button = me:pursuit(npc, '자네 수준이라면 이런 마법들을 알아볼 수 있겠군', preview)
            if selected == nil or button == DIALOG_RESULT.QUIT then
                return
            end

            local name = preview[selected]
            if name == nil then
                return
            end
            local spell = spells[name]
            if me:dialog(npc, text('SCRIPT_LIB_NPC_SPELL_DESC', name, spell.desc), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end

            local material = {}
            for _, m in pairs(spell.material) do
                local mat_name = m['name']
                local count = m['count']
                if mat_name == '금전' then
                    table.insert(material, text('SCRIPT_LIB_NPC_2DA587A3', mat_name, count))
                else
                    table.insert(material, text('MESSAGE_ITEM_NAME_COUNT', mat_name, count))
                end
            end

            if me:dialog(npc, text('SCRIPT_LIB_NPC_471C8FF1', name, table.concat(material, ', ')), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_BASIC_CLASS_000
        elseif selected == 2 then
            local learned_spells = {}
            for _, spell in pairs(me:spells()) do
                learned_spells[spell:model():name()] = spell
            end

            local preview = {}
            for name, spell in pairs(spells) do
                if learned_spells[name] == nil and spell.level <= level then
                    table.insert(preview, name)
                end
            end

            if #preview == 0 then
                if me:dialog(npc, text('SCRIPT_LIB_NPC_89446C62'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_BASIC_CLASS_000
            end

            table.sort(preview, function(a, b) return spells[a].level < spells[b].level end)
            local selected, button = me:pursuit(npc, '자네 수준이라면 이런 마법들을 배울 수 있겠군', preview)
            if selected == nil or button == DIALOG_RESULT.QUIT then
                return
            end

            local name = preview[selected]
            if name == nil then
                return
            end
            local spell = spells[name]
            if me:dialog(npc, text('SCRIPT_LIB_NPC_SPELL_DESC', name, spell.desc), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end

            local material = {}
            for _, m in pairs(spell.material) do
                if m.name == '금전' then
                    table.insert(material, text('SCRIPT_LIB_NPC_2DA587A3', m.name, m.count))
                else
                    table.insert(material, text('MESSAGE_ITEM_NAME_COUNT', m.name, m.count))
                end
            end

            local confirm, confirm_btn = me:pursuit(npc,
                text('SCRIPT_LIB_NPC_4D11C9CE', name, table.concat(material, ', ')),
                { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if confirm_btn == DIALOG_RESULT.QUIT then
                return
            end

            if confirm ~= 1 then
                if me:dialog(npc, text('SCRIPT_LIB_NPC_885230B6'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_BASIC_CLASS_000
            end

            local cost = { ['item'] = {}, ['money'] = 0 }
            for _, m in pairs(spell.material) do
                if m.name == '금전' then
                    cost['money'] = cost['money'] + m.count
                else
                    cost['item'][m.name] = (cost['item'][m.name] or 0) + m.count
                end
            end

            local code = me:exchange(cost, { ['spell'] = { name } })
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_COST then
                if me:dialog(npc, text('SCRIPT_LIB_NPC_A2BC64DC'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_BASIC_CLASS_000
            else
                me:menu(npc, SPELL_DONE_MSG, {})
                return
            end
        elseif selected == 3 then
            local slot, button = me:spell(npc, '지금 네가 지울 수 있는 마법은 다음과 같단다. 다시 한 번 심사 숙고 하고 지우도록 하여라.')
            if button == DIALOG_RESULT.QUIT then
                return
            end

            me:rmspell(slot)
            me:menu(npc, SPELL_DONE_MSG, {})
            return
        elseif selected == 4 then
            local title = me:input(npc, text('SCRIPT_LIB_NPC_87E0B4AB'),
                { top = text('SCRIPT_LIB_NPC_2C21F4BC'), bottom = text('SCRIPT_LIB_NPC_D6951045'), maxlen = 10, prev = true })
            if title == DIALOG_RESULT.QUIT then
                return
            end
            if title == DIALOG_RESULT.PREV then
                goto NPC_BASIC_CLASS_000
            end
            if type(title) ~= 'string' or title == '' then
                if me:dialog(npc, text('SCRIPT_LIB_NPC_8CF30C7C'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_BASIC_CLASS_000
            end

            local confirm, confirm_btn = me:pursuit(npc, '그 칭호로 바꾸려면 금전 5000전을 바쳐야 하느니라. 네 소원을 이루겠느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if confirm_btn == DIALOG_RESULT.QUIT then
                return
            end
            if confirm ~= 1 then
                goto NPC_BASIC_CLASS_000
            end

            if me:dialog(npc, text('SCRIPT_LIB_NPC_66FBDB59'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:consume({ money = 5000 }) ~= true then
                if me:dialog(npc, text('SCRIPT_LIB_NPC_D2914DCE'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_BASIC_CLASS_000
            end
            if me:title(title) == false then
                me:exchange({}, { money = 5000 })
                if me:dialog(npc, text('SCRIPT_LIB_NPC_8CF30C7C'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_BASIC_CLASS_000
            end
            if me:dialog(npc, text('SCRIPT_LIB_NPC_6815EB8C'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_BASIC_CLASS_000
        end
    else
        local job_sel, menu_btn = me:menu(npc, '험난한 길을 걷는 수행자여, 무슨 일로 저를 찾으셨소?', { class_name .. '직업가지기' })
        if menu_btn == DIALOG_RESULT.QUIT then
            return
        end
        if job_sel == 1 then
            if me:class() ~= CLASS.NONE then
                me:dialog(npc, text('SCRIPT_LIB_NPC_BFDA046E'))
                return
            end

            if level < 5 then
                me:dialog(npc, text('SCRIPT_LIB_NPC_02402029'))
                return
            end
            ::NPC_BASIC_CLASS_001::
            local button = me:dialog(npc, text('SCRIPT_LIB_NPC_2FEC0017', class_name), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_BASIC_CLASS_002::
            local selected, button = me:pursuit(npc, '첫째로, 하늘에서 굽어보고 계신 천제(天帝) 앞에 복종을 맹세하겠느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if selected ~= 1 then
                goto NPC_BASIC_CLASS_STOP
            end
            ::NPC_BASIC_CLASS_003::
            selected, button = me:pursuit(npc, '둘째로, 험난한 ' .. class_name .. '수련의 길에 너의 평생을 바칠 것을 맹세하겠느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if selected ~= 1 then
                goto NPC_BASIC_CLASS_STOP
            end
            ::NPC_BASIC_CLASS_004::
            selected, button = me:pursuit(npc, '셋째로, 불의를 보고 그냥 지나치지 않을 것을 맹세하겠느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if selected ~= 1 then
                goto NPC_BASIC_CLASS_STOP
            end
            ::NPC_BASIC_CLASS_005::
            selected, button = me:pursuit(npc, '훌륭하군. 그렇다면, 지금까지의 맹세를 증명하기 위해 도토리를 10개 바치거라.', { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if selected ~= 1 then
                goto NPC_BASIC_CLASS_STOP
            else
                local item = me:item('도토리')
                if item == nil then
                    goto NPC_BASIC_CLASS_STOP
                elseif item:count() < 10 then
                    goto NPC_BASIC_CLASS_STOP
                else
                    if not me:rmitem('도토리', 10) then
                        goto NPC_BASIC_CLASS_STOP
                    end
                    me:class(class)
                    if me:dialog(npc, text('SCRIPT_LIB_NPC_72636E65', class_name), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end

                    if me:dialog(npc, text('SCRIPT_LIB_NPC_614919ED'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                    goto NPC_BASIC_CLASS_000
                end
            end

            ::NPC_BASIC_CLASS_STOP::
            me:dialog(npc, text('SCRIPT_LIB_NPC_02402029'))
        end
    end
end

local PROMOTION_ITEMS = {
    [0] = { { name = '팔괘', count = 1 } },
    [1] = { { name = '수룡의비늘', count = 1 }, { name = '화룡의비늘', count = 1 } },
    [2] = { { name = '천성현의증표', count = 1 } },
    [3] = { { name = '반고의심장', count = 1 } },
}

local PROMOTION_STATS = {
    [CLASS.WARRIOR] = {
        [0] = { min_hp = 70000, min_mp = 0 },
        [1] = { min_hp = 200000, min_mp = 0 },
        [2] = { min_hp = 600000, min_mp = 0 },
        [3] = { min_hp = 1400000, min_mp = 0 },
    },
    [CLASS.ROGUE] = {
        [0] = { min_hp = 65000, min_mp = 0 },
        [1] = { min_hp = 220000, min_mp = 0 },
        [2] = { min_hp = 600000, min_mp = 0 },
        [3] = { min_hp = 1400000, min_mp = 0 },
    },
    [CLASS.MAGE] = {
        [0] = { min_hp = 30000, min_mp = 20000 },
        [1] = { min_hp = 150000, min_mp = 100000 },
        [2] = { min_hp = 300000, min_mp = 500000 },
        [3] = { min_hp = 650000, min_mp = 900000 },
    },
    [CLASS.POET] = {
        [0] = { min_hp = 25000, min_mp = 25000 },
        [1] = { min_hp = 80000, min_mp = 70000 },
        [2] = { min_hp = 250000, min_mp = 250000 },
        [3] = { min_hp = 600000, min_mp = 750000 },
    },
}

local PROMOTION_SKILL_EXP = 50000000

local PROMOTION_SKILLS = {
    [CLASS.WARRIOR] = {
        [1] = { '백호참' },
        [2] = { '어검술', '진백호령' },
        [3] = { '초혼비무', '쇄혼비무', '포효검황' },
        [4] = { '혈겁만파', "극'백호참", '운공체식' },
    },
    [CLASS.ROGUE] = {
        [1] = { '백호검무' },
        [2] = { '이기어검' },
        [3] = { '기문방술', '무형검' },
        [4] = { '분혼경천', '파천검무', '개혈체식' },
    },
    [CLASS.MAGE] = {
        [1] = { '태양의기원' },
        [2] = { '삼매진화', '호체주술' },
        [3] = { '마기지체', '지폭지술', '노도성황', '환기' },
        [4] = { '폭류유성', '현자의기원', '만파지독', "탈명사식'지" },
    },
    [CLASS.POET] = {
        [1] = { '백호의희원' },
        [2] = { '반탄공', '신령의기원' },
        [3] = { "백호의희원'첨", '신령지익', '파력무참', '환군마술' },
        [4] = { "신령의기원'첨", '봉황의기원', '귀염추혼소' },
    },
}

local function promotion_has_spell(me, spell_name)
    for _, spell in pairs(me:spells() or {}) do
        if spell:model():name() == spell_name then
            return true
        end
    end
    return false
end

function M.promotion_skills(me, npc, class)
    if me:class() ~= class then
        me:dialog(npc, text('SCRIPT_LIB_NPC_C4985E49'), { prev = false, next = true })
        return
    end
    local tier_sel, tier_btn = me:pursuit(npc, '안녕하세요. 어떻게 오셨나요?', {
        '1차 승급기술', '2차 승급기술', '3차 승급기술', '4차 승급기술',
    })
    if tier_sel == nil or tier_btn == DIALOG_RESULT.QUIT then
        return
    end
    local tier = tier_sel
    if tier < 1 or tier > 4 then
        return
    end
    local required = tier - 1
    if tier == 4 then
        required = 4
    end
    if me:promotion() < required then
        me:dialog(npc, text('SCRIPT_LIB_NPC_813F85AD', tier), { prev = false, next = true })
        return
    end
    local spells = PROMOTION_SKILLS[class] and PROMOTION_SKILLS[class][tier]
    if not spells or #spells == 0 then
        me:dialog(npc, text('SCRIPT_LIB_NPC_6BF96CD4'), { prev = false, next = true })
        return
    end
    local selected, skill_btn = me:pursuit(npc, '안녕하세요. 어떤 기술을 배울래요?', spells)
    if selected == nil or skill_btn == DIALOG_RESULT.QUIT then
        return
    end
    local spell_name = spells[selected]
    if spell_name == nil then
        return
    end
    if me:dialog(npc, text('SCRIPT_LIB_NPC_D1754B16', spell_name), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end
    if promotion_has_spell(me, spell_name) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_F53D057F'), { prev = false, next = true })
        return
    end
    local code = me:exchange({ ['exp'] = PROMOTION_SKILL_EXP }, { ['spell'] = { spell_name } })
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = true })
    elseif code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_LIB_NPC_851FF6BD'), { prev = false, next = true })
    else
        me:dialog(npc, text('SCRIPT_LIB_NPC_539943F8', spell_name), { prev = false, next = true })
    end
end

local PROMOTION_CLOTHES_ITEMS = {
    [CLASS.WARRIOR] = { [GENDER.MALE] = '검황의영혼', [GENDER.FEMALE] = '검황의심장' },
    [CLASS.ROGUE]   = { [GENDER.MALE] = '귀검의영혼', [GENDER.FEMALE] = '귀검의심장' },
    [CLASS.MAGE]    = { [GENDER.MALE] = '현인의영혼', [GENDER.FEMALE] = '현인의심장' },
    [CLASS.POET]    = { [GENDER.MALE] = '진인의영혼', [GENDER.FEMALE] = '진인의심장' },
}

function M.promotion_clothes(me, npc, class)
    if me:class() ~= class then
        me:dialog(npc, text('SCRIPT_LIB_NPC_C4985E49'), { prev = false, next = true })
        return
    end
    if me:promotion() < 3 then
        me:dialog(npc, text('SCRIPT_LIB_NPC_32FE413A'), { prev = false, next = true })
        return
    end
    local items_by_gender = PROMOTION_CLOTHES_ITEMS[class]
    local item_name = items_by_gender and items_by_gender[me:gender()]
    if not item_name then
        me:dialog(npc, text('SCRIPT_LIB_NPC_6FC37119'), { prev = false, next = true })
        return
    end
    if me:has_items(item_name, 1) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_AACC6B23'), { prev = false, next = true })
        return
    end

    local equipments = me:equipments()
    if equipments[EQUIPMENT_PARTS.ARMOR] and equipments[EQUIPMENT_PARTS.ARMOR]:model():name() == item_name then
        me:dialog(npc, text('SCRIPT_LIB_NPC_AACC6B23'), { prev = false, next = true })
        return
    end

    if me:mkitem(item_name, 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', item_name), { prev = false, next = true })
        return
    end
    me:dialog(npc, text('SCRIPT_LIB_NPC_539943F8', item_name), { prev = false, next = true })
end

local PROMOTION_WEAPONS = {
    [CLASS.WARRIOR] = '검성기검',
    [CLASS.ROGUE]   = '태성태도',
    [CLASS.MAGE]    = '현자금봉',
    [CLASS.POET]    = '진선역봉',
}

local PROMOTION_WEAPON_GOLD = 5000000

local CLASS_NAME_FALLBACK = {
    [CLASS.WARRIOR] = '전사',
    [CLASS.ROGUE]   = '도적',
    [CLASS.MAGE]    = '주술사',
    [CLASS.POET]    = '도사',
}

local function owns_named_item(me, item_name, part)
    if me:has_items(item_name, 1) then
        return true
    end
    local equipments = me:equipments()
    local equipped = equipments[part]
    if equipped and equipped:model():name() == item_name then
        return true
    end
    return false
end

function M.promotion_weapon(me, npc, class)
    if me:class() ~= class then
        me:dialog(npc, text('SCRIPT_LIB_NPC_C4985E49'), { prev = false, next = true })
        return
    end
    if me:promotion() < 4 then
        me:dialog(npc, text('SCRIPT_LIB_NPC_F87D1C1D'), { prev = false, next = true })
        return
    end
    local weapon_name = PROMOTION_WEAPONS[class]
    if not weapon_name then
        me:dialog(npc, text('SCRIPT_LIB_NPC_C9AB03CB'), { prev = false, next = true })
        return
    end
    if owns_named_item(me, weapon_name, EQUIPMENT_PARTS.WEAPON) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_714CC8AC', weapon_name), { prev = false, next = true })
        return
    end
    local selected, button = me:pursuit(npc,
        '천상계에서 하사한 물품을 잃어버린 잘못으로 500만전을 바치면 그 잘못을 뉘우쳐, 새로이 무기를 드리도록 하겠습니다.\n\n시주를 하고 무기를 받으시겠습니까?',
        { '네', '아뇨' })
    if button == DIALOG_RESULT.QUIT or selected ~= 1 then
        return
    end
    if owns_named_item(me, weapon_name, EQUIPMENT_PARTS.WEAPON) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_714CC8AC', weapon_name), { prev = false, next = true })
        return
    end
    if me:promotion() < 4 then
        me:dialog(npc, text('SCRIPT_LIB_NPC_F87D1C1D'), { prev = false, next = true })
        return
    end
    local code = me:exchange({ ['money'] = PROMOTION_WEAPON_GOLD }, { ['item'] = { [weapon_name] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_LIB_NPC_E0E300E2'), { prev = false, next = true })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', weapon_name), { prev = false, next = true })
        return
    end
    me:dialog(npc, text('SCRIPT_LIB_NPC_FA2320A8'), { prev = false, next = true })
end

function M.promotion_4th(me, npc, take_heart, quest_obj)
    local class = me:class()
    local stats = PROMOTION_STATS[class] and PROMOTION_STATS[class][3]
    local next_name = class2name(class, 4)
    if not stats or not next_name then
        me:dialog(npc, text('SCRIPT_LIB_NPC_E1B28A41'), { prev = false, next = false })
        return false
    end
    local choice = me:list(npc,
        text('SCRIPT_LIB_NPC_ADCAD11F', next_name),
        { '예', '아뇨' })
    if choice == nil or choice ~= 1 then
        return false
    end
    if me:promotion() ~= 3 or me:level() < 99 or me:base_hp() < stats.min_hp or me:base_mp() < stats.min_mp then
        if me:promotion() ~= 3 then
            me:dialog(npc, text('SCRIPT_LIB_NPC_32FE413A'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_LIB_NPC_80F67033'), { prev = false, next = false })
        end
        return false
    end
    if take_heart and not me:rmitem('반고의심장', 1, ITEM_DELETE_TYPE.GIVE) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_78D5029D'), { prev = false, next = false })
        return false
    end
    me:promotion(4)
    if quest_obj and not quest_obj:completed() then
        quest_obj:complete()
    end
    broadcast(text('SCRIPT_LIB_NPC_4A73EFAC', me:name(), next_name),
        MESSAGE_TYPE.WORLD, BROADCAST_TYPE.WORLD)
    me:dialog(npc, text('SCRIPT_LIB_NPC_8891F67E'), { prev = false, next = false })
    return true
end

function M.promotion_master(me, npc, class)
    local class_name = class2name(me:class(), me:promotion())
    if not class_name then
        class_name = CLASS_NAME_FALLBACK[class] or '평민'
    end
    local sel, btn = me:pursuit(npc, '안녕하세요. 어떻게 오셨나요?', {
        text('SCRIPT_LIB_NPC_EA9F6A28', class_name),
        text('SCRIPT_LIB_NPC_F065432F'),
        text('SCRIPT_LIB_NPC_F1B424D8'),
        text('SCRIPT_LIB_NPC_0E9D657B'),
    })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 1 then
        if me:class() ~= class or me:promotion() >= 4 then
            me:dialog(npc, text('SCRIPT_LIB_NPC_C4985E49'), { prev = false, next = false })
        elseif me:promotion() == 3 then
            me:dialog(npc, text('SCRIPT_LIB_NPC_04404354'), { prev = false, next = false })
        else
            M.promotion(me, npc, class)
        end
    elseif sel == 2 then
        M.promotion_skills(me, npc, class)
    elseif sel == 3 then
        M.promotion_clothes(me, npc, class)
    elseif sel == 4 then
        M.promotion_weapon(me, npc, class)
    end
end

function M.promotion(me, npc, class)
    if me:class() ~= class then
        me:dialog(npc, text('SCRIPT_LIB_NPC_C4985E49'), { prev = false, next = true })
        return
    end
    local from_promotion = me:promotion()
    if from_promotion >= 3 then
        me:dialog(npc, text('SCRIPT_LIB_NPC_C4985E49'), { prev = false, next = true })
        return
    end
    local stats = PROMOTION_STATS[class] and PROMOTION_STATS[class][from_promotion]
    local items = PROMOTION_ITEMS[from_promotion]
    if not stats or not items then
        me:dialog(npc, text('SCRIPT_LIB_NPC_F0642833', from_promotion + 2), { prev = false, next = true })
        return
    end
    if me:level() < 99 then
        me:dialog(npc, text('SCRIPT_LIB_NPC_80F67033'), { prev = false, next = true })
        return
    end
    if me:base_hp() < stats.min_hp or me:base_mp() < stats.min_mp then
        me:dialog(npc, text('SCRIPT_LIB_NPC_80F67033'), { prev = false, next = true })
        return
    end
    if me:dialog(npc, text('SCRIPT_LIB_NPC_E7A01602', class2name(class, 0), npc:model():name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end
    local next_name = class2name(class, from_promotion + 1)
    if not next_name then
        return
    end
    local selected, button = me:pursuit(npc,
        text('SCRIPT_LIB_NPC_F025E10B', next_name),
        { '네, 모든 준비가 끝났습니다.', '나중에 다시 오지요.' })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if selected ~= 1 then
        return
    end
    local cost = {}
    for _, it in ipairs(items) do
        cost[it.name] = (cost[it.name] or 0) + it.count
    end
    if not me:rmitem(cost, ITEM_DELETE_TYPE.GIVE) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_AE62D41C'), { prev = false, next = true })
        return
    end
    me:promotion(from_promotion + 1)
    broadcast(text('SCRIPT_LIB_NPC_4A73EFAC', me:name(), next_name),
        MESSAGE_TYPE.WORLD, BROADCAST_TYPE.WORLD)
    me:dialog(npc, text('SCRIPT_LIB_NPC_8891F67E'), { prev = false, next = true })
end

function M.revive_oath(me, npc)
    if me:state() ~= STATE.GHOST then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_51064177'))
    end

    if me:menu(npc, '생명의 소중함을 그렇게 일러왔거늘... 앞으로돋 사소한 일에 목숨을걸지 않으리라고 내가 어떻게 믿을 수 있겠느냐? 또 생명을 잃고 나를 찾아오지 않겠다고 맹세할 수 있겠느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_EC532734'))
    end

    if me:menu(npc, '싸움은 싸움을 부르고, 피는 반드시 피를 보게 되느니라. 이번의 죽음도 네 책임이라는 것을 진심으로 느끼고 반성하고 있느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_EC532734'))
    end

    if me:menu(npc, '그렇다면 잃은 물건과 경험치도 다 네 욕심에서 비롯되었음을 인정하겠느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_EC532734'))
    end

    if me:menu(npc, '네가 새로 생명을 얻게 되더라도 절대로 무고한 생명을 해치지 않을 것을 맹세하느냐?', { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_EC532734'))
    end

    me:dialog(npc, text('SCRIPT_LIB_NPC_D6B8CF83'))
    me:revive()
end

function M.boss_challenge_gate(me, npc)
    local button = me:dialog(npc, text('SCRIPT_LIB_NPC_89632B99'), { prev = false, next = false })
    if button == DIALOG_RESULT.QUIT then
        return
    end
end

function M.yut_game(me, npc)
    local YUT_COST = 10

    local function yut_result()
        local r = math.random(1, 16)
        if r == 1 then
            return '도', false
        elseif r >= 2 and r <= 4 then
            return '개', false
        elseif r >= 5 and r <= 10 then
            return '걸', false
        elseif r >= 11 and r <= 14 then
            return '윷', true
        elseif r == 15 then
            return '모', true
        else
            return '빽도', false
        end
    end

    if me:consume({ money = YUT_COST }) ~= true then
        npc:chat(text('SCRIPT_LIB_NPC_47862C34', npc:model():name(), me:name()))
        return
    end

    local pae, again = yut_result()
    local plus = again and ' 한 번 더 던지세요.' or ''
    npc:chat(text('SCRIPT_LIB_NPC_1B25F804', npc:model():name(), me:name(), pae, plus))
end

function M.nakrang_intro(me, npc)
    local quest = require('lib.quest')
    local q = me:quest(quest.QUEST_NAKRANG_INTRO)
    local already_got = (q ~= nil and q:completed())
    if already_got then
        me:dialog(npc, text('SCRIPT_LIB_NPC_03ECCE63'),
            { prev = false, next = false })
        return
    end

    local btn
    ::nakrang_intro_1::
    btn = me:dialog(npc, me:name() .. '님, 안녕하세요?\n바람의나라에 오신 것을\n환영합니다!!!', { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::nakrang_intro_2::
    btn = me:dialog(npc, text('SCRIPT_LIB_NPC_FDE165B6'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto nakrang_intro_1
    end
    ::nakrang_intro_3::
    btn = me:dialog(npc, text('SCRIPT_LIB_NPC_79059E3E'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto nakrang_intro_2
    end
    ::nakrang_intro_4::
    btn = me:dialog(npc, text('SCRIPT_LIB_NPC_186B13EA'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto nakrang_intro_3
    end

    if q == nil then
        q = me:start_quest(quest.QUEST_NAKRANG_INTRO)
        if q == nil then
            me:dialog(npc, text('SCRIPT_LIB_NPC_EF45013E'))
            return
        end
    end
    q:complete()
    local item = me:mkitem('낙랑의두루마리1', 1)
    me:dialog(item, text('SCRIPT_LIB_NPC_37EF4189'), { prev = false, next = false })
end

return M
