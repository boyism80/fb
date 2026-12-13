local buyers   = require("crew.data.buyers")
local gear     = require("crew.data.gear")
local reserved = require("crew.data.reserved")
local shops    = require("crew.data.shops")
local supplies = require("crew.data.items")
local teleport = require("crew.data.teleport")

local M = {}

local EMPTY_SLOT = 0xFF
local WEAR_WAIT  = 3000

local function sip(name, max_mp)
    local item = supplies[name]
    return item ~= nil and (item.hp or 0) <= 0 and math.min(item.mp or 0, max_mp) or 0
end

function M.drink(max_mp, money, owned, slots)
    for name in pairs(shops) do
        if sip(name, max_mp) > 0 and owned(name) > 0 then
            return nil
        end
    end
    local function ahead(name, found, larger)
        local each, best = sip(name, max_mp), found ~= nil and sip(found, max_mp) or 0
        local price, low = shops[name].price, found ~= nil and shops[found].price or math.huge
        if larger and each ~= best then
            return each > best
        end
        return price < low or (price == low and (each > best or (each == best and name < found)))
    end
    local ample, cheap = nil, nil
    for name, shop in pairs(shops) do
        if sip(name, max_mp) > 0 and shop.price <= money then
            if shop.price * slots <= money and ahead(name, ample, true) then
                ample = name
            end
            if ahead(name, cheap, false) then
                cheap = name
            end
        end
    end
    return ample or cheap
end

function M.sip(max_mp, money, owned, slots)
    local most = 0
    for name in pairs(supplies) do
        if owned(name) > 0 then
            most = math.max(most, sip(name, max_mp))
        end
    end
    local drink = most == 0 and M.drink(max_mp, money, owned, slots) or nil
    return drink ~= nil and sip(drink, max_mp) or most
end

function M.orders(known, max_mp, owned, money, slots, spares)
    local found = {}
    local function order(name)
        local shop   = shops[name]
        local budget = shop ~= nil and shop.price > 0 and money // shop.price or 0
        local count  = shop ~= nil and math.min(shop.capacity - owned(name), budget) or 0
        if count > 0 then
            found[#found + 1] = { name = name, count = count, price = shop.price, capacity = shop.capacity, npcs = shop.npcs }
            money             = money - count * shop.price
        end
    end
    if known["귀환"] == nil then
        order("노란비서")
    end
    local drink = M.drink(max_mp, money, owned, slots)
    if drink ~= nil then
        order(drink)
    end
    for _, need in ipairs(spares or {}) do
        local spare = M.drink(need, money, function()
            return 0
        end, slots)
        local shop  = spare ~= nil and shops[spare] or nil
        if shop ~= nil then
            found[#found + 1] = { name = spare, count = 1, price = shop.price, capacity = shop.capacity, npcs = shop.npcs }
            money             = money - shop.price
        end
    end
    return found
end

function M.short(carried, stock, money)
    if next(stock) ~= nil then
        return false
    end
    for item in pairs(carried) do
        local shop = shops[item]
        if shop ~= nil and money >= shop.price then
            return true
        end
    end
    return false
end

function M.unpack(name, count)
    local base, uses = name:match("^(.-)%s*%[(%d+)%]")
    if base == nil then
        return name, count
    end
    return base, count * tonumber(uses)
end

function M.keep(lessons, known, level, offering)
    local keep = {}
    for name in pairs(reserved) do
        keep[name] = math.huge
    end
    if offering ~= nil then
        keep[offering.name] = math.max(keep[offering.name] or 0, offering.count)
    end
    for _, entry in ipairs(lessons or {}) do
        local learned = false
        for _, name in ipairs(entry.names) do
            learned = learned or known[name] ~= nil
        end
        if learned == false and entry.level <= level then
            for name, count in pairs(entry.materials) do
                keep[name] = (keep[name] or 0) + count
            end
        end
    end
    return keep
end

function M.score(item)
    local weights = item ~= nil and gear.weights[item.type] or nil
    if weights == nil then
        return nil
    end
    local total = 0
    for stat, weight in pairs(weights) do
        total = total + (item[stat] or 0) * weight
    end
    return total
end

function M.lost(slots, bag, refused, level, stats)
    local bars = {}
    for _, slot in ipairs(slots) do
        local guard, body = -math.huge, -math.huge
        for _, name in ipairs(slot.names) do
            local data = stats(name) or {}
            if (data.defense or 0) > guard or ((data.defense or 0) == guard and (data.hp or 0) > body) then
                guard, body = data.defense or 0, data.hp or 0
            end
        end
        local bar = bars[slot.type]
        if bar == nil or guard < bar.guard or (guard == bar.guard and body < bar.body) then
            bars[slot.type] = { guard = guard, body = body }
        end
    end
    local found, guard, body = nil, -math.huge, -math.huge
    for _, item in ipairs(bag) do
        local bar  = bars[item.type]
        local data = bar ~= nil and (refused[item.name] or 0) < level and stats(item.name) or nil
        if data ~= nil and ((data.defense or 0) > bar.guard or ((data.defense or 0) == bar.guard and (data.hp or 0) > bar.body)) and
            ((data.defense or 0) > guard or ((data.defense or 0) == guard and (data.hp or 0) > body)) then
            found, guard, body = item.name, data.defense or 0, data.hp or 0
        end
    end
    return found
end

function M.wear(brain, bot, item)
    local slot  = bot:item_slot(item)
    local count = bot:item_count(item)
    if slot == EMPTY_SLOT then
        return false
    end
    local ok, reply = pcall(bot.request, bot, require("integration.response").message, require("integration.protocol").item_active(slot), function(packet)
        return packet.type == "STATE"
    end, WEAR_WAIT)
    pcall(bot.request, bot, require("integration.response").internal_info, require("integration.protocol").self_info(), function()
        return true
    end, WEAR_WAIT)
    local worn = ok and reply ~= nil and reply ~= false and bot:item_count(item) < count
    if worn == false and brain:observe(bot).ghost ~= true then
        local refused = brain:recall(bot, "refused") or {}
        refused[item] = bot:level()
        brain:remember(bot, "refused", refused)
    end
    return worn
end

function M.worn(slots, stats)
    local found = {}
    for _, slot in ipairs(slots) do
        local lowest = nil
        for _, name in ipairs(slot.names) do
            local value = M.score(stats(name))
            if value ~= nil and (lowest == nil or value < lowest) then
                lowest = value
            end
        end
        if found[slot.type] == nil or (lowest or -math.huge) < found[slot.type] then
            found[slot.type] = lowest or -math.huge
        end
    end
    return found
end

function M.goods(bag, keep, stats, worn)
    local usable = {}
    for _, item in ipairs(bag) do
        local name, count = M.unpack(item.name, item.count)
        usable[name]      = (usable[name] or 0) + count
    end
    local movers = {}
    for _, item in ipairs(teleport.items) do
        movers[item.name] = true
    end
    local found, listed = {}, {}
    for _, item in ipairs(bag) do
        local name  = M.unpack(item.name, item.count)
        local buyer = buyers[name]
        local left  = math.max(0, usable[name] - (keep[name] or 0))
        local model = stats(item.name)
        local value = M.score(model)
        local base  = model ~= nil and worn[model.type] or nil
        if buyer ~= nil and listed[name] == nil and sip(name, math.huge) <= 0 and movers[name] == nil and left > 0 and
            (value ~= nil and base ~= nil and value > base) == false then
            listed[name]      = true
            found[#found + 1] = { name = name, value = buyer.price * left, npcs = buyer.npcs }
        end
    end
    table.sort(found, function(left, right)
        return left.value > right.value or (left.value == right.value and left.name < right.name)
    end)
    return found
end

function M.plan(goods, wanted)
    local batch, walks = {}, {}
    local function at(npcs, task)
        local key = table.concat(npcs, ",")
        if walks[key] == nil then
            batch[#batch + 1] = { kind = "walk", npcs = npcs, task = task, sale = task == "SELL" }
            walks[key]        = #batch
        end
        return walks[key]
    end
    for _, good in ipairs(goods) do
        local walk        = at(good.npcs, "SELL")
        batch[#batch + 1] = { kind = "say", text = string.format("%s 다 판다", good.name), item = good.name, change = -1, source = "sell", needs = { walk } }
    end
    for _, order in ipairs(wanted) do
        local walk        = at(order.npcs, "SUPPLY")
        batch[walk].sale  = false
        batch[#batch + 1] = {
            kind = "say",
            text = string.format("%s %d개 줘", order.name, order.count),
            item = order.name,
            change = 1,
            source = "buy",
            needs = { walk }
        }
    end
    return batch
end

return M
