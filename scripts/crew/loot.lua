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

function M.corpse(death, seen)
    if death == nil then
        return nil
    end
    local best, far = nil, nil
    for _, item in ipairs(seen) do
        local away = math.abs(item.x - death.x) + math.abs(item.y - death.y)
        local mine = false
        for _, name in ipairs(item.names) do
            mine = mine or (death.items or {})[name] ~= nil
        end
        if mine and (far == nil or away < far) then
            best, far = item, away
        end
    end
    if best == nil then
        return death
    end
    local found = {}
    for key, value in pairs(death) do
        found[key] = value
    end
    found.x, found.y = best.x, best.y
    return found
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

local function before(a, b)
    if a.steps ~= b.steps then
        return a.steps < b.steps
    end
    if a.looted ~= b.looted then
        return a.looted < b.looted
    end
    return a.name < b.name
end

function M.value(crew, pile)
    local age = crew.now - (pile.since or crew.now)
    return pile.price * combat.ground / math.max(combat.ground - age, crew.pace)
end

local function rival(crew, me, pile, mine)
    for _, other in pairs(crew.members) do
        local theirs = other.fetching
        if other ~= me and other.dead ~= true and other.elsewhere == nil and other.away ~= true and other.roomy ~= false and theirs ~= nil and theirs.oid == pile.oid and
            (mine == nil or before({ steps = theirs.steps, looted = other.looted or 0, name = other.name }, mine)) then
            return true
        end
    end
    return false
end

local function listed(piles, oid)
    for _, pile in ipairs(piles or {}) do
        if pile.oid == oid then
            return true
        end
    end
    return false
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

function M.claim(crew, me, steps)
    local barred = me.barred or {}
    local held   = me.fetching
    local own    = nil
    local kept   = nil
    for _, pile in ipairs(me.piles or {}) do
        if barred[pile.oid] == nil and pile.own == true then
            own = pile
        end
        if held ~= nil and pile.oid == held.oid and barred[pile.oid] == nil and others(crew, me, pile) == false then
            kept = pile
        end
    end
    if kept ~= nil and (kept.own == true or (own == nil and me.roomy ~= false and rival(crew, me, kept, { steps = held.steps, looted = me.looted or 0, name = me.name }) == false)) then
        return kept
    end
    me.fetching                   = nil
    local lead                    = crew.lead ~= nil and crew.members[crew.lead] or nil
    local width                   = crew.field.width
    local best, rank, near, worth = nil, nil, nil, nil
    for _, pile in ipairs(me.piles or {}) do
        local holder = crew.taken[pile.y * width + pile.x]
        local cost   = nil
        if barred[pile.oid] == nil and crew.field.open[pile.y * width + pile.x] == true and (holder == nil or holder == me) and sighted(lead, me, pile) and others(crew, me, pile) == false then
            cost = steps(me, pile) or (pile.own == true and math.abs(pile.x - me.x) + math.abs(pile.y - me.y) or nil)
        end
        if cost ~= nil and pile.own ~= true then
            local mine = { steps = cost, looted = me.looted or 0, name = me.name }
            if rival(crew, me, pile, nil) then
                cost = nil
            end
            for _, other in pairs(crew.members) do
                if cost ~= nil and other ~= me and other.dead ~= true and other.elsewhere == nil and other.away ~= true and other.roomy ~= false and (other.fetching == nil or listed(other.piles, other.fetching.oid) == false) and
                    listed(other.piles, pile.oid) and (holder == nil or holder == other) and (other.barred == nil or other.barred[pile.oid] == nil) and sighted(lead, other, pile) then
                    local walk = steps(other, pile)
                    if walk ~= nil and before({ steps = walk, looted = other.looted or 0, name = other.name }, mine) then
                        cost = nil
                    end
                end
            end
        end
        local tier  = cost ~= nil and (pile.own == true and 1 or cost == 0 and 2 or 3) or nil
        local value = cost ~= nil and M.value(crew, pile) or nil
        if tier ~= nil and (best == nil or tier < rank or (tier == rank and (cost < near or (cost == near and (value > worth or (value == worth and pile.oid < best.oid)))))) then
            best, rank, near, worth = pile, tier, cost, value
        end
    end
    if best ~= nil then
        me.fetching = { oid = best.oid, steps = near }
    end
    return best
end

return M
