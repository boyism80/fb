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

local function pick_typed(me, npc, name, models)
    local option = { locale = locale() }
    local found = {}
    local seen = {}
    for _, model in ipairs(models) do
        if seen[model:id()] == nil and model:named(name, option) then
            seen[model:id()] = true
            table.insert(found, model)
        end
    end

    if #found == 0 then
        return name2item(name, option), false
    elseif #found == 1 then
        return found[1], true
    else
        local labels = {}
        for _, model in ipairs(found) do
            table.insert(labels, text('SCRIPT_LIB_NPC_PICK_ITEM_LABEL', model:name(), model:id()))
        end
        local sel = me:list(npc, text('SCRIPT_LIB_NPC_PICK_ITEM'), labels)
        if sel == nil or found[sel] == nil then
            return false, false
        end
        return found[sel], true
    end
end

local function held_models(me)
    local models = {}
    for _, item in pairs(me:items()) do
        table.insert(models, item:model())
    end
    return models
end

local function stored_models(me)
    local models = {}
    for _, item in ipairs(me:stored_item()) do
        table.insert(models, item:model())
    end
    return models
end

local function sold_models(npc)
    local models = {}
    for _, sell in pairs(npc:model():sell()) do
        for _, pair in pairs(pursuit_sell(sell)) do
            table.insert(models, pair[1])
        end
    end
    return models
end

local function sold_pursuit(npc, model)
    for _, pursuit in pairs(npc:model():sell()) do
        if pursuit_sell_price(pursuit, model) ~= nil then
            return pursuit
        end
    end
    return nil
end

local function bought_models(npc)
    local models = {}
    for _, pair in pairs(pursuit_buy(npc:model():buy())) do
        table.insert(models, pair[1])
    end
    return models
end

function M.store_item_count(me, npc, name)
    local model, owned = pick_typed(me, npc, name, stored_models(me))
    if not model then
        return true
    end

    local item = owned and me:stored_item(model) or nil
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
    local model, owned = pick_typed(me, npc, from, held_models(me))
    if not model then
        return true
    end

    if model:attr(ITEM_ATTRIBUTE.WEAPON) == false then
        npc:chat(text('SCRIPT_LIB_NPC_814C5057', model:name()))
        return true
    end

    local weapon = owned and me:item(model) or nil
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
    if model:attr(ITEM_ATTRIBUTE.EQUIPMENT) and not dragon_weapon.is_dragon_weapon(model) then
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
            if name == nil or item:model():named(name, { locale = locale() }) then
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
        model = name2item(name, { locale = locale() })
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
    local model, owned = pick_typed(me, npc, name, held_models(me))
    if model == false then
        return true
    end
    if model == nil then
        npc:chat(text('SCRIPT_LIB_NPC_300710BE'))
        return true
    end

    local item = owned and me:item(model) or nil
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
    local model, owned = pick_typed(me, npc, name, stored_models(me))
    if model == false then
        return true
    end
    if model == nil then
        npc:chat(text('SCRIPT_LIB_NPC_31F21E42'))
        return true
    end

    local item = owned and me:stored_item(model) or nil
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
    pursuit = pursuit or sold_pursuit(npc, model)
    local price = pursuit and pursuit_sell_price(pursuit, model) or nil
    if price == nil then
        return false, text('SCRIPT_LIB_NPC_D302CB76')
    end

    price = price * count
    local code = me:exchange({ money = price }, { item = { [model] = count } }, { pursuit = pursuit })
    if code == enum.exchange_result.LACK_COST then
        return false, text('SCRIPT_LIB_NPC_B89A5CCB')
    elseif code == enum.exchange_result.LACK_STOCK then
        return false, text('SCRIPT_LIB_NPC_SOLD_OUT', name)
    elseif code ~= enum.exchange_result.OK then
        return false, text('SCRIPT_LIB_NPC_4AA3E9C5')
    end

    if count > 1 then
        return true, text('SCRIPT_LIB_NPC_4B081BF3', name, count, price)
    end
    return true, text('SCRIPT_LIB_CASTLE_NPC_CDEB9237', name, price)
end

function M.buy(me, npc, model, count, item)
    local name = model:name()
    local price = npc:model():buy_price(model)
    if price == nil then
        return false, text('SCRIPT_LIB_NPC_60240BDC')
    end

    price = price * count
    local code = me:exchange({ item = { [item or model] = count } }, { money = price }, { delete_type = ITEM_DELETE_TYPE.SELL })
    if code == enum.exchange_result.LACK_CAPACITY then
        return false, text('SCRIPT_LIB_NPC_5C53F0FB')
    elseif code ~= enum.exchange_result.OK then
        return false, text('SCRIPT_LIB_NPC_5DC60CDB')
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

    local model = pick_typed(me, npc, name, sold_models(npc))
    if not model then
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

    local model = pick_typed(me, npc, name, held_models(me))
    if not model then
        return true
    end

    if count == nil then
        count = M.count_item(me, model)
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
    local model = pick_typed(me, npc, name, sold_models(npc))
    if model == false then
        return false
    end

    local price = model and npc:model():sell_price(model) or nil
    if price == nil then
        npc:chat(text('MESSAGE_ITEM_NOT_SELL'))
        return false
    end

    npc:chat(text('SCRIPT_LIB_NPC_540B10F2', name, price))
    return false
end

function M.sell_item_restock(me, npc, name)
    local model = pick_typed(me, npc, name, sold_models(npc))
    if model == false then
        return false
    end

    local pursuit = model and sold_pursuit(npc, model) or nil
    if pursuit == nil then
        npc:chat(text('MESSAGE_ITEM_NOT_SELL'))
        return false
    end

    local left, wait = pursuit_stock(pursuit, model)
    if left ~= 0 then
        npc:chat(text('SCRIPT_LIB_NPC_IN_STOCK', name))
        return false
    end

    local minutes = math.ceil(wait / (60 * 1000))
    if minutes < 60 then
        npc:chat(text('SCRIPT_LIB_NPC_RESTOCK_MINUTES', name, minutes))
    else
        npc:chat(text('SCRIPT_LIB_NPC_RESTOCK_HOURS', name, math.ceil(minutes / 60)))
    end
    return false
end

function M.buy_item_price(me, npc, name)
    local model = pick_typed(me, npc, name, bought_models(npc))
    if model == false then
        return false
    end

    local price = model and npc:model():buy_price(model) or nil
    if price == nil then
        npc:chat(text('MESSAGE_ITEM_NOT_BUY'))
        return false
    end

    npc:chat(text('SCRIPT_LIB_NPC_6F7D8B96', name, price))
    return false
end

function M.count_item(me, model)
    local total = 0
    for _, item in pairs(me:items()) do
        if item:model():id() == model:id() then
            total = total + item:count()
        end
    end
    return total
end

function M.count_item_by_name(me, item_name)
    local total = 0
    local items = me:items()
    if items then
        for _, item in pairs(items) do
            if item:model():named(item_name) then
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
        text('SCRIPT_LIB_NPC_7FEC77F2', name2item(name):name(), cost_text),
        { text('SCRIPT_LIB_NPC_1F985540'), text('SCRIPT_LIB_NPC_11102D9C') })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        return false
    end
    local code = me:exchange({ ['item'] = cost }, { ['item'] = { [name] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_LIB_NPC_84FE9C39', cost_text), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', name2item(name):name()), { prev = false, next = false })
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
        purchase_list[item:id()] = price
    end

    local slots = {}
    local items = {}
    local my_items = me:items()
    for slot, item in pairs(my_items) do
        local model = item:model()
        local name = model:name()
        if purchase_list[model:id()] ~= nil then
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
    local price = purchase_list[model:id()]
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

    local selected = me:slot(npc, text('SCRIPT_LIB_NPC_52364372'), slots)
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

    local slot = me:slot(npc, text('SCRIPT_LIB_NPC_6F1356A3'), slots)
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

    local selected = me:item(npc, text('SCRIPT_LIB_NPC_C007C106'), list)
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
    local slot = me:slot(npc, text('SCRIPT_LIB_NPC_C630BAAA'), slots)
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
        if me:dialog(npc, text('MESSAGE_WEAWPON_NAME_TOO_SHORT'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end
    elseif reason == 'long' then
        if me:dialog(npc, text('MESSAGE_WEAPON_NAME_TOO_LONG'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end
    else
        if me:dialog(npc, text('SCRIPT_LIB_NPC_0AF0F218', name), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end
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
    local SPELL_DONE_MSG = text('SCRIPT_LIB_NPC_CDA6A480')
    ::NPC_BASIC_CLASS_000::
    local level = me:level()
    local class_name = class2name(class)
    if me:class() == class then
        local selected, menu_btn = me:menu(npc, text('SCRIPT_LIB_NPC_2FAFA78B'),
            { text('SCRIPT_LIB_NPC_28011522'), text('SCRIPT_LIB_NPC_3FB82272'), text('SCRIPT_LIB_NPC_74C20258'), text('SCRIPT_LIB_NPC_A003FB19') })
        if menu_btn == DIALOG_RESULT.QUIT then
            return
        end
        if selected == 1 then
            local preview = {}
            for name, spell in pairs(spells) do
                if me:spell(name) == nil and spell.level < level + 5 then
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
            local labels = {}
            for i, name in ipairs(preview) do
                labels[i] = name2spell(name):name()
            end
            local selected, button = me:pursuit(npc, text('SCRIPT_LIB_NPC_FC893ACD'), labels)
            if selected == nil or button == DIALOG_RESULT.QUIT then
                return
            end

            local name = preview[selected]
            if name == nil then
                return
            end
            local spell = spells[name]
            if me:dialog(npc, text('SCRIPT_LIB_NPC_SPELL_DESC', name2spell(name):name(), spell.desc), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end

            local material = {}
            for _, m in pairs(spell.material) do
                local mat_name = m['name']
                local count = m['count']
                if mat_name == '금전' then
                    table.insert(material, text('SCRIPT_LIB_NPC_2DA587A3', name2item(mat_name):name(), count))
                else
                    table.insert(material, text('MESSAGE_ITEM_NAME_COUNT', name2item(mat_name):name(), count))
                end
            end

            if me:dialog(npc, text('SCRIPT_LIB_NPC_471C8FF1', name2spell(name):name(), table.concat(material, ', ')), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_BASIC_CLASS_000
        elseif selected == 2 then
            local preview = {}
            for name, spell in pairs(spells) do
                if me:spell(name) == nil and spell.level <= level then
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
            local labels = {}
            for i, name in ipairs(preview) do
                labels[i] = name2spell(name):name()
            end
            local selected, button = me:pursuit(npc, text('SCRIPT_LIB_NPC_0D4E713A'), labels)
            if selected == nil or button == DIALOG_RESULT.QUIT then
                return
            end

            local name = preview[selected]
            if name == nil then
                return
            end
            local spell = spells[name]
            if me:dialog(npc, text('SCRIPT_LIB_NPC_SPELL_DESC', name2spell(name):name(), spell.desc), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end

            local material = {}
            for _, m in pairs(spell.material) do
                if m.name == '금전' then
                    table.insert(material, text('SCRIPT_LIB_NPC_2DA587A3', name2item(m.name):name(), m.count))
                else
                    table.insert(material, text('MESSAGE_ITEM_NAME_COUNT', name2item(m.name):name(), m.count))
                end
            end

            local confirm, confirm_btn = me:pursuit(npc,
                text('SCRIPT_LIB_NPC_4D11C9CE', name2spell(name):name(), table.concat(material, ', ')),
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
            local slot, button = me:spell(npc, text('SCRIPT_LIB_NPC_19B65F5E'))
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

            local confirm, confirm_btn = me:pursuit(npc, text('SCRIPT_LIB_NPC_A0C0890A'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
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
        local job_sel, menu_btn = me:menu(npc, text('SCRIPT_LIB_NPC_2FAFA78B'), { text('SCRIPT_LIB_NPC_79D0543C', class_name) })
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
            local selected, button = me:pursuit(npc, text('SCRIPT_LIB_NPC_D3B7EA5D'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if selected ~= 1 then
                goto NPC_BASIC_CLASS_STOP
            end
            ::NPC_BASIC_CLASS_003::
            selected, button = me:pursuit(npc, text('SCRIPT_LIB_NPC_C99BEBB3', class_name), { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if selected ~= 1 then
                goto NPC_BASIC_CLASS_STOP
            end
            ::NPC_BASIC_CLASS_004::
            selected, button = me:pursuit(npc, text('SCRIPT_LIB_NPC_0790013F'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if selected ~= 1 then
                goto NPC_BASIC_CLASS_STOP
            end
            ::NPC_BASIC_CLASS_005::
            selected, button = me:pursuit(npc, text('SCRIPT_LIB_NPC_7B64BFB8', id2item(3014):name()), { text('MESSAGE_YES'), text('MESSAGE_NO') })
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
        if spell:model():named(spell_name) then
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
    local tier_sel, tier_btn = me:pursuit(npc, text('SCRIPT_LIB_NPC_4F604C01'), {
        text('SCRIPT_LIB_NPC_26FD889A'), text('SCRIPT_LIB_NPC_5041B9F0'), text('SCRIPT_LIB_NPC_D860B5F9'), text('SCRIPT_LIB_NPC_B8EF95F5'),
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
    local labels = {}
    for i, name in ipairs(spells) do
        labels[i] = name2spell(name):name()
    end
    local selected, skill_btn = me:pursuit(npc, text('SCRIPT_LIB_NPC_EEFA9A20'), labels)
    if selected == nil or skill_btn == DIALOG_RESULT.QUIT then
        return
    end
    local spell_name = spells[selected]
    if spell_name == nil then
        return
    end
    if me:dialog(npc, text('SCRIPT_LIB_NPC_D1754B16', name2spell(spell_name):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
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
        me:dialog(npc, text('SCRIPT_LIB_NPC_539943F8', name2spell(spell_name):name()), { prev = false, next = true })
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
    if equipments[EQUIPMENT_PARTS.ARMOR] and equipments[EQUIPMENT_PARTS.ARMOR]:model():named(item_name) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_AACC6B23'), { prev = false, next = true })
        return
    end

    if me:mkitem(item_name, 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', name2item(item_name):name()), { prev = false, next = true })
        return
    end
    me:dialog(npc, text('SCRIPT_LIB_NPC_539943F8', name2item(item_name):name()), { prev = false, next = true })
end

local PROMOTION_WEAPONS = {
    [CLASS.WARRIOR] = '검성기검',
    [CLASS.ROGUE]   = '태성태도',
    [CLASS.MAGE]    = '현자금봉',
    [CLASS.POET]    = '진선역봉',
}

local PROMOTION_WEAPON_GOLD = 5000000

local CLASS_NAME_FALLBACK = {
    [CLASS.WARRIOR] = text('PROMOTION_NAME_WARRIOR_0'),
    [CLASS.ROGUE]   = text('PROMOTION_NAME_ROGUE_0'),
    [CLASS.MAGE]    = text('PROMOTION_NAME_MAGE_0'),
    [CLASS.POET]    = text('PROMOTION_NAME_POET_0'),
}

local function owns_named_item(me, item_name, part)
    if me:has_items(item_name, 1) then
        return true
    end
    local equipments = me:equipments()
    local equipped = equipments[part]
    if equipped and equipped:model():named(item_name) then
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
        me:dialog(npc, text('SCRIPT_LIB_NPC_714CC8AC', name2item(weapon_name):name()), { prev = false, next = true })
        return
    end
    local selected, button = me:pursuit(npc,
        text('SCRIPT_LIB_NPC_FD9B56D9'),
        { text('SCRIPT_LIB_NPC_4BC5D65E'), text('SCRIPT_LIB_NPC_8152FF36') })
    if button == DIALOG_RESULT.QUIT or selected ~= 1 then
        return
    end
    if owns_named_item(me, weapon_name, EQUIPMENT_PARTS.WEAPON) then
        me:dialog(npc, text('SCRIPT_LIB_NPC_714CC8AC', name2item(weapon_name):name()), { prev = false, next = true })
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
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', name2item(weapon_name):name()), { prev = false, next = true })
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
        { text('SCRIPT_LIB_NPC_A842629A'), text('SCRIPT_LIB_NPC_8152FF36') })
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
        me:dialog(npc, text('SCRIPT_LIB_NPC_0538D891', id2item(20156):name()), { prev = false, next = false })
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
        class_name = CLASS_NAME_FALLBACK[class] or text('PROMOTION_NAME_NONE_0')
    end
    local sel, btn = me:pursuit(npc, text('SCRIPT_LIB_NPC_4F604C01'), {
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
            me:dialog(npc, text('SCRIPT_LIB_NPC_43878CC0', id2npc(96):name()), { prev = false, next = false })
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
        { text('SCRIPT_LIB_NPC_52A03F38'), text('SCRIPT_LIB_NPC_8AFDFC30') })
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

    if me:menu(npc, text('SCRIPT_LIB_NPC_D09CDC20'), { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_EC532734'))
    end

    if me:menu(npc, text('SCRIPT_LIB_NPC_B9F6834A'), { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_EC532734'))
    end

    if me:menu(npc, text('SCRIPT_LIB_NPC_D7E86EA3'), { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
        return me:dialog(npc, text('SCRIPT_LIB_NPC_EC532734'))
    end

    if me:menu(npc, text('SCRIPT_LIB_NPC_4B6B1D0A'), { text('MESSAGE_YES'), text('MESSAGE_NO') }) ~= 1 then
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
            return text('SCRIPT_LIB_NPC_DE8B6C78'), false
        elseif r >= 2 and r <= 4 then
            return text('SCRIPT_LIB_NPC_11600C9A'), false
        elseif r >= 5 and r <= 10 then
            return text('SCRIPT_LIB_NPC_E7560FC6'), false
        elseif r >= 11 and r <= 14 then
            return text('SCRIPT_LIB_NPC_72FC4BA3'), true
        elseif r == 15 then
            return text('SCRIPT_LIB_NPC_8F4DC1B6'), true
        else
            return text('SCRIPT_LIB_NPC_4D71AE41'), false
        end
    end

    if me:consume({ money = YUT_COST }) ~= true then
        npc:chat(text('SCRIPT_LIB_NPC_47862C34', npc:model():name(), me:name()))
        return
    end

    local pae, again = yut_result()
    local plus = again and text('SCRIPT_LIB_NPC_2A26673D') or ''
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
    btn = me:dialog(npc, text('SCRIPT_LIB_NPC_7F7E3A64', me:name()), { prev = false, next = true })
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
    me:dialog(item, text('SCRIPT_LIB_NPC_75A0F9B5', id2item(1):name()), { prev = false, next = false })
end

return M
