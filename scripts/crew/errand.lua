local buyers   = require("crew.data.market").buyers
local gear     = require("crew.data.gear")
local reserved = require("crew.data.reserved")
local shops    = require("crew.data.market").shops
local supplies = require("crew.data.items")
local teleport = require("crew.data.teleport")
local loot     = require("crew.loot")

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

local function recall(known)
    for _, spell in ipairs(teleport.spells) do
        if spell.returns == true and known[spell.name] ~= nil then
            return spell
        end
    end
    return nil
end

function M.means(known, owned, mp)
    for _, item in ipairs(teleport.items) do
        if item.returns == true and owned(item.name) > 0 then
            return true
        end
    end
    local spell = recall(known)
    if spell == nil then
        return false
    end
    local fuel = 0
    for name, item in pairs(supplies) do
        if type(item) == "table" then
            fuel = fuel + owned(name) * sip(name, math.huge)
        end
    end
    return math.max(fuel, mp) >= (spell.mp or 0)
end

function M.fuel(max_mp, owned)
    local least = nil
    for name, shop in pairs(shops) do
        if sip(name, max_mp) > 0 then
            if owned(name) > 0 then
                return 0
            end
            if shop.price > 0 and (least == nil or shop.price < least) then
                least = shop.price
            end
        end
    end
    return least or 0
end

function M.guard(known)
    local least = nil
    for name, shop in pairs(shops) do
        local fits = false
        if recall(known) ~= nil then
            fits = sip(name, math.huge) > 0
        else
            for _, item in ipairs(teleport.items) do
                fits = fits or (item.returns == true and item.name == name)
            end
        end
        if fits and shop.price > 0 and (least == nil or shop.price < least) then
            least = shop.price
        end
    end
    return least or 0
end

function M.fare(max_hp, money, sold, need, fee)
    local found, most, least = nil, 0, math.huge
    for name, shop in pairs(shops) do
        local item = supplies[name] or {}
        local heal = math.min(item.hp or 0, max_hp)
        local each = heal > 0 and shop.price / heal or math.huge
        if heal > 0 and fee ~= nil and (need or 0) > 0 then
            each = (math.ceil(need / heal) * shop.price + (fee(shop.npcs) or 0)) / need
        end
        if heal > 0 and (item.mp or 0) <= 0 and shop.price <= money and sold(shop.npcs) and
            (each < least or (each == least and (heal > most or (heal == most and name < found)))) then
            found, most, least = name, heal, each
        end
    end
    return found, most
end

function M.bite(max_hp, money, owned)
    local most = 0
    for name, item in pairs(supplies) do
        if (item.hp or 0) > 0 and (item.mp or 0) <= 0 and owned(name) > 0 then
            most = math.max(most, math.min(item.hp, max_hp))
        end
    end
    if most > 0 then
        return most
    else
        local _, heal = M.fare(max_hp, money, function()
            return true
        end)
        return heal
    end
end

function M.estate(bag)
    local sum = 0
    for _, item in ipairs(bag) do
        local name = M.unpack(item.name, item.count)
        if buyers[name] ~= nil then
            sum = sum + buyers[name].price * (item.count or 1)
        end
    end
    return sum
end

function M.takings(bag)
    local sum = 0
    for _, item in ipairs(bag) do
        local name, count = M.unpack(item.name, item.count)
        local food        = supplies[name] or {}
        if (food.hp or 0) > 0 and (food.mp or 0) <= 0 and buyers[name] ~= nil then
            sum = sum + buyers[name].price * (count or item.count or 1)
        end
    end
    return sum
end

function M.larder(bag, fare, toll)
    local keep, foods = {}, {}
    local rate        = fare ~= nil and shops[fare].price / supplies[fare].hp or math.huge
    for _, item in ipairs(bag) do
        local name, count = M.unpack(item.name, item.count)
        local food        = supplies[name] or {}
        local buyer       = buyers[name]
        local each        = buyer ~= nil and buyer.price / math.max(food.hp or 0, 1) or 0
        if (food.hp or 0) > 0 and (food.mp or 0) <= 0 and each <= rate then
            foods[#foods + 1] = { name = name, count = count or item.count or 1, hp = food.hp, each = each }
        end
    end
    table.sort(foods, function(a, b)
        if a.each ~= b.each then
            return a.each < b.each
        end
        return a.name < b.name
    end)
    local left = toll or math.huge
    for _, food in ipairs(foods) do
        local count     = math.min(food.count, math.ceil(math.max(left, 0) / food.hp))
        keep[food.name] = (keep[food.name] or 0) + count
        left            = left - count * food.hp
    end
    return keep
end

function M.orders(known, max_mp, owned, money, slots, spares, fare, ration, bare)
    local found = {}
    local function order(name, limit)
        local shop   = shops[name]
        local budget = shop ~= nil and shop.price > 0 and money // shop.price or 0
        local count  = shop ~= nil and math.min((limit or shop.capacity) - owned(name), shop.capacity - owned(name), budget) or 0
        if count > 0 then
            found[#found + 1] = { name = name, count = count, price = shop.price, capacity = shop.capacity, npcs = shop.npcs }
            money             = money - count * shop.price
        end
        return count > 0 and found[#found] or nil
    end
    local scroll = known["귀환"] == nil and order("노란비서", 1) or nil
    local drink  = M.drink(max_mp, money, owned, slots)
    if drink ~= nil then
        order(drink)
    end
    if fare ~= nil then
        order(fare, ration or 0)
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
    if bare ~= true then
        M.extras(known, owned, money, found)
    end
    return found
end

function M.spent(found)
    local total = 0
    for _, order in ipairs(found) do
        total = total + order.count * order.price
    end
    return total
end

function M.slots(found, owned)
    local taken = {}
    for _, order in ipairs(found) do
        if owned(order.name) == 0 then
            taken[order.name] = true
        end
    end
    local count = 0
    for _ in pairs(taken) do
        count = count + 1
    end
    return count
end

function M.extras(known, owned, money, found)
    if known["귀환"] ~= nil then
        return found
    end
    local shop, scroll = shops["노란비서"], nil
    for _, order in ipairs(found) do
        if order.name == "노란비서" then
            scroll = order
        end
    end
    local held  = owned("노란비서") + (scroll ~= nil and scroll.count or 0)
    local extra = math.min(shop.capacity - held, math.max(0, money) // shop.price)
    if extra > 0 and scroll ~= nil then
        scroll.count = scroll.count + extra
    elseif extra > 0 then
        table.insert(found, 1, { name = "노란비서", count = extra, price = shop.price, capacity = shop.capacity, npcs = shop.npcs })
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
        if known[entry.name] == nil then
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

function M.above(one, other)
    if other == nil then
        return one ~= nil
    end
    if one == nil then
        return false
    end
    if (one.defense or 0) ~= (other.defense or 0) then
        return (one.defense or 0) > (other.defense or 0)
    end
    if (one.hp or 0) ~= (other.hp or 0) then
        return (one.hp or 0) > (other.hp or 0)
    end
    return (M.score(one) or 0) > (M.score(other) or 0)
end

function M.lost(slots, bag, refused, me, stats)
    local bars, open = {}, {}
    for _, slot in ipairs(slots) do
        local worst = nil
        for _, name in ipairs(slot.names) do
            local data = stats(name) or {}
            if worst == nil or M.above(worst, data) then
                worst = data
            end
        end
        if #slot.names == 0 then
            open[slot.type] = true
        elseif bars[slot.type] == nil or M.above(bars[slot.type], worst) then
            bars[slot.type] = worst
        end
    end
    local found, best = nil, nil
    for _, item in ipairs(bag) do
        local fits = open[item.type] == true or bars[item.type] ~= nil
        local data = fits and (refused[item.name] or 0) < (me.level or 0) and stats(item.name) or nil
        if data ~= nil and M.fits(data.needs or {}, me) and M.above(data, bars[item.type]) and M.above(data, best) then
            found, best = item.name, data
        end
    end
    return found
end

function M.fits(needs, me)
    return (needs.level or 0) <= (me.level or 0) and (needs.str or 0) <= (me.str or 0) and (needs.dex or 0) <= (me.dex or 0) and (needs.int or 0) <= (me.int or 0) and
        (needs.promotion or 0) <= (me.promotion or 0) and (needs.class == nil or needs.class == me.class) and (needs.gender == nil or needs.gender == me.gender)
end

function M.outfits(kit, outfits, me, stats)
    local options = {}
    for name, outfit in pairs(outfits) do
        local data = stats(name)
        if data ~= nil and M.fits(data.needs or {}, me) then
            options[#options + 1] = { name = name, type = outfit.type, price = outfit.price, npcs = outfit.npcs, data = data }
        end
    end
    for kind, name in pairs(kit) do
        local data = stats(name)
        if data ~= nil then
            options[#options + 1] = { name = name, type = kind, price = 0, data = data, owned = true }
        end
    end
    local function covers(one, other)
        return one.type == other.type and one.price <= other.price and (one.data.defense or 0) >= (other.data.defense or 0) and (one.data.hp or 0) >= (other.data.hp or 0) and
            (M.score(one.data) or 0) >= (M.score(other.data) or 0)
    end
    local found = {}
    for _, option in ipairs(options) do
        local beaten = false
        for _, other in ipairs(options) do
            beaten = beaten or
                (other ~= option and covers(other, option) and (covers(option, other) == false or other.owned == true or (option.owned ~= true and other.name < option.name)))
        end
        if beaten == false and option.owned ~= true then
            found[option.type] = found[option.type] or {}
            table.insert(found[option.type], option)
        end
    end
    return found
end

function M.kit(slots, bag, stats, frail)
    local kit = {}
    local function take(kind, name)
        local data = stats(name)
        if data ~= nil and frail(name) == false and M.above(data, kit[kind] ~= nil and stats(kit[kind]) or nil) then
            kit[kind] = name
        end
    end
    for _, slot in ipairs(slots) do
        for _, name in ipairs(slot.names) do
            take(slot.type, name)
        end
    end
    for _, item in ipairs(bag) do
        if item.type ~= nil and gear.weights[item.type] ~= nil then
            take(item.type, item.name)
        end
    end
    return kit
end

function M.glean(brain, bot, x, y, keep)
    local wanted = function(names)
        return loot.worth(names, keep, function()
            return 1
        end)
    end
    local had    = {}
    for _, item in ipairs(brain:inventory(bot)) do
        had[item.name] = (had[item.name] or 0) + item.count
    end
    for _ in ipairs(brain:items(bot)) do
        local left = false
        for _, item in ipairs(brain:items(bot)) do
            left = left or (item.x == x and item.y == y and wanted(item.names))
        end
        if left == false or brain:active(bot) == false or brain:loot(bot, false) == false then
            break
        end
    end
    local after = {}
    for _, item in ipairs(brain:inventory(bot)) do
        after[item.name] = (after[item.name] or 0) + item.count
    end
    for _, item in ipairs(brain:inventory(bot)) do
        if after[item.name] > (had[item.name] or 0) and wanted({ item.name }) == false then
            bot:send(require("integration.protocol").item_drop(item.slot, true))
        end
    end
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
    brain:sync(bot, WEAR_WAIT)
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
            found[#found + 1] = { name = name, value = buyer.price * left, npcs = buyer.npcs, count = left < usable[name] and left or nil }
        end
    end
    table.sort(found, function(left, right)
        return left.value > right.value or (left.value == right.value and left.name < right.name)
    end)
    return found
end

function M.mends(wear, past, stats)
    local cost, due = 0, false
    for name, left in pairs(wear) do
        local data = stats(name)
        if data ~= nil and (data.repair or 0) > 0 and left < 100 then
            cost = cost + data.repair * (data.durability or 0) * (100 - left) / 100
            due  = due or left <= math.max(0, (past[name] or 100) - left)
        end
    end
    return math.ceil(cost), due
end

function M.plan(goods, wanted, bank, mend)
    local stops, known = {}, {}
    if bank ~= nil and (bank.draw or 0) > 0 then
        stops[1] = { walk = { kind = "walk", npcs = bank.npcs, task = "BANK", sale = false }, acts = { { kind = "bank", draw = bank.draw, source = "draw" } } }
    end
    local function at(npcs, task)
        local key = table.concat(npcs, ",")
        if known[key] == nil then
            stops[#stops + 1] = { walk = { kind = "walk", npcs = npcs, task = task, sale = task == "SELL" }, acts = {} }
            known[key]        = stops[#stops]
        end
        return known[key]
    end
    for _, good in ipairs(goods) do
        local stop                = at(good.npcs, "SELL")
        local text                = good.count ~= nil and string.format("%s %d개 판다", good.name, good.count) or string.format("%s 다 판다", good.name)
        stop.acts[#stop.acts + 1] = { kind = "say", text = text, item = good.name, change = -1, source = "sell" }
    end
    if mend ~= nil then
        stops[#stops + 1] = { walk = { kind = "walk", npcs = mend.npcs, task = "REPAIR", sale = false }, acts = { { kind = "repair", source = "repair" } } }
    end
    for _, order in ipairs(wanted) do
        local stop                = at(order.npcs, "SUPPLY")
        stop.walk.sale            = false
        stop.acts[#stop.acts + 1] = { kind = "say", text = string.format("%s %d개 줘", order.name, order.count), item = order.name, change = 1, source = "buy" }
    end
    if bank ~= nil and bank.keep ~= nil then
        stops[#stops + 1] = { walk = { kind = "walk", npcs = bank.npcs, task = "BANK", sale = false }, acts = { { kind = "bank", keep = bank.keep, source = "deposit" } } }
    end
    local batch = {}
    for _, stop in ipairs(stops) do
        batch[#batch + 1] = stop.walk
        local walk        = #batch
        for _, act in ipairs(stop.acts) do
            act.needs         = { walk }
            batch[#batch + 1] = act
        end
    end
    return batch
end

return M
