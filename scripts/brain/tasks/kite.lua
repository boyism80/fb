local data    = require("brain.data.combat")
local magic   = require("brain.data.spells")
local battle  = require("brain.policies.battle")
local combat  = require("brain.policies.combat")
local facing  = require("brain.policies.facing")
local party   = require("brain.policies.party")
local score   = require("brain.policies.score")
local spacing = require("brain.policies.spacing")

local M = {}

local offers = setmetatable({}, { __mode = "k" })

local function apart(left, right)
    return math.abs(left.x - right.x) + math.abs(left.y - right.y)
end

local function covering(buffs)
    for _, name in ipairs(buffs or {}) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.trigger == "COVER" then
            return true
        end
    end
    return false
end

-- A covered body shuts its own tile and the four beside it to every mob, and a mob beside it on those four cannot
-- step at all (server mob::cover_blocks_move, the sim's World:shut).
local function covers(snap)
    local centers = {}
    if covering(snap.buffs) and snap.world.x ~= nil then
        table.insert(centers, { x = snap.world.x, y = snap.world.y })
    end
    for _, profile in ipairs(snap.party or {}) do
        local world = profile.world
        if world ~= nil and world.map == snap.world.map and world.x ~= nil and covering(profile.buffs) then
            table.insert(centers, { x = world.x, y = world.y })
        end
    end
    return centers
end

local function barred(centers, tile)
    for _, center in ipairs(centers) do
        if apart(center, tile) <= 1 then
            return true
        end
    end
    return false
end

local function moves(snap, mob, centers)
    if (mob.speed or 0) <= 0 or facing.held(snap, mob) then
        return false
    end
    for _, center in ipairs(centers) do
        if apart(center, mob) == 1 then
            return false
        end
    end
    return true
end

local function chases_me(snap, mob, at)
    local chaser = party.chaser(snap, mob, at or snap.world)
    return chaser ~= nil and chaser.name == snap.self.name
end

local function taken(snap, mob, gone)
    local tiles = {}
    local left  = {}
    for _, other in ipairs(snap.world.mobs or {}) do
        if other.x ~= nil and (other.oid == mob.oid or other.oid == gone) then
            left[other.x .. "," .. other.y] = true
        end
    end
    for _, tile in ipairs(snap.world.occupied or {}) do
        if left[tile.x .. "," .. tile.y] == nil then
            tiles[tile.x .. "," .. tile.y] = true
        end
    end
    for _, other in ipairs(snap.world.mobs or {}) do
        if other.x ~= nil and other.oid ~= mob.oid and other.oid ~= gone then
            tiles[other.x .. "," .. other.y] = true
        end
    end
    for _, member in ipairs(party.members(snap)) do
        if member.world.map == snap.world.map and member.world.x ~= nil then
            tiles[member.world.x .. "," .. member.world.y] = true
        end
    end
    tiles[snap.world.x .. "," .. snap.world.y] = nil
    return tiles
end

-- A chasing mob comes one tile a turn along an axis that shortens the way, the other axis when that tile is shut, and
-- strikes only on the turn after it stands beside its prey (server ai::chase and mob::move_step, the sim's
-- World:approach). From a tile two off it, then, it stands beside me on its very next action whenever one of those
-- tiles is free: both of them lie beside the tile I stand on. gone is a mob the strike ends, whose tile is free then.
-- Whom it comes for is told with me on that tile, as the wait there tells it (awaited): told from the tile I stepped
-- off, a 검황 beside three 흉노 stepped off them by its two 진선, found the mobs nearer to them once there, left the wait
-- and walked back to strike (online 20261127-200129, 20:05:47).
local function landings(snap, facts, tile, mob, gone)
    local centers = covers(snap)
    local found   = {}
    if apart(tile, mob) ~= 2 or moves(snap, mob, centers) == false or chases_me(snap, mob, tile) == false then
        return found
    end
    local shut  = taken(snap, mob, gone)
    local steps = {}
    if tile.x ~= mob.x then
        table.insert(steps, { x = mob.x + (tile.x > mob.x and 1 or -1), y = mob.y })
    end
    if tile.y ~= mob.y then
        table.insert(steps, { x = mob.x, y = mob.y + (tile.y > mob.y and 1 or -1) })
    end
    for _, step in ipairs(steps) do
        if (step.x ~= tile.x or step.y ~= tile.y) and shut[step.x .. "," .. step.y] == nil and
            barred(centers, step) == false and (facts.floor == nil or facts.floor(snap.world.map, step.x, step.y)) then
            table.insert(found, step)
        end
    end
    return found
end

function M.arrives(snap, facts, tile, mob, gone)
    return #landings(snap, facts, tile, mob, gone) > 0
end

local function described(snap)
    local found = {}
    for _, center in ipairs(covers(snap)) do
        table.insert(found, center.x .. "," .. center.y)
    end
    return table.concat(found, " ")
end

-- Struck as they come, the mobs face me from the tiles they step to, and I face each of them as I strike it: a tile
-- is backed while no other striker stands behind me there whichever of its tiles a mob steps to (user 11-28: pick the
-- tile to step to so that the back stays closed as the mob comes).
local function backed(snap, facts, tile)
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) then
            for _, landing in ipairs(landings(snap, facts, tile, mob)) do
                if facing.open(snap, tile, facing.toward(tile, landing)) == false then
                    return false
                end
            end
        end
    end
    return true
end

-- The mobs that stand beside the tile on their very next action, the plan the wait after the step holds to.
function M.expected(snap, facts, tile, gone)
    local found = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and mob.oid ~= gone and combat.hits(mob) and M.arrives(snap, facts, tile, mob, gone) then
            table.insert(found, mob)
        end
    end
    return found
end

function M.freed(snap, facts, gone, on)
    local centers         = covers(snap)
    local shut            = taken(snap, gone, gone.oid)
    local best, top, room = {}, 0, nil
    for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local tile = { x = snap.world.x + side[1], y = snap.world.y + side[2] }
        if shut[tile.x .. "," .. tile.y] == nil and barred(centers, tile) == false and
            (facts.floor == nil or facts.floor(snap.world.map, tile.x, tile.y)) and
            (facts.warp == nil or facts.warp(snap.world.map, tile.x, tile.y) == false) then
            local found, rate, stays = {}, 0, false
            for _, other in ipairs(snap.world.mobs or {}) do
                stays = stays or
                    (other.oid ~= gone.oid and other.x ~= nil and combat.hits(other) and apart(tile, other) <= 1)
            end
            for _, hit in ipairs(stays == false and on or {}) do
                if M.arrives(snap, facts, tile, hit.mob, gone.oid) then
                    found[hit.mob.oid] = true
                    rate               = rate + hit.most / hit.mob.speed
                end
            end
            if stays == false and rate > top then
                best, top, room = found, rate, tile
            end
        end
    end
    return best, room
end

local function fought(snap)
    local memory = snap.record.memory.battle
    local found  = nil
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and apart(mob, snap.world) == 1 and
            (found == nil or (memory ~= nil and memory.oid == mob.oid)) then
            found = mob
        end
    end
    return found ~= nil and chases_me(snap, found) and found or nil
end

local function stride(snap)
    return math.floor(combat.cast(snap) / (snap.pace.step or data.walk) + 0.5)
end

-- Kiting is one answer to the blows of the mob I fight: the strike, and once it lives through it a step to a tile it
-- comes back to on its next action (user 11-27: strike and step in one decision, then wait to strike it as it comes).
-- A step to a tile it does not come back to on that action is no kite: stepped off and then walked back to, a 검황
-- went to and fro beside a 흉노평민 32 times in 170s with 24 strikes (online 20261127-140601, 부여비밀세작의집).
local function offered(snap, facts)
    if offers[snap] == nil then
        local found  = false
        local defend = require("brain.tasks.defend")
        local mob    = score.melee(snap, facts) and defend.attacked(snap, facts) and fought(snap) or nil
        local spot   = function(x, y)
            return apart({ x = x, y = y }, snap.world) == 1 and M.arrives(snap, facts, { x = x, y = y }, mob)
        end
        local place  = mob ~= nil and (spacing.place(snap, facts, stride(snap), function(x, y)
            return spot(x, y) and backed(snap, facts, { x = x, y = y })
        end) or spacing.place(snap, facts, stride(snap), spot)) or nil
        local strike = place ~= nil and place.engaged == true and defend.strike_back(snap, facts) or nil
        if strike ~= nil and strike.kind == ACTION.ATTACK then
            local action = {}
            for key, entry in pairs(strike) do
                action[key] = entry
            end
            local expect, speed = {}, 0
            for _, other in ipairs(M.expected(snap, facts, place)) do
                table.insert(expect, other.oid)
                speed = math.max(speed, other.speed or 0)
            end
            action.after = {
                dest = { map = snap.world.map, x = place.x, y = place.y, range = 0, steps = place.steps, placed = true },
                oid = mob.oid,
                expect = expect,
                speed = speed,
                covers = described(snap),
            }
            found = { action = action, place = place, mob = mob }
        end
        offers[snap] = found
    end
    return offers[snap] or nil
end

function M.strike_step(snap, facts)
    local found = offered(snap, facts)
    return found ~= nil and found.action or nil
end

function M.worth(snap, facts)
    local found = offered(snap, facts)
    if found == nil then
        return nil
    end
    local waited = math.max(0, (found.mob.speed or 0) - combat.cast(snap))
    return require("brain.tasks.defend").value(snap, facts) +
        require("brain.tasks.gather").stepped(snap, facts, found.place, found.place.gain) -
        (found.place.forgone or 0) / (snap.pace.step or data.walk) * waited
end

function M.none(snap, facts)
    return offered(snap, facts) == nil
end

-- The wait lasts while a mob the step expected is still on its way to me within its next action: once none of them
-- stood beside me by then, the plan went wrong and the wait ends (user 11-28: expected three, none came, the counter
-- is off and the hunt walks to them).
local function lapsed(snap)
    local kite = snap.record.memory.kite
    return type(kite) ~= "table" or kite.map ~= snap.world.map or snap.now >= kite.at + kite.speed + combat.cast(snap)
end

local function awaited(snap)
    local kite = snap.record.memory.kite
    if lapsed(snap) then
        return {}
    end
    local wanted = {}
    for _, oid in ipairs(kite.expect or { kite.oid }) do
        wanted[oid] = true
    end
    local centers = covers(snap)
    local found   = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if wanted[mob.oid] and mob.x ~= nil and apart(mob, snap.world) > 1 and moves(snap, mob, centers) and
            chases_me(snap, mob) then
            table.insert(found, mob)
        end
    end
    table.sort(found, function(left, right)
        return (left.oid == kite.oid and 0 or 1) < (right.oid == kite.oid and 0 or 1)
    end)
    return found
end

-- A mob that stands beside me on its next action is waited for where I stand before any blow as well, the wait the
-- kite's step ends in: walked to, a 검황 at its full bar took a step to the 흉노전사 two tiles off that its 극'백호참 had
-- left for the next, which came beside it as it walked (offline profile w4pp seed 7, 218.6s, run 20261127-201927; user
-- 11-28: a mob close by is struck as it comes, not walked to). One a wait already ran out on is walked to.
local function incoming(snap, facts)
    local kite  = snap.record.memory.kite
    local spent = {}
    if type(kite) == "table" and kite.map == snap.world.map and lapsed(snap) then
        for _, oid in ipairs(kite.expect or { kite.oid }) do
            spent[oid] = true
        end
    end
    local found = {}
    if score.melee(snap, facts) and snap.world.x ~= nil then
        for _, mob in ipairs(M.expected(snap, facts, snap.world)) do
            if spent[mob.oid] == nil then
                table.insert(found, mob)
            end
        end
    end
    return found
end

function M.armed(snap, facts)
    return #awaited(snap) > 0 or #incoming(snap, facts) > 0
end

-- A striker that fights from a mob's side takes no step in the gaps of its blows while a mob is beside it or comes to
-- it on its next action: the kite's is the only step of the fight (user 11-28: every step past it is a loss). Stepped
-- in the gap of its swing, a 검황 the 흉노 had come beside after its kite walked off them again and back (offline
-- profile w4pp seed 8, 212.2s, run 20261127-201927).
function M.loose(snap, facts)
    if score.melee(snap, facts) == false then
        return true
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and apart(mob, snap.world) == 1 then
            return false
        end
    end
    return M.armed(snap, facts) == false
end

function M.counter(snap, facts)
    local waiting = awaited(snap)
    local coming  = #waiting == 0 and incoming(snap, facts) or {}
    local mob     = waiting[1] or coming[1]
    local found   = mob ~= nil and battle.target(snap, facts, function(other)
        return other.oid == mob.oid
    end) or nil
    if found ~= nil and found.choice.walk ~= nil then
        local plain = {}
        for key, entry in pairs(found.choice) do
            plain[key] = entry
        end
        plain.walk, plain.approach = nil, nil
        found = setmetatable({ choice = plain }, { __index = found })
    end
    local action = found ~= nil and battle.propose(found) or nil
    if action == nil or action.kind ~= ACTION.ATTACK then
        return nil
    end
    action.counter = true
    action.clear   = "kite"
    if #coming > 0 then
        local expect, speed = {}, 0
        for _, other in ipairs(coming) do
            table.insert(expect, other.oid)
            speed = math.max(speed, other.speed or 0)
        end
        action.arm = { oid = mob.oid, expect = expect, speed = speed, covers = described(snap) }
    end
    return action
end

return M
