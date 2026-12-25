local buyers   = require("crew.data.market").buyers
local supplies = require("crew.data.items")
local teleport = require("crew.data.teleport")

local M = {}

local function ordered(set)
    local names = {}
    for name in pairs(set) do
        names[#names + 1] = name
    end
    table.sort(names)
    return names
end

function M.kept(name)
    local supply = supplies[name]
    if type(supply) == "table" and (supply.hp or 0) <= 0 and (supply.mp or 0) > 0 then
        return true
    end
    for _, item in ipairs(teleport.items) do
        if item.name == name then
            return true
        end
    end
    return false
end

function M.count(bag)
    local held = {}
    for _, item in ipairs(bag or {}) do
        if M.kept(item.name) == false then
            held[item.name] = (held[item.name] or 0) + (item.count or 1)
        end
    end
    return held
end

function M.price(name)
    local buyer = buyers[name]
    return buyer ~= nil and buyer.price or 0
end

function M.spoils(stake, held)
    local found = {}
    for name, count in pairs(held) do
        local gained = count - (stake[name] or 0)
        if gained > 0 then
            found[name] = gained
        end
    end
    return found
end

function M.tradable(spoils, trades, price)
    local found, worth = {}, 0
    for name, count in pairs(spoils) do
        if trades(name) then
            found[name] = count
        else
            worth = worth + count * price(name)
        end
    end
    return found, worth
end

function M.plan(team, price)
    local names, start, cash, wants = {}, {}, {}, {}
    for _, member in ipairs(team) do
        names[#names + 1]  = member.name
        start[member.name] = member.spoils or {}
        cash[member.name]  = member.cash or 0
        wants[member.name] = member.wants or {}
    end
    table.sort(names)
    local kinds = {}
    for _, name in ipairs(names) do
        for item in pairs(start[name]) do
            kinds[item] = true
        end
    end
    local items       = ordered(kinds)
    local held, share = {}, {}
    for _, name in ipairs(names) do
        held[name], share[name] = {}, cash[name]
        for _, item in ipairs(items) do
            held[name][item] = start[name][item] or 0
            share[name]      = share[name] + (price(item) or 0) * held[name][item]
        end
    end
    local pinned = {}
    for _, name in ipairs(names) do
        pinned[name] = {}
    end
    for _, item in ipairs(items) do
        local wanters = {}
        for _, name in ipairs(names) do
            if (wants[name][item] or 0) > 0 then
                wanters[#wanters + 1] = name
                pinned[name][item]    = held[name][item]
            end
        end
        table.sort(wanters, function(left, right)
            return wants[left][item] < wants[right][item] or (wants[left][item] == wants[right][item] and left < right)
        end)
        for _, taker in ipairs(wanters) do
            local need = wants[taker][item]
            for _, giver in ipairs(names) do
                local count = math.min(need, held[giver][item] - (pinned[giver][item] or 0))
                if count > 0 then
                    local worth                = (price(item) or 0) * count
                    held[giver][item]          = held[giver][item] - count
                    held[taker][item]          = held[taker][item] + count
                    share[giver], share[taker] = share[giver] - worth, share[taker] + worth
                    pinned[taker][item]        = pinned[taker][item] + count
                    need                       = need - count
                end
            end
        end
    end
    for _, item in ipairs(items) do
        if (price(item) or 0) <= 0 then
            local total, rank = 0, {}
            for _, name in ipairs(names) do
                total           = total + held[name][item] - (pinned[name][item] or 0)
                rank[#rank + 1] = name
            end
            local function free(name)
                return held[name][item] - (pinned[name][item] or 0)
            end
            table.sort(rank, function(left, right)
                return free(left) > free(right) or (free(left) == free(right) and left < right)
            end)
            local even, extra = total // #names, total % #names
            for index, name in ipairs(rank) do
                held[name][item] = (pinned[name][item] or 0) + even + (index <= extra and 1 or 0)
            end
        end
    end
    while true do
        local rich, poor = {}, {}
        for _, name in ipairs(names) do
            rich[#rich + 1], poor[#poor + 1] = name, name
        end
        table.sort(rich, function(left, right)
            return share[left] > share[right] or (share[left] == share[right] and left < right)
        end)
        table.sort(poor, function(left, right)
            return share[left] < share[right] or (share[left] == share[right] and left < right)
        end)
        local moved = false
        for _, giver in ipairs(rich) do
            for _, taker in ipairs(poor) do
                local gap        = share[giver] - share[taker]
                local best, left = nil, nil
                for _, item in ipairs(gap > 0 and items or {}) do
                    local worth = price(item) or 0
                    if worth > 0 and worth < gap and held[giver][item] - (pinned[giver][item] or 0) > 0 then
                        local after = math.abs(gap - 2 * worth)
                        if best == nil or after < left then
                            best, left = item, after
                        end
                    end
                end
                if best ~= nil then
                    local worth                = price(best)
                    local count                = math.max(1, math.min(held[giver][best] - (pinned[giver][best] or 0), gap // (2 * worth)))
                    held[giver][best]          = held[giver][best] - count
                    held[taker][best]          = held[taker][best] + count
                    share[giver], share[taker] = share[giver] - worth * count, share[taker] + worth * count
                    moved                      = true
                    break
                end
            end
            if moved then
                break
            end
        end
        if moved == false then
            break
        end
    end
    local deals, index = {}, {}
    for _, item in ipairs(items) do
        local owed = {}
        for _, name in ipairs(names) do
            owed[name] = held[name][item] - (start[name][item] or 0)
        end
        for _, giver in ipairs(names) do
            for _, taker in ipairs(names) do
                local count = math.min(-owed[giver], owed[taker])
                if count > 0 then
                    local key = giver .. ">" .. taker
                    if index[key] == nil then
                        deals[#deals + 1] = { from = giver, to = taker, items = {} }
                        index[key]        = deals[#deals]
                    end
                    table.insert(index[key].items, { name = item, count = count })
                    owed[giver], owed[taker] = owed[giver] + count, owed[taker] - count
                end
            end
        end
    end
    table.sort(deals, function(left, right)
        return left.from < right.from or (left.from == right.from and left.to < right.to)
    end)
    return deals, share
end

function M.next(deals, done, name)
    for index, deal in ipairs(deals) do
        if done[index] == nil and (deal.from == name or deal.to == name) then
            local mate = deal.from == name and deal.to or deal.from
            for earlier = 1, index - 1 do
                local other = deals[earlier]
                if done[earlier] == nil and (other.from == mate or other.to == mate) then
                    return nil, index
                end
            end
            return deal, index
        end
    end
    return nil, nil
end

function M.meet(spots, steps)
    local best, worst, total = nil, nil, nil
    for _, spot in ipairs(spots) do
        local slow, sum = spot.barred ~= true and 0 or nil, 0
        for _, from in ipairs(slow ~= nil and spots or {}) do
            local cost = from == spot and 0 or steps(from, spot)
            if cost == nil then
                slow = nil
                break
            end
            slow, sum = math.max(slow, cost), sum + cost
        end
        if slow ~= nil and (best == nil or slow < worst or (slow == worst and (sum < total or (sum == total and spot.name < best.name)))) then
            best, worst, total = spot, slow, sum
        end
    end
    return best, worst
end

return M
