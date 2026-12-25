local magic    = require("crew.data.spells")
local supplies = require("crew.data.items")
local errand   = require("crew.errand")

local M = {}

M.taken = {}
M.reach = 4

function M.sip(name)
    local item = supplies[name]
    return item ~= nil and (item.hp or 0) <= 0 and (item.mp or 0) or 0
end

function M.bottles(bag)
    local found = {}
    for _, item in ipairs(bag) do
        local name = errand.unpack(item.name, 1)
        if M.sip(name) > 0 then
            found[#found + 1] = name
        end
    end
    table.sort(found)
    return found
end

function M.need(profile)
    local least = nil
    for _, learned in ipairs(profile.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "CHARGE" and (least == nil or spell.mp < least) then
            least = spell.mp
        end
    end
    return least or profile.self.max_mp or 0
end

function M.where(profile)
    local corpse = profile.corpse
    return corpse ~= nil and string.format("%s:%s:%s:%s", tostring(corpse.map), tostring(corpse.x), tostring(corpse.y), tostring(corpse.fell)) or nil
end

function M.lost(profile)
    return profile.self.ghost ~= true and profile.corpse ~= nil and #(profile.bottles or {}) == 0
end

local function sorted(team)
    local listed = { table.unpack(team) }
    table.sort(listed, function(left, right)
        return left.self.name < right.self.name
    end)
    return listed
end

function M.buys(owner, team, spare)
    local needs, buyer, given = {}, nil, {}
    for _, member in ipairs(team) do
        if member.self.name == owner then
            given = member.shared or {}
        end
    end
    for _, member in ipairs(sorted(team)) do
        local lost = M.lost(member)
        if lost and given[member.self.name] ~= M.where(member) then
            needs[#needs + 1] = M.need(member)
        elseif lost == false and member.self.ghost ~= true and member.corpse == nil then
            buyer = buyer or member.self.name
        end
    end
    local found = {}
    for index = spare + 1, buyer == owner and #needs or 0 do
        found[#found + 1] = needs[index]
    end
    return found
end

function M.fit(bottles, need)
    local best = nil
    for index, name in ipairs(bottles) do
        local gain, held = math.min(M.sip(name), need), best ~= nil and math.min(M.sip(bottles[best]), need) or 0
        if gain > held or (gain == held and best ~= nil and M.sip(name) < M.sip(bottles[best])) then
            best = index
        end
    end
    return best
end

function M.plan(team)
    local deals, held = {}, {}
    local listed      = sorted(team)
    for _, member in ipairs(listed) do
        held[member.self.name] = { table.unpack(member.bottles or {}) }
    end
    for _, taker in ipairs(listed) do
        local place = M.lost(taker) and M.where(taker) or nil
        for _, giver in ipairs(place ~= nil and listed or {}) do
            local bottles = held[giver.self.name]
            local index   = giver.self.ghost ~= true and giver.corpse == nil and #bottles > 1 and (giver.shared or {})[taker.self.name] ~= place and
                M.fit(bottles, M.need(taker)) or nil
            if index ~= nil then
                deals[#deals + 1] = { from = giver.self.name, to = taker.self.name, item = table.remove(bottles, index), lost = place, spot = taker.world }
                break
            end
        end
    end
    return deals
end

function M.offer(mates, name, map, taken)
    for _, member in ipairs(mates) do
        local gift = member.gift
        if type(gift) == "table" and gift.to == name and gift.at ~= taken and member.world ~= nil and member.world.map == map then
            return member
        end
    end
    return nil
end

function M.due(deals, name)
    for _, deal in ipairs(deals) do
        if deal.from == name or deal.to == name then
            return deal
        end
    end
    return nil
end

return M
