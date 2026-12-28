local enum = require('lib.enum')

local M = {}

local BAEKDU_VILLAGE = 46000

local function say(me, npc, message)
    return me:dialog(npc, message, { prev = false, next = true })
end

local function read_number(text)
    local value = math.tointeger(tonumber(text))
    if value == nil or value <= 0 or value > 0xFFFFFFFF then
        return nil
    end
    return value
end

local function has_option(option, flag)
    return (option & flag) == flag
end

-- Towns are the outdoor maps without a death penalty. The village of Baekdu lacks that option.
local function is_town(map)
    local model = map:model()
    if model:id() == BAEKDU_VILLAGE then
        return true
    end

    local option = model:option()
    return has_option(option, MAP_OPTION.DISABLE_DIE_PENALTY)
        and not has_option(option, MAP_OPTION.BUILD_IN)
        and not has_option(option, MAP_OPTION.HUNTING_GROUND)
        and not has_option(option, MAP_OPTION.ENABLE_PK)
end

local function item_name(listing)
    local model = id2item(listing.item_data.model)
    local name = listing.item_data.custom_name
    if name == nil or name == '' then
        name = model:name()
    end

    if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        return string.format('%s %d개', name, listing.item_data.count)
    end

    if model:attr(ITEM_ATTRIBUTE.EQUIPMENT) and listing.item_data.durability ~= nil then
        local max = model:durability()
        if max ~= nil and max > 0 then
            return string.format('%s(%d%%)', name, listing.item_data.durability * 100 // max)
        end
    end
    return name
end

local function choose_listing(me, npc, message, listings)
    local labels = {}
    for i, listing in ipairs(listings) do
        labels[i] = string.format('%s : %d전', item_name(listing), listing.price)
    end

    local selected, button = me:pursuit(npc, message, labels)
    if selected == nil or button == DIALOG_RESULT.QUIT then
        return nil
    end
    return listings[selected]
end

function M.sell_contract(me, npc)
    local price = CONST.HIRED_MERCHANT.CONTRACT_PRICE
    local contract = id2item(CONST.HIRED_MERCHANT.CONTRACT)
    local selected = me:pursuit(npc,
        string.format('마을에서 물건을 대신 팔아 줄 상인을 7일 동안 고용하는 계약서입니다. 하루에 한 번은 꼭 관리하셔야 합니다. %d전에 사시겠어요?', price),
        { '예', '아니오' })
    if selected ~= 1 then
        return
    end

    local code = me:exchange({ money = price }, { item = { [contract:name()] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        return say(me, npc, '돈이 모자랍니다.')
    elseif code ~= enum.exchange_result.OK then
        return say(me, npc, '더 이상 가질 수 없습니다.')
    end
    return say(me, npc, '여기 있습니다. 좋은 자리를 찾아보세요.')
end

function M.use_contract(me, item)
    local map = me:map()
    if map == nil then
        return
    end

    if not is_town(map) then
        me:message('마을에서만 고용상인을 세울 수 있습니다.')
        return
    end

    local selected = me:list(item:model(), '바로 앞에 고용상인을 세우시겠습니까? 한번 세우면 계약서는 돌려받을 수 없습니다.', { '예', '아니오' })
    if selected ~= 1 then
        return
    end

    -- The owner may have walked away while the question was open.
    map = me:map()
    if map == nil or not is_town(map) then
        me:message('마을에서만 고용상인을 세울 수 있습니다.')
        return
    end

    me:message(me:hired_merchant_hire(true) or '고용상인을 세웠습니다.')
end

local function add_item(me, npc)
    local slots = {}
    local items = me:items()
    for slot, item in pairs(items) do
        if item:model():trade() then
            table.insert(slots, slot)
        end
    end

    if #slots == 0 then
        return '맡길 수 있는 물건이 없습니다.'
    end

    local slot = me:slot(npc, '무엇을 파시겠습니까?', slots)
    if slot == nil or items[slot] == nil then
        return nil
    end

    local model = items[slot]:model()
    local count = 1
    if model:attr(ITEM_ATTRIBUTE.BUNDLE) then
        local text = me:input(npc, '몇 개를 파시겠습니까?')
        if text == nil then
            return nil
        end

        count = read_number(text)
        if count == nil or count > items[slot]:count() then
            return '올바른 수량을 입력해주세요.'
        end
    end

    local text = me:input(npc, '한 개를 얼마에 파시겠습니까?')
    if text == nil then
        return nil
    end

    local price = read_number(text)
    if price == nil then
        return '올바른 가격을 입력해주세요.'
    end
    return me:hired_merchant_list(npc, slot, model:id(), count, price) or '물건을 맡겼습니다.'
end

local function change_price(me, npc, listings)
    local listing = choose_listing(me, npc, '어느 물건의 가격을 바꾸시겠습니까?', listings)
    if listing == nil then
        return nil
    end

    local text = me:input(npc, '한 개를 얼마에 파시겠습니까?')
    if text == nil then
        return nil
    end

    local price = read_number(text)
    if price == nil then
        return '올바른 가격을 입력해주세요.'
    end
    return me:hired_merchant_price(listing.id, price) or '가격을 바꿨습니다.'
end

local function take_item(me, npc, listings)
    local listing = choose_listing(me, npc, '어느 물건을 회수하시겠습니까?', listings)
    if listing == nil then
        return nil
    end
    return me:marketplace_cancel(listing.id) or '물건을 통합보관함으로 돌려드렸습니다.'
end

local function withdraw(me, npc, state)
    if state.money == 0 then
        return '아직 판매한 돈이 없습니다.'
    end

    local text = me:input(npc, string.format('판매 대금이 %d전 있습니다. 얼마나 회수하시겠습니까?', state.money))
    if text == nil then
        return nil
    end

    local money = read_number(text)
    if money == nil then
        return '올바른 금액을 입력해주세요.'
    end
    return me:hired_merchant_withdraw(npc, money) or '돈을 통합보관함으로 보내드렸습니다.'
end

-- Clients without the window of 6.51 manage the merchant by dialogs.
local function manage(me, npc)
    while true do
        local error, state = me:hired_merchant_open(npc)
        if error ~= nil then
            return say(me, npc, error)
        end

        local menu = {}
        if not state.locked and #state.listings < CONST.HIRED_MERCHANT.CELLS then
            table.insert(menu, { '물건 맡기기', add_item })
        end
        if #state.listings > 0 then
            if not state.locked then
                table.insert(menu, { '가격 바꾸기', function(me, npc) return change_price(me, npc, state.listings) end })
            end
            table.insert(menu, { '물건 회수', function(me, npc) return take_item(me, npc, state.listings) end })
        end
        table.insert(menu, { '금전 회수', function(me, npc) return withdraw(me, npc, state) end })
        table.insert(menu, { '철거', nil })

        local labels = {}
        for i, entry in ipairs(menu) do
            labels[i] = entry[1]
        end

        local message = string.format('판매 대금 %d전, 물건 %d/%d\n철거까지 %d시간 미만 남았습니다.',
            state.money, #state.listings, CONST.HIRED_MERCHANT.CELLS, state.expire_seconds // 3600 + 1)
        if state.locked then
            message = message .. '\n하루 동안 관리하지 않아 회수만 할 수 있습니다.'
        end

        local selected, button = me:pursuit(npc, message, labels)
        if selected == nil or button == DIALOG_RESULT.QUIT or menu[selected] == nil then
            return
        end

        local result = nil
        if menu[selected][2] ~= nil then
            result = menu[selected][2](me, npc)
        elseif me:pursuit(npc, '물건과 돈은 통합보관함으로 돌려드립니다. 정말 철거하시겠습니까?', { '예', '아니오' }) == 1 then
            result = me:hired_merchant_dismiss(npc)
            if result == nil then
                me:message('고용상인을 철거했습니다.')
                return
            end
        end

        if result ~= nil and say(me, npc, result) == DIALOG_RESULT.QUIT then
            return
        end
    end
end

local function buy(me, npc, state)
    local listings = {}
    for _, listing in ipairs(state.listings) do
        if listing.price > 0 then
            table.insert(listings, listing)
        end
    end

    if #listings == 0 then
        return say(me, npc, '지금은 파는 물건이 없습니다.')
    end

    local listing = choose_listing(me, npc, '무엇을 사시겠습니까?', listings)
    if listing == nil then
        return
    end

    local count = 1
    if listing.item_data.count > 1 then
        local text = me:input(npc, string.format('몇 개를 사시겠습니까? (최대 %d개)', listing.item_data.count))
        if text == nil then
            return
        end

        count = read_number(text)
        if count == nil or count > listing.item_data.count then
            return say(me, npc, '올바른 수량을 입력해주세요.')
        end
    end

    local model = id2item(listing.item_data.model)
    if me:pursuit(npc, string.format('%s %d개를 %d전에 사시겠습니까?', model:name(), count, listing.price * count), { '예', '아니오' }) ~= 1 then
        return
    end

    return say(me, npc, me:marketplace_purchase(listing.id, count) or '감사합니다. 물건은 통합보관함에서 찾아가세요.')
end

function M.handle(me, npc)
    local error, state = me:hired_merchant_open(npc)
    if error ~= nil then
        return say(me, npc, error)
    end

    if state.owner_id == me:uid() then
        if me:client_version() == 651 and me:ui_mode() == 1 then
            error = me:hired_merchant_window(npc)
            if error ~= nil then
                return say(me, npc, error)
            end
            return
        end
        return manage(me, npc)
    end

    if state.locked then
        return say(me, npc, '지금은 장사를 하지 않습니다.')
    end
    return buy(me, npc, state)
end

return M
