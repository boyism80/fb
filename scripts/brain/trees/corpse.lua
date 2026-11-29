local data    = require("brain.data.combat")
local combat  = require("brain.policies.combat")
local escort  = require("brain.policies.escort")
local party   = require("brain.policies.party")
local tree    = require("brain.tree")
local recover = require("brain.tasks.recover")

local when, act = tree.when, tree.act

local M = {}

local function pick(snap)
    return { kind = ACTION.PICK, oids = recover.piles(snap) }
end

local function wear(snap, facts)
    local name = recover.lost(snap, facts)
    return name ~= nil and { kind = ACTION.EQUIP, item = name } or nil
end

local function clear(snap)
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
            return false
        end
    end
    return true
end

M.pick = when(recover.on_pile, act("RECOVER", pick, "pick_corpse"), "on_pile")

-- A piece goes on where no mob stands beside me to strike me meanwhile; beside one, a step off it, a guard or a heal
-- comes first and the piece goes on in the cooldowns between them (gap; user 11-29: the gear back on while keeping off
-- the mobs, the 도사 healing in between).
M.wear = when(clear, act("RECOVER", wear, "wear_lost"), "clear")

M.wear_now = wear

-- Every living crewmate is about me: the crew walks to a pile as one.
function M.together(snap, facts)
    local living = 0
    for _, member in ipairs(party.members(snap)) do
        living = living + (member.self.ghost == false and 1 or 0)
    end
    local crew = escort.present(snap, facts)
    return living == 0 or (crew ~= nil and #crew.members >= living)
end

local function pile_of(snap, facts)
    local found, steps = nil, math.huge
    for _, member in ipairs(party.members(snap)) do
        local fallen = member.fallen
        if member.self.ghost == false and fallen ~= nil and fallen.x ~= nil then
            local far = fallen.map == snap.world.map and
                math.abs(fallen.x - snap.world.x) + math.abs(fallen.y - snap.world.y) or math.huge
            if found == nil or far < steps then
                found, steps = fallen, far
            end
        end
    end
    return found, steps
end

-- A crewmate back on its feet with its pile still lying where it fell is walked there by the whole crew, the vanguard
-- ahead, the nearest pile first and one at a time, and the crew fights what stands in the way (user 11-29: the crew
-- helps a member find its corpse, a fight on the way being no reason to leave it). Left to it alone, a 검성 back from
-- the shrine with 20,251 hp walked to its pile among 25 흉노 while its crew stayed out, and fled 52s on (online
-- 20261128-113738, 11:43:10-11:44:02). Beside the pile the crew waits for it to be picked up, fighting what comes.
local function lead(snap, facts)
    if party.fronts(snap, facts) == false or M.together(snap, facts) == false then
        return nil
    end
    local pile, steps = pile_of(snap, facts)
    if pile == nil then
        return nil
    elseif steps > 1 then
        return { kind = ACTION.MOVE, dest = { map = pile.map, x = pile.x, y = pile.y, range = 1 } }
    else
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.x ~= nil and combat.hits(mob) and combat.seeks(mob) then
                return nil
            end
        end
        return { kind = ACTION.HOLD }
    end
end

M.escort = act("FIELD", lead, "to_corpse")

-- My own pile I walk to with my crew about me, as its vanguard leading it there or, behind the vanguard, once the pile
-- is within my sight: walked to alone, the 검성 above went in ahead of its crew.
function M.escorted(snap, facts)
    if #(snap.party or {}) == 0 then
        return true
    end
    local death = snap.record.death
    return M.together(snap, facts) and (party.fronts(snap, facts) or
        (death.map == snap.world.map and math.abs(death.x - snap.world.x) <= data.sight.x and
            math.abs(death.y - snap.world.y) <= data.sight.y))
end

return M
