local buyers  = require("crew.data.buyers")
local combat  = require("crew.data.combat")
local hunting = require("crew.data.hunting")
local items   = require("crew.data.items")
local shops   = require("crew.data.shops")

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

function M.worth(names, keep, room)
    local found = false
    for _, name in ipairs(names) do
        if room(name) <= 0 then
            return false
        end
        found = found or buyers[name] ~= nil or items[name] ~= nil or keep[name] ~= nil
    end
    return found
end

function M.price(names)
    local total = 0
    for _, name in ipairs(names) do
        total = total + (buyers[name] ~= nil and buyers[name].price or shops[name] ~= nil and shops[name].price or 0)
    end
    return total
end

function M.piles(seen, keep, room, barred, fallen)
    local found, tiles = {}, {}
    for _, item in ipairs(seen) do
        local own = fallen ~= nil and item.x == fallen.x and item.y == fallen.y
        if barred[item.oid] == nil and (own or M.worth(item.names, keep, room)) then
            local key  = item.x .. ":" .. item.y
            local pile = tiles[key]
            if pile == nil then
                pile              = { oid = item.oid, x = item.x, y = item.y, oids = {}, price = 0, own = own }
                tiles[key]        = pile
                found[#found + 1] = pile
            end
            pile.oid                  = math.min(pile.oid, item.oid)
            pile.oids[#pile.oids + 1] = item.oid
            pile.price                = pile.price + M.price(item.names)
        end
    end
    return found
end

local function yields(crew, me, pile)
    local mine = me.looted or 0
    me.spotted = me.spotted or {}
    for name, other in pairs(crew.members) do
        if name ~= me.name and other.dead ~= true and other.elsewhere == nil and other.away ~= true and (other.looted or 0) < mine and other.roomy ~= false and
            math.abs(other.x - pile.x) <= combat.sight.x and math.abs(other.y - pile.y) <= combat.sight.y then
            me.spotted[pile.oid] = me.spotted[pile.oid] or crew.now
            local patience       = ((math.abs(other.x - pile.x) + math.abs(other.y - pile.y)) * crew.pace + crew.swing) * (1 + mine - (other.looted or 0))
            if crew.now - me.spotted[pile.oid] < patience then
                return me.spotted[pile.oid] + patience
            end
        end
    end
    return nil
end

function M.pick(crew, me)
    local fought      = next(crew.mobs) ~= nil
    local width       = crew.field.width
    local best, least = nil, nil
    local wake        = nil
    local barred      = me.barred or {}
    for _, pile in ipairs(me.piles or {}) do
        local apart  = math.abs(pile.x - me.x) + math.abs(pile.y - me.y)
        local holder = crew.taken[pile.y * width + pile.x]
        if barred[pile.oid] == nil and (holder == nil or holder == me) and (fought == false or apart == 0 or pile.own == true) then
            local mine  = pile.own == true
            local opens = mine == false and yields(crew, me, pile) or nil
            if opens ~= nil then
                wake = math.min(wake or opens, opens)
            elseif best == nil or (mine and best.own ~= true) or
                (mine == (best.own == true) and (apart < least or (apart == least and (pile.price > best.price or (pile.price == best.price and pile.oid < best.oid))))) then
                best, least = pile, apart
            end
        end
    end
    return best, wake
end

return M
