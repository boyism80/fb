local market = require("crew.data.market")

local M = {}

function M.buy(npc, item, count)
    local aisle   = (market.aisles[npc] or {})[item]
    local answers = { "물건 사기" }
    if aisle ~= nil then
        answers[#answers + 1] = aisle
    end
    answers[#answers + 1] = item
    if market.stacked[item] then
        answers[#answers + 1] = tostring(count)
    end
    return answers
end

function M.sell(item, slot, count)
    if market.stacked[item] then
        return { "물건 팔기", slot, tostring(count), 1 }
    end
    return { "물건 팔기", slot, 1 }
end

function M.sales(bag, item, count)
    local found, left = {}, count or math.huge
    for _, held in ipairs(bag) do
        if held.name == item and left > 0 then
            local sold        = market.stacked[item] and math.min(left, held.count) or 1
            found[#found + 1] = M.sell(item, held.slot + 1, sold)
            left              = left - sold
        end
    end
    return found
end

function M.draw(amount)
    return { "금전 찾기", amount ~= nil and tostring(amount) or nil }
end

function M.leave(amount)
    return { "금전 맡기기", tostring(amount) }
end

function M.mend()
    return { "모두 고치기", 1 }
end

function M.balance(talked, dialog)
    if talked ~= "UNANSWERED" or dialog == nil then
        return nil
    end
    local amount = (dialog.message or ""):match("(%d+)전을 보관")
    if amount ~= nil then
        return tonumber(amount)
    end
    return #(dialog.menu_menus or {}) > 0 and 0 or nil
end

return M
