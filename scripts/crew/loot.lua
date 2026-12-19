local buyers  = require("crew.data.market").buyers
local cash    = require("crew.data.cash")
local combat  = require("crew.data.combat")
local hunting = require("crew.data.hunting")
local items   = require("crew.data.items")
local shops   = require("crew.data.market").shops
local state   = require("crew.state")

local M = {}

local capacities = nil

function M.capacity(name)
    if capacities == nil then
        capacities = {}
        for _, mob in pairs(hunting.mobs) do
            for _, drop in ipairs(mob.drops or {}) do
                capacities[drop.name] = drop.capacity
            end
        end
    end
    return capacities[name] or 1
end

function M.room(bag, used, capacity, name)
    local most  = M.capacity(name)
    local stack = nil
    for _, item in ipairs(bag) do
        if item.name == name and most > 1 then
            stack = (stack or 0) + math.max(0, most - item.count)
        end
    end
    return stack or math.max(0, capacity - used) * most
end

function M.fresh(bag, name)
    local most = M.capacity(name)
    for _, item in ipairs(bag) do
        if item.name == name and most > 1 and item.count < most then
            return false
        end
    end
    return true
end

local slots = setmetatable({}, { __mode = "k" })

function M.slot(bundle, free)
    local found = bundle ~= nil and slots[bundle] or nil
    if bundle ~= nil and found == nil then
        local kinds = {}
        for _, floor in ipairs(bundle.floors) do
            for _, entry in ipairs(floor.mobs) do
                local mob = hunting.mobs[entry.id]
                for _, drop in ipairs(mob ~= nil and mob.drops or {}) do
                    local price = M.price({ drop.name })
                    if cash[drop.name] == nil and price > 0 then
                        local kind       = kinds[drop.name] or { price = price, most = math.max(1, drop.capacity or 1), count = 0 }
                        kind.count       = kind.count + entry.count * drop.chance * drop.count
                        kinds[drop.name] = kind
                    end
                end
            end
        end
        found = { stacks = {}, heads = {} }
        for name, kind in pairs(kinds) do
            local left        = kind.count
            found.heads[name] = math.min(left, kind.most) * kind.price
            while left > 0 do
                found.stacks[#found.stacks + 1] = math.min(left, kind.most) * kind.price
                left                            = left - kind.most
            end
        end
        table.sort(found.stacks, function(a, b)
            return a > b
        end)
        slots[bundle] = found
    end
    local price = found ~= nil and free >= 1 and #found.stacks > free and found.stacks[free] or 0
    return function(name)
        if price <= 0 or found.heads[name] ~= nil and found.heads[name] >= price then
            return 0
        end
        return price
    end
end

function M.kinds(bundle, owned)
    M.slot(bundle, 0)
    local count = 0
    for name in pairs(slots[bundle].heads) do
        count = count + (owned(name) > 0 and 0 or 1)
    end
    return count
end

function M.worth(names, keep, room)
    local found = false
    for _, name in ipairs(names) do
        if cash[name] == nil and room(name) <= 0 then
            return false
        end
        found = found or cash[name] ~= nil or buyers[name] ~= nil or items[name] ~= nil or keep[name] ~= nil
    end
    return found
end

function M.price(names)
    local total = 0
    for _, name in ipairs(names) do
        total = total + (cash[name] or buyers[name] ~= nil and buyers[name].price or shops[name] ~= nil and shops[name].price or 0)
    end
    return total
end

function M.stuffed(seen, keep, room, owned, hauled, spared)
    local found, count, lost = nil, nil, 0
    for _, item in ipairs(seen) do
        for _, name in ipairs(item.names) do
            local held = owned(name)
            if hauled[name] ~= nil and held < hauled[name] then
                hauled[name] = nil
            end
            if buyers[name] ~= nil and room(name) <= 0 and held > (keep[name] or 0) then
                lost = lost + buyers[name].price
                if found == nil and hauled[name] == nil then
                    if held > spared(name) then
                        found, count = name, held
                    else
                        hauled[name] = held
                    end
                end
            end
        end
    end
    return found, count, found ~= nil and lost or nil
end

function M.piles(seen, keep, room, barred, fallen, slot, fresh)
    local found, tiles = {}, {}
    for _, item in ipairs(seen) do
        local own = fallen ~= nil and item.x == fallen.x and item.y == fallen.y
        if barred[item.oid] == nil and (own or M.worth(item.names, keep, room)) then
            local key  = item.x .. ":" .. item.y
            local pile = tiles[key]
            if pile == nil then
                pile              = { oid = item.oid, x = item.x, y = item.y, oids = {}, price = 0, worth = 0, own = own }
                tiles[key]        = pile
                found[#found + 1] = pile
            end
            pile.oid                  = math.min(pile.oid, item.oid)
            pile.oids[#pile.oids + 1] = item.oid
            pile.price                = pile.price + M.price(item.names)
            pile.worth                = pile.worth + M.price(item.names)
            for _, name in ipairs(item.names) do
                if slot ~= nil and cash[name] == nil and keep[name] == nil and fresh(name) then
                    pile.price = pile.price - slot(name)
                end
            end
        end
    end
    return found
end

function M.remember(memory, found, x, y, now)
    local seen = {}
    for _, pile in ipairs(found) do
        seen[pile.oid] = true
    end
    for oid, pile in pairs(memory) do
        local inside = math.abs(pile.x - x) < combat.sight.x and math.abs(pile.y - y) < combat.sight.y
        if seen[oid] == nil and (inside or now - (pile.since or now) >= combat.ground) then
            memory[oid] = nil
        end
    end
    for _, pile in ipairs(found) do
        local old        = memory[pile.oid]
        pile.since       = old ~= nil and old.since or pile.since or now
        memory[pile.oid] = pile
    end
    local list = {}
    for _, pile in pairs(memory) do
        list[#list + 1] = pile
    end
    table.sort(list, function(a, b)
        return a.oid < b.oid
    end)
    return list
end

local function sighted(lead, me, pile)
    return pile.own == true or lead == nil or lead == me or lead.dead == true or
        (math.abs(lead.x - pile.x) <= combat.sight.x and math.abs(lead.y - pile.y) <= combat.sight.y)
end

local function others(crew, me, pile)
    for _, other in pairs(crew.members) do
        local corpse = other.corpse
        if other ~= me and other.dead ~= true and corpse ~= nil and corpse.x == pile.x and corpse.y == pile.y then
            return true
        end
    end
    return false
end

function M.value(crew, pile)
    local age = crew.now - (pile.since or crew.now)
    return pile.price * combat.ground / math.max(combat.ground - age, crew.pace)
end

function M.under(crew, me)
    local barred = me.barred or {}
    for _, pile in ipairs(me.piles or {}) do
        if pile.x == me.x and pile.y == me.y and barred[pile.oid] == nil and others(crew, me, pile) == false then
            return pile
        end
    end
    return nil
end

function M.beside(crew, me, pile)
    local barred, seized, kept = me.barred or {}, me.seized or {}, {}
    for _, other in ipairs(me.piles or {}) do
        kept[other.oid] = seized[other.oid]
    end
    me.seized = kept
    if pile ~= nil and math.abs(pile.x - me.x) + math.abs(pile.y - me.y) == 1 and kept[pile.oid] == nil then
        return pile
    end
    for _, other in ipairs(me.piles or {}) do
        if math.abs(other.x - me.x) + math.abs(other.y - me.y) == 1 and barred[other.oid] == nil and kept[other.oid] == nil and other.own ~= true and others(crew, me, other) == false then
            return other
        end
    end
    return nil
end

local function open(crew, me, pile, lead, kept)
    local holder = crew.taken[pile.y * crew.field.width + pile.x]
    local free   = holder == nil or holder == me or (pile.oid == kept and holder.oid ~= nil and crew.mobs[holder.oid] == holder)
    return (me.barred or {})[pile.oid] == nil and me.roomy ~= false and crew.field.open[pile.y * crew.field.width + pile.x] == true and free and
        sighted(lead, me, pile) and others(crew, me, pile) == false
end

function M.near(crew, me, gain, kept)
    local barred                 = me.barred or {}
    local lead                   = crew.lead ~= nil and crew.members[crew.lead] or nil
    local own, pick, most, least = nil, nil, nil, nil
    local held                   = nil
    for _, pile in ipairs(me.piles or {}) do
        if barred[pile.oid] == nil and pile.own == true then
            own = pile
        elseif open(crew, me, pile, lead, kept) then
            local bid, walk = gain(pile)
            if bid ~= nil and bid > 0 and pile.oid == kept then
                held = pile
            end
            if bid ~= nil and bid > 0 and (pick == nil or bid > most or (bid == most and (walk < least or (walk == least and pile.oid < pick.oid)))) then
                pick, most, least = pile, bid, walk
            end
        end
    end
    return own or held or pick
end

return M
