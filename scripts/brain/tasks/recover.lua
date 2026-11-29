local outfits = require("brain.data.outfits")
local party   = require("brain.policies.party")
local value   = require("brain.policies.value")

local M = {}

local WEARABLE = { WEAPON = true, ARMOR = true, HELMET = true, RING = true, SHIELD = true, AUXILIARY = true }
local BARRED   = { BLOCKED = true, OCCUPIED = true, UNSAFE = true }

local function holding(snap)
    local counts = {}
    for _, item in ipairs(snap.bag.items) do
        counts[item.name] = (counts[item.name] or 0) + item.count
    end
    return counts
end

function M.piles(snap)
    local result = {}
    for _, item in ipairs(snap.world.items) do
        if item.x == snap.world.x and item.y == snap.world.y then
            table.insert(result, item.oid)
        end
    end
    return result
end

function M.spare(snap)
    local death  = snap.record.death
    local counts = holding(snap)
    for _, item in ipairs(snap.bag.items) do
        if WEARABLE[item.type] and counts[item.name] > (death.items[item.name] or 0) then
            return item.name
        end
    end
    return nil
end

local function missing(snap, death)
    local counts = holding(snap)
    if snap.self.money < death.money then
        return true
    end
    for name, count in pairs(death.items) do
        if (counts[name] or 0) < count then
            return true
        end
    end
    return false
end

function M.exhausted(snap)
    local death  = snap.record.death
    local failed = snap.record.failures.RECOVER
    return death.left <= 0 or missing(snap, death) == false or (failed ~= nil and BARRED[failed.reason] == true)
end

-- Standing on the pile my death left, I pick it up before anything else: the pick is one short action, and the gear
-- in it is what keeps me alive and striking (user 11-29: the corpse first, then keep off the mobs).
function M.on_pile(snap)
    local death = snap.record.death
    return snap.self.ghost == false and death ~= nil and death.map == snap.world.map and death.x == snap.world.x and
        death.y == snap.world.y and #M.piles(snap) > 0
end

-- A slot a death left empty takes the piece in my bag that guards most, the highest defense first and then the most
-- hp (user 11-29: the gear back on in order of defense, kept safe meanwhile); a piece the server refused me at this
-- level or of the other gender is left (equip.best).
function M.lost(snap, query)
    local open = {}
    for _, slot in ipairs(snap.gear or {}) do
        if #slot.names == 0 then
            open[slot.type] = true
        end
    end
    local refused = snap.record.memory.refused or {}
    local found, guard, body = nil, -math.huge, -math.huge
    for _, item in ipairs(snap.bag.items or {}) do
        local data   = open[item.type] and query.item(item.name) or nil
        local outfit = outfits[item.name]
        if data ~= nil and (refused[item.name] or 0) < snap.self.level and
            (outfit == nil or outfit.gender == nil or outfit.gender == snap.self.gender) and
            ((data.defense or 0) > guard or ((data.defense or 0) == guard and (data.hp or 0) > body)) then
            found, guard, body = item.name, data.defense or 0, data.hp or 0
        end
    end
    return found
end

function M.profit(snap, query, action)
    local death  = snap.record.death
    local worth  = value.baseline(snap, query)
    local counts = holding(snap)
    local lost   = math.max(0, death.money - snap.self.money)
    for name, count in pairs(death.items) do
        local item = query.item(name)
        lost = lost + math.max(0, count - (counts[name] or 0)) * (item ~= nil and item.price or 0)
    end
    local peril = value.peril(snap, query, { map = death.map, x = death.x, y = death.y })
    return (1 - peril) * lost * worth.exchange - value.cost(snap, query, action, worth) -
        peril * party.death(snap, query, snap, worth)
end

return M
