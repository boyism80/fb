local combat = require("crew.data.combat")

local M = {}

local BANDS = {
    WARRIOR = { hp = { 0, 800000, 1000000, 1200000, 1500000, 1700000, 2000000, 2200000, 2500000, 3000000, 3100000, 3200000, 3300000, 3400000, 3500000 } },
    MAGE = {
        hp = { 0, 400000, 500000, 600000, 700000, 800000, 900000, 1000000, 1100000, 1200000, 1250000, 1300000, 1400000, 1500000 },
        mp = { 0, 600000, 700000, 800000, 900000, 1000000, 1100000, 1200000, 1400000, 1550000, 1600000, 1650000, 1700000, 1750000, 1800000 },
    },
}
BANDS.ROGUE = BANDS.WARRIOR
BANDS.POET  = BANDS.MAGE

local function band(floors, value)
    local found = 1
    for index, least in ipairs(floors) do
        if value >= least then
            found = index
        end
    end
    return found
end

function M.same(a, b)
    if math.abs(a.level - b.level) > combat.party.apart then
        return false
    end
    local mine, theirs = BANDS[a.class], BANDS[b.class]
    if mine == nil or theirs == nil then
        return false
    end
    for stat, floors in pairs(mine) do
        local other = theirs[stat]
        if other ~= nil and math.abs(band(floors, a["max_" .. stat] or 0) - band(other, b["max_" .. stat] or 0)) > 1 then
            return false
        end
    end
    return true
end

function M.strangers(mine, mates)
    local found = {}
    for _, mate in ipairs(mates) do
        if M.same(mine.self, mate.self) == false then
            found[#found + 1] = mate.self.name
        end
    end
    return found
end

function M.leads(mates, lead, map)
    for _, mate in ipairs(mates) do
        if mate.self.name == lead then
            return mate.self.ghost ~= true and mate.world ~= nil and mate.world.map == map
        end
    end
    return false
end

return M
