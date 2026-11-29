local magic  = require("brain.data.spells")
local combat = require("brain.policies.combat")

local M = {}

local SIDES = { { x = 1, y = 0 }, { x = -1, y = 0 }, { x = 0, y = 1 }, { x = 0, y = -1 } }

function M.held(snap, mob)
    for name in pairs(require("brain.tasks.aid").applied(snap, mob.oid)) do
        local spell = magic.spells[name]
        if spell ~= nil and (spell.paralysis == true or spell.blind == true) then
            return true
        end
    end
    return false
end

local function striker(snap, x, y, gone)
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x == x and mob.y == y and mob.oid ~= gone and combat.hits(mob) and M.held(snap, mob) == false then
            return mob
        end
    end
    return nil
end

-- A bot turns to what it strikes along the row first, the column only when the row is the same (bot hunter face,
-- the sim's Actor:face).
function M.toward(from, to)
    local dx, dy = to.x - from.x, to.y - from.y
    if dx ~= 0 then
        return { x = dx < 0 and -1 or 1, y = 0 }
    end
    return { x = 0, y = dy < 0 and -1 or 1 }
end

-- A physical blow from a mob that faces the way I face lands twice over (server life::calculate_damage), and a mob
-- turns to me as it strikes, so the blows that double are those of a mob on the tile behind me (user 11-28: never
-- leave the back open while the four sides are not all taken).
function M.open(snap, at, toward, gone)
    return striker(snap, at.x - toward.x, at.y - toward.y, gone) == nil
end

-- Standing between my blows I turn without a step to the hardest striker beside me whose opposite tile is free, or to
-- a side whose opposite tile is free, and with none beside me or all four sides taken there is nothing to turn for
-- (user 11-28: when not striking, keep the back closed by turning alone).
function M.guard(snap)
    local here = snap.world
    if here.x == nil then
        return nil
    end
    local beside = false
    for _, side in ipairs(SIDES) do
        beside = beside or striker(snap, here.x + side.x, here.y + side.y) ~= nil
    end
    local found, top = nil, -1
    for _, side in ipairs(beside and SIDES or {}) do
        if M.open(snap, here, side) then
            local front = striker(snap, here.x + side.x, here.y + side.y)
            local blow  = front ~= nil and select(2, combat.spread(snap, front)) or 0
            if blow > top then
                found, top = { x = here.x + side.x, y = here.y + side.y }, blow
            end
        end
    end
    return found
end

return M
