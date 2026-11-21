local magic    = require("brain.data.spells")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local value    = require("brain.policies.value")

local M = {}

local function guard(snap)
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        if data ~= nil and data.role == "BUFF" and data.trigger == "EMERGENCY" and data.self ~= false then
            return learned, data
        end
    end
    return nil, nil
end

function M.cast(snap, query)
    local learned, data = guard(snap)
    if learned == nil or combat.can_cast(snap) == false or (snap.self.mp or 0) < (data.mp or 0) or
        combat.invincible(snap) > 0 then
        return nil
    end
    return { kind = ACTION.CAST, slot = learned.slot, roll = learned.name }
end

-- A guard (금강불체) spares me every blow while it lasts, so it is worth the death it keeps off at its odds: the share
-- of my death a blow brings before my next heal (recovery.peril), less the mana it spends hit or miss. Where no blow
-- can end me before that heal it is worth nothing.
function M.worth(snap, query, action)
    local learned, data = guard(snap)
    if learned == nil then
        return nil
    end
    local peril = recovery.peril(snap, query, snap.self.hp)
    if peril <= 0 then
        return -math.huge
    end
    local worth  = value.baseline(snap, query)
    local chance = combat.rolled(snap, learned.name, data.chance or 1)
    return chance * peril * party.death(snap, query, snap, worth) - (data.mp or 0) * value.spend(snap, query, nil)
end

return M
