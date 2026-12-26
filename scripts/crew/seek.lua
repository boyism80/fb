local combat = require("crew.data.combat")
local peer   = require("crew.peer")

local M = {}

function M.advert(mine, mates)
    local members = {}
    for _, member in ipairs({ mine, table.unpack(mates) }) do
        local self   = member.self
        local world  = member.world or {}
        local weapon = nil
        for _, slot in ipairs(member.gear or {}) do
            weapon = weapon or (slot.type == "WEAPON" and slot.names[1] or nil)
        end
        local spells = {}
        for _, learned in ipairs(member.spells or {}) do
            spells[#spells + 1] = { name = learned.name, slot = learned.slot }
        end
        members[#members + 1] = {
            name      = self.name,
            class     = self.class,
            promotion = self.promotion or 0,
            level     = self.level,
            max_hp    = self.max_hp,
            max_mp    = self.max_mp,
            defense   = self.defense or 0,
            hit       = self.hit or 0,
            dam       = self.dam or 0,
            int       = self.int or 0,
            sip       = self.sip or 0,
            passes    = self.passes == true,
            map       = world.map or 0,
            x         = world.x or 0,
            y         = world.y or 0,
            armed     = member.gear ~= nil,
            weapon    = weapon,
            spells    = spells,
            buffs     = member.buffs or {},
        }
    end
    return members
end

function M.profile(member)
    return {
        self   = {
            name      = member.name,
            class     = member.class,
            promotion = member.promotion,
            level     = member.level,
            max_hp    = member.max_hp,
            max_mp    = member.max_mp,
            defense   = member.defense,
            hit       = member.hit,
            dam       = member.dam,
            int       = member.int,
            sip       = member.sip,
            passes    = member.passes,
        },
        spells = member.spells,
        buffs  = member.buffs,
        gear   = member.armed and { { type = "WEAPON", names = { member.weapon } } } or nil,
        world  = { map = member.map, x = member.x, y = member.y },
    }
end

function M.fits(mine, theirs)
    if (#mine > 1 and #theirs > 1) or #mine + #theirs > combat.party.size then
        return false
    end
    for _, a in ipairs(mine) do
        for _, b in ipairs(theirs) do
            if peer.same(a, b) == false then
                return false
            end
        end
    end
    return true
end

function M.candidates(mine, adverts, barred)
    local found = {}
    for _, entry in ipairs(adverts) do
        if barred(entry) ~= true and M.fits(mine, entry.members) then
            found[#found + 1] = entry
        end
    end
    table.sort(found, function(left, right)
        local a = math.abs(left.members[1].level - mine[1].level)
        local b = math.abs(right.members[1].level - mine[1].level)
        return a < b or (a == b and left.name < right.name)
    end)
    return found
end

return M
