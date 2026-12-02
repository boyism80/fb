local data     = require("brain.data.combat")
local items    = require("brain.data.items")
local magic    = require("brain.data.spells")
local bag      = require("brain.policies.bag")
local combat   = require("brain.policies.combat")
local danger   = require("brain.policies.danger")
local escort   = require("brain.policies.escort")
local facing   = require("brain.policies.facing")
local ground   = require("brain.policies.ground")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")
local spacing  = require("brain.policies.spacing")
local survival = require("brain.policies.survival")
local terrain  = require("brain.policies.terrain")
local value    = require("brain.policies.value")
local query    = require("brain.query")
local snapshot = require("brain.snapshot")
local ledger   = require("brain.ledger")
local trace    = require("brain.trace")

local M = {}

local function copy(source, changes)
    local result = {}
    for key, entry in pairs(source) do
        result[key] = entry
    end
    for key, entry in pairs(changes) do
        result[key] = entry
    end
    return result
end

local function slots(snap)
    local found = {}
    for _, learned in ipairs(snap.spells or {}) do
        found[learned.name] = learned.slot
    end
    return found
end

local function restore(effect, maximum)
    if effect == nil then
        return 0
    elseif effect.full then
        return maximum
    end
    return (effect.ratio or 0) * maximum + math.max(0, effect.amount or 0)
end

local function occupant(snap, x, y, except)
    for _, other in ipairs(snap.world.mobs or {}) do
        if other.x == x and other.y == y and other.oid ~= except then
            return other
        end
    end
    return nil
end

local function blocked(snap, facts, mob, depth, from)
    local origin = from or snap.world
    if mob.x == nil or origin.x == nil or origin.y == nil then
        return true
    end
    local dx = mob.x - origin.x
    local dy = mob.y - origin.y
    if (dx ~= 0 and dy ~= 0) or math.abs(dx) + math.abs(dy) ~= depth + 1 then
        return true
    end
    local sx = dx == 0 and 0 or (dx > 0 and 1 or -1)
    local sy = dy == 0 and 0 or (dy > 0 and 1 or -1)
    for i = 1, depth do
        local x = origin.x + sx * i
        local y = origin.y + sy * i
        if facts.floor ~= nil and facts.floor(snap.world.map, x, y) ~= true then
            return true
        end
        if occupant(snap, x, y, mob.oid) ~= nil then
            return true
        end
        for _, member in ipairs(snap.party or {}) do
            if member.world ~= nil and member.world.map == snap.world.map and member.world.x == x and member.world.y == y then
                return true
            end
        end
        for _, tile in ipairs(snap.world.occupied or {}) do
            if tile.x == x and tile.y == y then
                return true
            end
        end
    end
    return false
end

-- A swing splashes the tiles at my sides and my back as I face the mob it hits, each blow 8 times under 투명, as the
-- server's swing does (interaction on_attack, lib.interaction damage); only a swing from beside the mob has those
-- tiles known. Counted round the mob, the splash was credited on tiles the server never hits.
local function splashed(snap, mob, damage)
    local found = {}
    if mob.x == nil or damage <= 0 or math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) ~= 1 then
        return found
    end
    local x, y   = snap.world.x, snap.world.y
    local dx, dy = mob.x - x, mob.y - y
    local active = {}
    for _, name in ipairs(snap.buffs or {}) do
        active[name] = true
    end
    for name, splash in pairs(magic.splashes or {}) do
        if active[name] then
            local tiles = splash.sides == 1 and { { x - dx, y - dy } } or { { x + dy, y + dx }, { x - dy, y - dx } }
            for _, tile in ipairs(tiles) do
                local other = occupant(snap, tile[1], tile[2], mob.oid)
                if other ~= nil then
                    table.insert(found, { mob = other, damage = damage * splash.rate })
                end
            end
        end
    end
    return found
end

-- A strike that sweeps the tiles past the mob I face (cone: steps ahead, steps aside) strikes every mob on them, turned
-- the way I face: 어검술 the tile ahead and the three behind it, 극'백호참 nine (spells 1017, 1022). Counted as one blow
-- on the mob faced, 어검술 at two thirds of the hp was never better than 백호참 at half and went uncast in 72 minutes of
-- nine 검황 (offline profile wppp, run 20261124-114421).
local function swept(snap, mob, cone, damage)
    local found = {}
    if cone == nil or mob.x == nil or snap.world.x == nil then
        return found
    end
    local fx, fy = mob.x - snap.world.x, mob.y - snap.world.y
    if math.abs(fx) + math.abs(fy) ~= 1 then
        return found
    end
    for _, tile in ipairs(cone) do
        local other = occupant(snap, snap.world.x + fx * tile[1] - fy * tile[2],
            snap.world.y + fy * tile[1] + fx * tile[2], mob.oid)
        if other ~= nil then
            table.insert(found, { mob = other, damage = damage })
        end
    end
    return found
end

-- The floor as a blow leaves it: the mobs it ends strike no more, and one it only hurts strikes as before. Left on
-- the floor, the eight 흉노 a 포효검황 would have ended or all but ended were all still coming for the 검황 that had
-- just spent half its hp on it, and the cast was worth -962,605,925, last of seven actions, where it ended six of them
-- at once (offline profile wppp seed 6, 210s, run 20261124-114421, replayed in a brain unit probe; it was cast once in
-- 72 minutes of nine such crews).
local function thinned(snap, entry, mob)
    local ended = {}
    local some  = false
    if mob.oid ~= nil and (mob.hp or 0) > 0 and (entry.damage or 0) >= (mob.hp or 0) * (mob.ratio or 1) then
        ended[mob.oid] = true
        some           = true
    end
    for _, hit in ipairs(entry.extra or {}) do
        if hit.mob.oid ~= nil and hit.damage >= (hit.mob.hp or 0) * (hit.mob.ratio or 1) then
            ended[hit.mob.oid] = true
            some               = true
        end
    end
    if some == false then
        return snap
    end
    local mobs = {}
    for _, other in ipairs(snap.world.mobs or {}) do
        if ended[other.oid] == nil then
            table.insert(mobs, other)
        end
    end
    return setmetatable({ world = setmetatable({ mobs = mobs }, { __index = snap.world }) }, { __index = snap })
end

-- A blow that strikes several tiles and then waits out a delay is cast once where it could have been cast anywhere
-- on the floor, so the mobs it catches now are worth what they are past the mobs it catches at a cast like any other
-- there, the floor's mobs a tile over the tiles it strikes (user 11-25: a blow with a long delay is spent where the
-- mobs crowd, not on one or two). With none held back for the delay, 극'백호참 at 5,721,000 went ahead of 백호참 at
-- 5,720,000 on a 흉노평민 alone, sixty seconds of it for ten mana (brain unit probe, 검성 beside two 진선, 11-25).
-- A mob it catches is worth the share of its whole hp the blow takes, as the mob aimed at is (share): one all but
-- dead already is ended by any blow. Counted whole for ending it, the 흉노 a 포효검황 had left at a tenth to four tenths
-- of their hp were worth a full kill each to the 혈겁만파 four seconds later, and a 검성 spent half its bar on them, 300만
-- hp in eleven seconds with its 백호참, its two 진선 came to the next floor at 0.5% and 2% of their mana and it died
-- there (online 20261124-194600, 19:49:54-19:50:14).
local function held_back(snap, mob, entry)
    if entry == nil or (entry.delay or 0) <= 0 or (entry.tiles or 0) <= 1 then
        return 0
    end
    local floor = ground.floor_at(snap.world.map)
    return (floor ~= nil and floor.density or 0) * (entry.tiles - 1) * combat.gain(mob, snap) * math.min(1, (entry.damage or 0) / math.max(mob.hp or 0, 1))
end

local function aside_gain(snap, extra, mob, entry)
    local total = 0
    for _, hit in ipairs(extra or {}) do
        local remaining = (hit.mob.hp or 0) * (hit.mob.ratio or 1)
        if remaining > 0 then
            total = total + combat.gain(hit.mob, snap) * math.min(hit.damage, remaining) / math.max(hit.mob.hp or 0, 1)
        end
    end
    return total - held_back(snap, mob, entry)
end

local RECENT = 2

local function beside(snap, mob)
    return mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 and combat.hits(mob)
end

local function margin(world, mob)
    return math.abs(mob.x - world.x) + math.abs(mob.y - world.y) == 1 and data.aggro.melee or data.aggro.ranged
end

local function alone(snap, mob)
    for _, other in ipairs(snap.world.mobs or {}) do
        if other.oid ~= mob.oid and other.attack ~= "RETALIATE" and beside(snap, other) then
            return false
        end
    end
    return true
end

local aims = setmetatable({}, { __mode = "k" })

local strikes = setmetatable({}, { __mode = "k" })

-- The crewmate, or me, a mob strikes for want of reaching the one it comes for (ai::chase): the one that dealt it most
-- stands off its side, and one beside it was struck within two of its blows. The blow is the record, where the damage
-- dealt only foretells: told by the damage alone, two 흉노평민 beside a 진선 that struck it from 601,200 to 364,784
-- hp counted as its 귀검's, so its 금강불체 was worth nothing at any hp, its 공력증강 looked safe, a step off spared
-- nothing and the 귀검 drew neither (offline profile wppp seed 0, 244.6-245.9s, run 20261122-072527). Two struck
-- beside it leave the blow unnamed.
function M.striking(snap, mob)
    local known = strikes[snap]
    if known == nil then
        known         = {}
        strikes[snap] = known
    end
    local key = tostring(mob.oid)
    if known[key] ~= nil then
        return known[key] or nil
    end
    local crew = { snap }
    for _, other in ipairs(party.members(snap)) do
        table.insert(crew, other)
    end
    local lead, most = nil, 0
    for _, other in ipairs(crew) do
        local world = other.world
        if other.self.ghost ~= true and world.map == snap.world.map and world.x ~= nil then
            local entry = other == snap and (snap.record.memory.dealt or {})[key] or (other.dealt or {})[key]
            local hurt  = entry ~= nil and (other ~= snap or entry.map == snap.world.map) and entry.damage or 0
            if hurt > most then
                lead, most = other, hurt
            end
        end
    end
    local found = false
    if mob.x ~= nil and combat.hits(mob) and lead ~= nil and math.abs(mob.x - lead.world.x) + math.abs(mob.y - lead.world.y) ~= 1 then
        for _, other in ipairs(crew) do
            local world = other.world
            if other ~= lead and other.self.ghost ~= true and world.map == snap.world.map and world.x ~= nil and math.abs(mob.x - world.x) + math.abs(mob.y - world.y) == 1 and other.self.struck ~= nil and other.self.struck <= (mob.speed or 0) * RECENT then
                found = found == false and other or nil
            end
        end
    end
    known[key] = found or false
    return found or nil
end

-- Whom a mob strikes, a member of my crew or me: "ME" for the member, "OTHER" for someone else, "UNKNOWN" where the
-- records cannot tell. The server keeps a mob on its target and turns it only to whoever dealt it most once that one
-- is ahead by the margin a switch takes (ai::retarget, data.aggro: melee from beside the mob, ranged from afar), and
-- what each dealt it never fades while the dealer stays on its floor (threat). Short of that margin it may strike
-- either, and one whose target is not beside it walks to it and, where it cannot get through, strikes whoever stands
-- beside it (ai::chase): counted on its target, a 흉노전사 its 검황 led on but could not reach struck a poet that had
-- charged to 1,250 hp for it, and the poet died (offline profile wppp seed 0, 219.9s, run 20261120-101719). A mob nobody dealt anything is mine if I fight it, as my first blow makes it so; otherwise it strikes nobody
-- if it only hits back, and the nearest it saw when it woke if it seeks: me, if no crewmate is in its sight. A blow I
-- just took with no other striker beside me names the one beside me. Counted on me for standing beside me, a 흉노 its
-- 검황 held made a poet strike back with 지진 142 times and weigh its blows as if the mob were its own (offline profile
-- wppp, run 20261120-071051; user 11-20: a mob beside me is not a mob on me).
function M.aim(snap, mob, member)
    local known = aims[snap]
    if known == nil then
        known      = {}
        aims[snap] = known
    end
    local key = member.self.name .. "|" .. tostring(mob.oid)
    if known[key] ~= nil then
        return known[key]
    end
    local oid  = tostring(mob.oid)
    local crew = { snap }
    for _, other in ipairs(party.members(snap)) do
        table.insert(crew, other)
    end
    local mine, most, lead, near = 0, 0, nil, false
    for _, other in ipairs(crew) do
        local world = other.world
        if other.self.ghost ~= true and world.map == snap.world.map and world.x ~= nil then
            local entry = other == snap and (snap.record.memory.dealt or {})[oid] or (other.dealt or {})[oid]
            local hurt  = entry ~= nil and (other ~= snap or entry.map == snap.world.map) and entry.damage or 0
            if other.self.name == member.self.name then
                mine = hurt
            else
                if hurt > most then
                    most, lead = hurt, other
                end
                near = near or (math.abs(world.x - mob.x) <= data.sight.x and math.abs(world.y - mob.y) <= data.sight.y)
            end
        end
    end
    local found  = nil
    local struck = M.striking(snap, mob)
    if struck ~= nil then
        found = struck.self.name == member.self.name and "ME" or "OTHER"
    elseif mine > 0 and mine > most * margin(member.world, mob) then
        found = "ME"
    elseif lead ~= nil and most > mine * margin(lead.world, mob) then
        found = margin(lead.world, mob) == data.aggro.melee and "OTHER" or "UNKNOWN"
    elseif member.self.name == snap.self.name and beside(snap, mob) and M.struck(snap, mob) and alone(snap, mob) then
        found = "ME"
    elseif mine > 0 or most > 0 then
        found = "UNKNOWN"
    elseif member.self.name == snap.self.name and (snap.record.memory.battle or {}).oid == mob.oid then
        found = "ME"
    elseif mob.attack == "RETALIATE" then
        found = "OTHER"
    else
        found = near and "UNKNOWN" or "ME"
    end
    known[key] = found
    return found
end

-- A mob beside me attacks me unless it strikes someone else (aim). Counting every retaliating neighbour made a 43 hp
-- commoner flee from a stag and a squirrel that stood still beside it (job gather_offering, online 03:16:55);
-- counting only my target left a commoner hit 100ms ago by the one squirrel beside it walking off instead of hitting
-- back (state pure 6).
function M.attacking(snap, mob)
    return beside(snap, mob) and M.aim(snap, mob, snap) ~= "OTHER"
end

-- Struck means struck by a mob beside me within its own attack interval, not struck at any time before:
-- one blow two minutes earlier kept a full hp commoner "under attack" for good (job gather_offering).
function M.struck(snap, mob)
    return snap.self.struck ~= nil and snap.self.struck <= (mob.speed or 0) * RECENT
end

function M.pressed(snap)
    for _, mob in ipairs(snap.world.mobs or {}) do
        if M.attacking(snap, mob) and M.struck(snap, mob) then
            return true
        end
    end
    return false
end

local bursts = setmetatable({}, { __mode = "k" })

-- Asked whether my life is at stake (all), a mob beside me while I am being struck counts as striking me whomever it
-- is held on, as one that cannot reach its own target strikes whoever stands beside it (aim): counted by aim alone,
-- two 진선 at 0% to 12% of their bars under the 흉노 their 검황 had hurt most never weighed flight or 금강불체 and healed
-- on until they died (online 20261120-203417, 20:38:07-20:38:13).
function M.burst(snap, all)
    local known = bursts[snap]
    if known == nil then
        known        = {}
        bursts[snap] = known
    end
    local key = all == true and "all" or "mine"
    if known[key] ~= nil then
        return known[key]
    end
    local attackers = {}
    for _, other in ipairs(snap.world.mobs or {}) do
        if M.attacking(snap, other) or (all == true and beside(snap, other) and combat.hits(other) and M.struck(snap, other)) then
            table.insert(attackers, { mob = other, count = 1 })
        end
    end
    known[key] = #attackers > 0 and combat.imminent(snap, attackers) or 0
    return known[key]
end

local presents = setmetatable({}, { __mode = "k" })

-- Where I and the mobs in sight stand, as a fight weighed at one decision holds at the next only while nobody has
-- moved: the blows within a cast, the room to step off and the charge's exposure all go by the tiles, and kept by the
-- mobs alone a check could reuse a 공력증강 weighed with no mob beside me after one had stepped beside me.
function M.present(snap)
    if presents[snap] == nil then
        local spots = {}
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.x ~= nil then
                table.insert(spots, tostring(mob.oid) .. "@" .. mob.x .. "," .. mob.y)
            end
        end
        table.sort(spots)
        presents[snap] = tostring(snap.world.x) .. "," .. tostring(snap.world.y) .. "|" .. table.concat(spots, ";")
    end
    return presents[snap]
end

local reaches = setmetatable({}, { __mode = "k" })

function M.reachable(snap)
    if reaches[snap] ~= nil then
        return reaches[snap]
    end
    local worst = 0
    for _, other in ipairs(snap.world.mobs or {}) do
        if combat.hits(other) then
            worst = math.max(worst, combat.spike(snap, { { mob = other, count = 1 } }))
        end
    end
    reaches[snap] = worst
    return worst
end

local function bears(snap, facts, mob, choice)
    local mobs = {}
    for _, seen in ipairs(snap.world.mobs or {}) do
        if seen.oid ~= mob.oid then
            table.insert(mobs, seen)
        elseif (seen.hp or 0) * (seen.ratio or 1) > choice.damage then
            table.insert(mobs,
                copy(seen, { ratio = ((seen.hp or 0) * (seen.ratio or 1) - choice.damage) / math.max(seen.hp or 1, 1) }))
        end
    end
    local after = copy(snap, {
        self = copy(snap.self, { hp = snap.self.hp - choice.hp, mp = math.max(0, (snap.self.mp or 0) - choice.mp) }),
        world = copy(snap.world, { mobs = mobs }),
    })
    return danger.fatal(after, facts) == nil
end

local closings = setmetatable({}, { __mode = "k" })
local comings  = setmetatable({}, { __mode = "k" })

function M.arrivals(snap, all)
    local known = comings[snap]
    if known == nil then
        known         = {}
        comings[snap] = known
    end
    local key = all == true and "all" or "mine"
    if known[key] == nil then
        local found = {}
        -- Under 차폐 no mob steps onto the tiles beside me, so one not there yet is beside me no sooner than it ends
        -- (mob cover_blocks_move).
        local shut  = combat.covered(snap)
        for _, other in ipairs(snap.world.mobs or {}) do
            if other.x ~= nil and combat.hits(other) and (all == true or M.aim(snap, other, snap) ~= "OTHER") and (combat.seeks(other) or M.attacking(snap, other)) then
                local gap = math.abs(other.x - snap.world.x) + math.abs(other.y - snap.world.y) - 1
                local at  = gap * (other.speed or math.huge)
                if gap > 0 and shut > at then
                    at = shut
                end
                if at == at and at < math.huge then
                    table.insert(found, { mob = other, at = at })
                end
            end
        end
        table.sort(found, function(left, right)
            return left.at < right.at
        end)
        known[key] = found
    end
    return known[key]
end

function M.closing(snap, all)
    local known = closings[snap]
    if known == nil then
        known          = {}
        closings[snap] = known
    end
    local key = all == true and "all" or "mine"
    if known[key] ~= nil then
        return known[key]
    end
    local window    = 2 * combat.cast(snap)
    local attackers = {}
    for _, arrival in ipairs(M.arrivals(snap, all)) do
        if arrival.at <= window then
            table.insert(attackers, { mob = arrival.mob, count = 1 })
        end
    end
    known[key] = #attackers > 0 and combat.imminent(snap, attackers) or 0
    return known[key]
end

local function gated(snap, facts, mob)
    if facts.warp == nil then
        return false
    end
    for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        if facts.warp(snap.world.map, mob.x + side[1], mob.y + side[2]) then
            return true
        end
    end
    return false
end

-- The ambush lands behind the mob or beside it (the server tries those tiles in turn) and only asks
-- whether the tile is free, not whether I can walk on from there. A rogue that landed in a sealed
-- two-tile pocket reached no ground any more: the group plan vanished, the poet left and the rogue stood
-- there 220s (profile 50+65 form, 682-685s). A tile I cannot walk back from is taken only when it still
-- reaches every map I reach now, so an ambush out of such a pocket stays open.
local function strands(snap, facts, mob)
    if facts.steps == nil or facts.reach == nil then
        return false
    end
    local dx, dy = mob.x - snap.world.x, mob.y - snap.world.y
    local here   = nil
    for _, tile in ipairs({ { mob.x + dx, mob.y + dy }, { mob.x + dy, mob.y + dx }, { mob.x - dy, mob.y - dx } }) do
        local back = tile[1] >= 0 and tile[2] >= 0 and facts.steps(snap.world.map, tile[1], tile[2], { { x = snap.world.x, y = snap.world.y, range = 0 } }) or nil
        if back ~= nil and back[1] == false then
            here        = here or facts.reach({}, {}, {
                map = snap.world.map,
                x = snap.world.x,
                y = snap.world.y,
                level = snap.self.level
            })
            local there = facts.reach({}, {}, { map = snap.world.map, x = tile[1], y = tile[2], level = snap.self.level })
            if here == nil or there == nil then
                return true
            end
            for map in pairs(here) do
                if there[map] == nil then
                    return true
                end
            end
        end
    end
    return false
end

-- The server lands the ambush behind the mob, else beside it, on a tile that is floor and free, and casts
-- nothing at all when none is. Its cost is 0 mp, so the cast still reads as done and the rogue stays cloaked:
-- among three stags it cast 2050 ambushes for 15 kills in 736s and never swung (RO seed 2, map 63).
-- Landed behind, the rogue faces the way the mob faces and the server doubles a blow on its back
-- (life::calculate_damage); landed beside, it faces the mob's flank and the blow is a plain one.
local function lands(snap, facts, mob)
    local dx, dy = mob.x - snap.world.x, mob.y - snap.world.y
    for index, tile in ipairs({ { mob.x + dx, mob.y + dy }, { mob.x + dy, mob.y + dx }, { mob.x - dy, mob.y - dx } }) do
        local free = facts.floor == nil or facts.floor(snap.world.map, tile[1], tile[2])
        for _, other in ipairs(snap.world.mobs or {}) do
            free = free and (other.x ~= tile[1] or other.y ~= tile[2])
        end
        for _, profile in ipairs(snap.party or {}) do
            local member = escort.member(profile)
            free         = free and (member.world.map ~= snap.world.map or member.world.x ~= tile[1] or member.world.y ~= tile[2])
        end
        if free then
            return index == 1 and magic.back_attack or 1
        end
    end
    return nil
end

-- Sides of a tile in the server's direction order: top, right, bottom, left.
local SIDES = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

-- The ambush sets me past the object on the tile in front of me, mob or character: the server lands me behind it,
-- else on its left, else on its right, on the first of them that is floor and free (spell 비영승보), and casts nothing
-- when none is. A crewmate standing in a one-tile way is so jumped instead of waited on: a poet in the neck of
-- 흑해골굴1 kept its rogue off the skeletons beyond it (online trio 095311; user 11-14). A landing on a warp would end
-- on another floor, so there is no jump then.
function M.ambush(snap)
    for name, slot in pairs(slots(snap)) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.role == "AMBUSH" and (spell.mp or 0) <= (snap.self.mp or 0) then
            return { key = name, maneuver = { kind = MANEUVER.CAST, slot = slot, self = false, cost = spell.mp or 0 } }
        end
    end
    return nil
end

function M.vault(snap, facts, x, y)
    local dx, dy = x - snap.world.x, y - snap.world.y
    if math.abs(dx) + math.abs(dy) ~= 1 then
        return nil
    end
    local found = M.ambush(snap)
    if found == nil then
        return nil
    end
    local taken = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
        end
    end
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, profile in ipairs(snap.party or {}) do
        local member = escort.member(profile)
        if member.world.map == snap.world.map and member.world.x ~= nil then
            taken[member.world.x .. "," .. member.world.y] = true
        end
    end
    local facing = dx > 0 and 2 or dx < 0 and 4 or dy < 0 and 1 or 3
    for _, turn in ipairs({ 0, 3, 1 }) do
        local side   = SIDES[(facing - 1 + turn) % 4 + 1]
        local tx, ty = x + side[1], y + side[2]
        if tx >= 0 and ty >= 0 and taken[tx .. "," .. ty] == nil and (facts.floor == nil or facts.floor(snap.world.map, tx, ty)) then
            if facts.warp ~= nil and facts.warp(snap.world.map, tx, ty) then
                return nil
            end
            found.x, found.y = tx, ty
            return found
        end
    end
    return nil
end

-- A walk stopped at whatever stands in front of me, mob, character or npc, goes on past it by the ambush before any
-- way round when the landing is nearer the place the walk is for than I stand (user 11-18: the ambush passes all of
-- them and is tried first). A landing no nearer is no jump, so two tiles are never jumped between.
function M.vault_toward(snap, facts, x, y, gx, gy)
    local over = M.vault(snap, facts, x, y)
    if over == nil then
        return nil
    end
    local here = math.abs(gx - snap.world.x) + math.abs(gy - snap.world.y)
    return math.abs(gx - over.x) + math.abs(gy - over.y) < here and over or nil
end

function M.vault_past(brain, bot, event, x, y)
    if event.type ~= "OCCUPIED" or event.x == nil or event.oid == nil then
        return false
    end
    local snap = snapshot.take(brain, bot)
    local over = M.vault_toward(snap, query.bind(brain, bot, snap), event.x, event.y, x, y)
    if over == nil then
        return false
    end
    local before = bot:position()
    local leapt  = brain:engage(bot, event.oid, over.maneuver)
    local after  = bot:position()
    log("debug", string.format("[brain:vault] bot=%s over %d to %d,%d %s", bot:name(), event.oid, over.x, over.y,
        leapt.type))
    return before[1] ~= after[1] or before[2] ~= after[2]
end

local function sighted(snap, mob)
    return mob.x == nil or (math.abs(mob.x - snap.world.x) <= data.sight.x and math.abs(mob.y - snap.world.y) <= data.sight.y)
end

local function taken(snap, mob, name, assist)
    local weak = combat.debuffs(snap, copy(mob, { applied = combat.marks(snap, mob.oid), assist = assist }))
    for _, choice in ipairs(combat.options(snap, combat.exposed(mob, weak)).offense) do
        if choice.name == name then
            return choice.damage
        end
    end
    return 0
end

local function candidates(snap, facts, mob, state, reachable)
    local target    = combat.exposed(mob, combat.debuffs(snap, copy(mob, { applied = state.applied })))
    local options   = combat.options(snap, target)
    local known     = slots(snap)
    local cast      = combat.cast(snap) + combat.cooldown(snap)
    local swing     = data.swing
    local found     = {}
    local spendable = recovery.spendable(snap)
    local free      = recovery.free(snap)
    local seen      = sighted(snap, mob)
    -- The swing and the cast keep apart cooldowns: what I cast or drink while my swing still cools takes from the fight
    -- only the part that outlasts the cooldown (overlap), and the blows that land meanwhile land all the same. Counted
    -- whole, a rogue beside its mob waited out its swing after 투명 238 times where 비영승보 would have struck in the
    -- gap (online 120559); taken off the blows as well, a poet among skeletons weighed every action safe, never fled
    -- and died charging (offline WA+PO 세작 seed 6, run 15:41).
    local beside    = mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1
    local cooling   = beside and combat.backswing(snap) or 0
    -- A mob I cannot walk to is fought only with what I aim at it from here: a drink or a buff opens a fight my blows
    -- go on with, and weighed so, a warrior that could not walk round its poet to a skeleton drank 동동주 at it 331
    -- times a minute (offline WA+PO 세작 seed 0, run 18:35).
    -- A spell the server still delays (its time left comes on the buff packet, buff_left) cannot be cast; offered, it
    -- would be refused with a message and nothing done.
    local add       = function(entry)
        local spell_ = magic.spells[entry.key or ""]
        if snap.record.memory.sweeping ~= nil and spell_ ~= nil and (spell_.hp_cost ~= nil or spell_.hp_spend ~= nil) then
            return
        end
        local aimed   = entry.aimed == true or (entry.maneuver.kind == MANEUVER.CAST and entry.maneuver.self ~= true)
        local limit   = entry.kind == "HEAL" and spendable or free
        local delayed = combat.ready(snap, entry.key) == false
        if reachable == false and (aimed == false or entry.moves == true) then
            return
        end
        if entry.kind ~= "SWING" then
            entry.overlap = math.min(entry.time, cooling)
        end
        if state.refused[entry.key] == nil and delayed == false and ((entry.mp or 0) <= limit or entry.drain) and (seen or aimed == false) then
            table.insert(found, entry)
        end
    end
    table.sort(options.offense, function(left, right)
        return left.damage > right.damage
    end)
    local adjacent = mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1
    local burst    = M.burst(snap)
    local opener   = combat.opener(snap, mob)
    -- A strike that spends all the mana there is needs none kept for it, and a spell short of mana drinks the least
    -- dose that makes it up and is cast next (user 11-12). Kept for the strike, all the mana was held back, and a rogue
    -- that knew 백열장 never cast it at the mobs on its poet while carrying 5000 doses (offline RO+PO 세작, run 00:27).
    -- Nor is any kept beside a crewmate that pours its mana into mine (recovery.frugal).
    local frugal   = recovery.frugal(snap)
    local reserve  = frugal and 0 or math.max(recovery.spare(snap), opener ~= nil and opener.mp or 0)
    local doses    = frugal and recovery.doses(snap, "mp") or {}
    local mp       = snap.self.mp or 0
    -- A spell that spends all the mana (헬파이어) is cast with what there is, so nothing is kept back for it and it is
    -- not drunk for: its damage grows with the mana held, and the refill after it (a dose for 공력증강, then 공력증강,
    -- restore.refuel) is what its mana costs, the price a point of mana already carries (value.spend).
    for _, choice in ipairs(options.offense) do
        local spell   = magic.spells[choice.name]
        local area    = spell ~= nil and spell.role == "AREA"
        local boxed   = area and spell.box ~= nil
        local close   = area and spell.type == "NORMAL" and spell.sight ~= true and boxed == false
        local out     = boxed and (mob.x == nil or math.abs(mob.x - snap.world.x) > spell.box.x or math.abs(mob.y - snap.world.y) > spell.box.y)
        local drain   = spell ~= nil and spell.drain == true
        local dose    = nil
        -- A cast of my hp on every mob in its reach that comes back once in minutes belongs to its plan alone
        -- (policies.sweep; user 11-30: the fight does not cast it): weighed among a fight's strikes, a 검성 cast
        -- 포효검황 at 73% of its hp on ten 흉노 with no 진백호령 and no curse waited for (online 20261130-124316, 74.1s).
        local planned = area and spell.hp_spend ~= nil and type(spell.delay) == "number" and spell.delay > 0
        if drain == false and choice.mp + reserve > mp then
            for _, entry in ipairs(doses) do
                dose = dose or (mp + math.min(entry.amount, (snap.self.max_mp or 0) - mp) >= choice.mp + reserve and entry or nil)
            end
        end
        local usable = drain and mp > 0 or drain == false and (choice.mp + reserve <= mp or dose ~= nil)
        if choice.damage > 0 and known[choice.name] ~= nil and usable and planned == false and (choice.hp >= 0 or snap.self.hp + choice.hp > burst) and ((close or choice.front) == false or adjacent) and
            out ~= true then
            local extra = {}
            if area then
                for _, other in ipairs(combat.caught(snap, mob, spell)) do
                    table.insert(extra, {
                        mob = other,
                        damage = spell.physical == true and taken(snap, other, choice.name) or choice.damage
                    })
                end
            end
            local drunk = dose ~= nil and math.min(dose.amount, (snap.self.max_mp or 0) - mp) or 0
            local model = dose ~= nil and facts.item(dose.name) or nil
            add({
                key = choice.name,
                kind = "CAST",
                time = dose ~= nil and 2 * cast or cast,
                damage = choice.damage,
                mp = choice.mp - drunk,
                hp = choice.hp,
                delay = choice.delay,
                drain = drain or nil,
                price = dose ~= nil and model ~= nil and model.price or nil,
                extra = extra,
                tiles = area and combat.span(spell) or nil,
                aimed = dose ~= nil or nil,
                maneuver = dose ~= nil and { kind = MANEUVER.USE, item = dose.name } or { kind = MANEUVER.CAST, slot = known[choice.name], cost = choice.mp }
            })
        end
    end
    -- A strike short of mana is drunk for as a spell is, by the bot whose strike spends all its mana: offered only
    -- with the mana already there, a rogue among its doses started four fights in five under the 60 its 필살검무
    -- costs and swung instead (online 120559, 123007).
    for _, choice in ipairs(options.strike) do
        local dose = nil
        if choice.mp > mp then
            for _, entry in ipairs(doses) do
                dose = dose or (mp + math.min(entry.amount, (snap.self.max_mp or 0) - mp) >= choice.mp and entry or nil)
            end
        end
        local drunk  = dose ~= nil and math.min(dose.amount, (snap.self.max_mp or 0) - mp) or 0
        local reach  = choice.reach or 1
        local dx     = mob.x ~= nil and snap.world.x ~= nil and mob.x - snap.world.x or nil
        local dy     = mob.y ~= nil and snap.world.y ~= nil and mob.y - snap.world.y or nil
        local span   = dx ~= nil and dy ~= nil and (dx == 0 or dy == 0) and math.abs(dx) + math.abs(dy) or nil
        local placed = choice.clear ~= nil and span == reach and blocked(snap, facts, mob, choice.clear) == false or
            choice.clear == nil and (reach <= 1 and adjacent or (choice.dash == true and span ~= nil and span >= 1 and span <= reach) or span == reach)
        -- A strike struck from beside the mob is weighed beside the swing it would otherwise open with, the walk to
        -- the mob going before it as it goes before the swing: left out while the mob was a step or more off, a 귀검
        -- and a 검황 at full hp opened every fight with a swing (offline profile wrpp and wppp, run 20261122-105241,
        -- 20 of 20 full-hp swings weighed with the mob 2 to 12 tiles off; user 11-22: a striker at full hp strikes).
        local walks  = placed == false and choice.clear == nil and reach <= 1 and choice.dash ~= true and adjacent == false and reachable ~= false and mob.x ~= nil
        placed       = placed or walks
        if known[choice.name] ~= nil and (choice.mp <= mp or dose ~= nil) and placed and bears(snap, facts, mob, choice) then
            local spell = magic.spells[choice.name]
            local model = dose ~= nil and facts.item(dose.name) or nil
            add({
                key = choice.name,
                kind = "STRIKE",
                time = dose ~= nil and 2 * cast or cast,
                damage = choice.damage,
                mp = choice.mp - drunk,
                spend = spell ~= nil and (spell.damage_mp or 0) > 0 and (recovery.opening(snap) or choice.mp) or nil,
                hp = -choice.hp,
                delay = choice.delay,
                price = dose ~= nil and model ~= nil and model.price or nil,
                opener = true,
                extra = swept(snap, mob, choice.cone, choice.damage),
                tiles = choice.cone ~= nil and #choice.cone or nil,
                spared = reach > 1 and span ~= nil and reachable ~= false and span - 1 or nil,
                approach = walks or nil,
                walk = walks and { map = snap.world.map, x = mob.x, y = mob.y } or nil,
                aimed = dose ~= nil or nil,
                maneuver = dose ~= nil and { kind = MANEUVER.USE, item = dose.name } or { kind = MANEUVER.CAST, slot = known[choice.name], cost = choice.mp }
            })
        end
    end
    for name, slot in pairs(known) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.role == "DEBUFF" and state.applied[name] == nil and type(spell.mp or 0) == "number" and (spell.mp or 0) <= (snap.self.mp or 0) then
            add({
                key = name,
                kind = "DEBUFF",
                time = cast,
                mp = spell.mp or 0,
                debuff = name,
                maneuver = { kind = MANEUVER.CAST, slot = slot, cost = spell.mp or 0 }
            })
        end
    end
    local missing = snap.self.max_hp - snap.self.hp
    local mending = missing > 0 and recovery.mending(snap, missing) or nil
    local crew    = escort.present(snap, facts)
    local helped  = escort.ready(crew, cast)
    for _, choice in ipairs(options.heal) do
        if mending ~= nil and known[choice.name] == mending.slot and choice.hp > helped then
            add({
                key = choice.name,
                kind = "HEAL",
                time = cast,
                mp = choice.mp,
                hp = choice.hp - helped,
                wasted = choice.mp * math.max(0, 1 - missing / math.min(choice.hp, snap.self.max_hp)),
                maneuver = { kind = MANEUVER.CAST, slot = known[choice.name], self = true }
            })
        end
    end
    local charge  = recovery.spells(snap).charge
    -- With a crew that heals me, hp from the bag is the last resort, drunk only where a blow before the next heal lands
    -- could end me (recovery.peril): any other hp the heals bring back. Priced by the wait for those heals alone, a
    -- 귀검 at 42% of its bar beside its poet ate 웅담 to strike harder after it instead of its 건곤대나이 (brain unit
    -- test), and one beside five 진선 drank 팔과탕 33 times with its bar at 90% or more after it (online
    -- 20261122-093548; user 11-20 and 11-22: beside a poet hp supplies are the last resort).
    local healers = escort.backing(snap, facts)
    local last    = healers == nil or (healers.heal or 0) <= 0 or recovery.peril(snap, facts, snap.self.hp) > 0
    for name, count in pairs(bag.usable(snap)) do
        local effect = count > 0 and items[name] or nil
        if effect ~= nil then
            local hp    = last and restore({ full = effect.hp_full, ratio = effect.hp_ratio, amount = effect.hp },
                snap.self.max_hp) or 0
            local mp    = restore({ full = effect.mp_full, ratio = effect.mp_ratio, amount = effect.mp },
                snap.self.max_mp or 0)
            local model = facts.item(name)
            local dose  = { hp = math.max(0, hp), mp = math.max(0, mp) }
            if hp <= 0 and mp > 0 and charge ~= nil and (snap.self.mp or 0) >= charge.mp then
                mp = 0
            end
            mp = math.min(mp, (snap.self.max_mp or 0) - (snap.self.mp or 0))
            hp = math.min(hp, snap.self.max_hp - snap.self.hp)
            if hp > 0 or mp > 0 then
                add({
                    key = name,
                    kind = "USE",
                    time = cast,
                    hp = hp,
                    mp = -mp,
                    dose = dose,
                    price = model ~= nil and model.price or 0,
                    maneuver = { kind = MANEUVER.USE, item = name }
                })
            end
        end
    end
    -- A charge in a fight is offered only where no 금강불체 is due before it (guard.charging): due one, it is left to the
    -- charges that cast the guard first (restore.guarded), as every 공력증강 is.
    local charging = combat.buffs(snap).charge
    if charge ~= nil and charging ~= nil and (snap.self.mp or 0) >= charge.mp and free < recovery.prime(snap) + escort.margin(snap, facts) and (require("brain.tasks.guard").charging(snap, facts) or -math.huge) <= 0 then
        local change = recovery.charged(snap) - snap.self.hp
        local refill = (snap.self.max_mp or 0) - (snap.self.mp or 0) + charge.mp
        add({
            key = "CHARGE",
            kind = "CHARGE",
            time = cast,
            mp = charge.mp - charging.chance * refill,
            hp = charging.chance * change,
            outcomes = {
                { share = charging.chance, mp = charge.mp - refill, hp = change },
                { share = 1 - charging.chance, mp = charge.mp, hp = 0 },
            },
            maneuver = { kind = MANEUVER.CAST, slot = charge.slot, self = true }
        })
    end
    local strike = combat.strike(snap, facts, target)
    local melee  = strike / swing * 1000
    for _, entry in ipairs(found) do
        if entry.kind == "STRIKE" then
            entry.melee = melee
        end
    end
    local cloak = 1
    for name, slot in pairs(known) do
        local factor = (magic.multipliers or {})[name]
        local spell  = magic.spells[name]
        if factor ~= nil and snap.self.cloaked == true then
            cloak = math.max(cloak, factor)
        elseif factor ~= nil and spell ~= nil and (spell.mp or 0) <= (snap.self.mp or 0) then
            add({
                key = name,
                kind = "CAST",
                time = cast,
                damage = strike * (factor - 1),
                extra = splashed(snap, mob, strike * (factor - 1)),
                mp = spell.mp or 0,
                maneuver = { kind = MANEUVER.CAST, slot = slot, self = true, cost = spell.mp or 0 }
            })
        end
    end
    -- An ambush is one more blow struck on the cast's cooldown, cloaked or not: offered only under the cloak, a rogue
    -- whose 투명 a swing had spent swung on alone while the cast stood idle (online 120559).
    -- Moved by a plan I keep the tile it has me on, and an ambush lands me off it (user 11-26: a 도적 keeping its tile
    -- for the plan would leave it by 비영승보).
    local kept = require("brain.policies.traffic").underway(snap, facts)
    for name, slot in pairs(known) do
        local spell   = magic.spells[name]
        local landing = spell ~= nil and spell.role == "AMBUSH" and (spell.mp or 0) <= (snap.self.mp or 0) and kept == false and adjacent and gated(snap, facts, mob) == false and
            lands(snap, facts, mob) or nil
        if landing ~= nil and strands(snap, facts, mob) == false then
            add({
                key = name,
                kind = "CAST",
                time = cast,
                damage = strike * cloak * landing,
                mp = spell.mp or 0,
                moves = true,
                maneuver = { kind = MANEUVER.CAST, slot = slot, cost = spell.mp or 0 }
            })
        end
    end
    if reachable ~= false then
        local ready = adjacent == false or combat.backswing(snap) <= 0
        add({
            key = "SWING",
            kind = "SWING",
            time = cast,
            damage = ready and strike * cloak or 0,
            extra = ready and splashed(snap, mob, strike * cloak) or {},
            approach = true,
            maneuver = { kind = MANEUVER.SWING }
        })
    end
    return found
end

-- The chance the blows that land before the heals catch up (load: their sum's mean, variance and most) take the hp
-- left: none past the most they can deal, the normal tail of their sum below it. Weighed by the mean alone as
-- exp(-left/mean), a 검황 at 40% of its bar with one 흉노전사 left on it saw an 11.5% death in the 1.5s its poets took
-- to heal back a 백호참 that ended the 흉노평민 at 6% beside it, and swung instead (offline profile w4pp, 381.2s, run
-- 20261127-171241; user 11-28: fix the count).
local function above(z)
    local x    = math.abs(z) / math.sqrt(2)
    local t    = 1 / (1 + 0.3275911 * x)
    local tail = ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * math.exp(-x * x) / 2
    return z >= 0 and tail or 1 - tail
end

local function overrun(left, load)
    if load.mean == math.huge then
        return 1
    elseif left <= 0 then
        return load.mean > 0 and 1 or 0
    elseif left >= load.cap then
        return 0
    elseif load.var <= 0 then
        return load.mean >= left and 1 or 0
    end
    return above((left - load.mean) / math.sqrt(load.var))
end

-- A strike that spends hp is fuel: it deals the same a second from any part of the bar, twice the heals' flow, so
-- the fuller bar gains it no damage (user 11-19: strike at once), and it is held only by the death the bar it leaves
-- stakes against the blows of the mobs still on me. Held besides for the heals to fill the bar by the share of the
-- fight on me that is not the mob it strikes, a 검황 at 40% to 85% of its bar beside three 흉노전사 swung while its
-- 백호참 lost by 0.4s to 2.3s a strike with nothing staked (brain replay of offline profile w4pp, run
-- 20261127-190240; user 11-28: no wait for the full bar, strike once the hp after it outlasts the next blow).
-- Weighed instead by the rate of the whole fight struck now and from full, the two came out level, one term turned
-- them either way, and a 검황 beside its poets swung at 90% of its hp (brain unit probes, 11-19). From full hp there
-- is nothing to wait for, but the stake is still there: skipped there alone, a strike from just below full hp paid a
-- stake the one from full hp did not, and a 검황 struck only from full hp.
local function delay(snap, facts, mob, entry, regen, taken, loss, worth)
    local spent = -math.min(entry.hp or 0, 0)
    local heal  = regen - taken * 1000 / entry.time
    local top   = snap.self.max_hp
    local hp    = snap.self.hp
    if spent <= 0 then
        return 0
    end
    -- A mob the strike kills deals no blows while its hp comes back: counted still striking, a 검황 at 70% swung beside a
    -- 흉노평민 its 백호참 would have killed, waiting to strike from full hp (user 11-18, brain unit test).
    local left  = (mob.hp or 0) * (mob.ratio or 1)
    local kills = left > 0 and (entry.damage or 0) >= left
    local debt  = spent * top / hp
    local own   = false
    local on    = {}
    for _, other in ipairs(snap.world.mobs or {}) do
        if other.x ~= nil and combat.hits(other) and (other.speed or 0) > 0 and (other.oid ~= mob.oid or kills == false) and (other.oid == mob.oid or M.attacking(snap, other)) then
            local least, most = combat.spread(snap, other)
            table.insert(on, {
                mob = other,
                least = least,
                most = most,
                close = M.attacking(snap, other) or (other.oid == mob.oid and math.abs(other.x - snap.world.x) + math.abs(other.y - snap.world.y) == 1)
            })
            own = own or (other.oid == mob.oid and most > 0)
        end
    end
    -- A strike that ends its mob may free the tile I step to as the others come for me, and those that stand beside it
    -- on their next action are kited from then on and land no blow while the heals climb back (user 11-28: the room a
    -- kill opens is worth a great deal, but not where another mob stands behind the one ended).
    local kite        = require("brain.tasks.kite")
    local freed, room = {}, nil
    if kills then
        freed, room = kite.freed(snap, facts, mob, on)
    end
    local beset = {}
    for _, hit in ipairs(on) do
        if hit.close and freed[hit.mob.oid] == nil then
            table.insert(beset, { mob = hit.mob, count = 1 })
        end
    end
    local span    = own and combat.kiting(snap, facts, mob) or 0
    local thin    = math.max(hp - spent, 0)
    local thick   = math.max(top - debt, 0)
    local climb   = heal > 0 and math.max(0, thick - thin) / heal * 1000 or math.huge
    -- The blows wear me down while the crew's heals climb back what the strike spent, a heal on a cooldown at its pace
    -- (escort.crew). The death they risk is the one the rest of the brain counts, the hp left against the blows (aid
    -- rescue, guard), not the share of it they take.
    -- Stepping off as they act sheds the blows of every mob slower than my steps for as long as the steps last, as the
    -- fight after the strike weighs it (combat.outcome): shed for one action of the mob I strike alone, a 검황 beside its
    -- poets weighed a 백호참 at a third of its hp as the blows of the others would all land (user 11-19: stepping off,
    -- none of them lands a blow).
    local exposed = climb
    local kited   = math.min(exposed, span)
    local step    = snap.pace.step or data.walk
    local chance  = data.critical.chance
    local factor  = data.critical.factor
    local load    = { mean = 0, var = 0, cap = 0 }
    for _, hit in ipairs(on) do
        if freed[hit.mob.oid] == nil and hit.most > 0 then
            local window = exposed - (hit.mob.speed > step and kited or 0)
            if window == math.huge then
                load.mean, load.cap = math.huge, math.huge
            else
                local count  = math.max(0, window) / hit.mob.speed
                local mean   = (hit.least + hit.most) / 2 * (1 + chance * (factor - 1))
                local square = (hit.least * hit.least + hit.least * hit.most + hit.most * hit.most) / 3 * (1 + chance * (factor * factor - 1))
                load.mean    = load.mean + count * mean
                load.var     = load.var + count * math.max(0, square - mean * mean)
                load.cap     = load.cap + math.ceil(count) * hit.most * factor
            end
        end
    end
    -- The death at stake is the one the strike adds, net of the one the same blows put on the hp I have (user 11-14):
    -- counted whole, blows the crew's flow never caught up with staked the whole death on every strike below full hp,
    -- though a swing left me under the same blows, and a 검황 struck from 94% of its hp at the median, drinking a
    -- 빨간시약 after each (offline wrpp seed 0, run 20261118-152205; online 20261118-145646). This stake is what holds
    -- a strike from a thin bar, where a gate on the strike's share of the mob against the blows until the heals came
    -- back once did (a warrior struck again from a third of its hp down to 700-780, online trio 123340 and 130022):
    -- that gate also kept a 검황 at full hp from 백호참 while its poet's 백호의희원 waited (user 11-19).
    local risk   = overrun(thin, load) - overrun(hp, load)
    -- The step off begins only once the strike is cast, so the blows already on their way as it lands, the worst of them
    -- and those within a cast (battle.burst), fall on the hp it leaves whatever the steps then shed, and two of them on
    -- what it leaves and the heals ready by then are the flight they call for (flee DOOMED): the strike stakes the share
    -- of that it adds to what my bar holds now. Shed from the first moment, a 귀검 beside two 흉노 cast 백호검무 from 70%
    -- down to 13% of its bar, staking nothing for it, and fled at 7% (offline profile wrpp seed 0, run
    -- 20261119-172855); a 검황 cast 동귀어진 beside a 흉노 that ended its 10 hp a second later (offline profile wmpp
    -- seeds 0 and 1, run 20261119-165212). The mob I strike and leave alive strikes back at once.
    -- The mobs coming for me stand beside me too before the heals have climbed back what the strike spent, as many as
    -- my sides hold, and the flight weighs them the moment they do: weighed above the line of the one 흉노무사 at its
    -- side alone, a 검성 at 19% of its hp cast 극'백호참 down to 10% with a 흉노평민 and a 흉노전사 a step off (brain
    -- replay of the scene), cast 백호참 twice more down to 4%, and fled at 6% with two at its side, 3s after a 포효검황
    -- from its full bar and out of the hunt for the 3 minutes left of it (online 20261125-103919, 10:46:55-58).
    local ready  = escort.ready(escort.present(snap, facts), combat.cast(snap))
    local doomed = function()
        local sudden = #beset > 0 and combat.imminent(snap, beset) or 0
        if sudden <= 0 then
            return 0
        end
        local after = math.max(0, math.min(1, (2 * sudden - thin - ready) / sudden))
        local now   = math.max(0, math.min(1, (2 * sudden - hp - ready) / sudden))
        return math.max(0, after - now)
    end
    local added  = doomed()
    local beside = {}
    for _, hit in ipairs(beset) do
        beside[hit.mob] = true
    end
    for _, arrival in ipairs(M.arrivals(snap)) do
        if #beset >= data.adjacent or arrival.at > exposed then
            break
        end
        if beside[arrival.mob] == nil and (arrival.mob.oid ~= mob.oid or kills == false) and freed[arrival.mob.oid] == nil and (room == nil or kite.arrives(snap, facts, room, arrival.mob, mob.oid) == false) then
            table.insert(beset, { mob = arrival.mob, count = 1 })
            added = math.max(added, doomed())
        end
    end
    risk = 1 - (1 - risk) * (1 - added)
    return worth > 0 and loss > 0 and risk * loss / worth or 0
end

-- The fight ahead of a blow is weighed with what I can do in it and what it leaves me after (combat.outcome): the step
-- off its mob where a tile is free, the hunt's time a death costs, and the wait for the hp the next fight needs.
-- Striking and fleeing weigh the same fight so: weighed apart, a 검황 struck its 백호참 from 29% of its hp beside its
-- poets on a fight its strike weighed as won, and fled it the next moment on one weighed without the step off and the
-- crew's heals (offline wrpp seed 1, run 20261119-101411; user 11-19: one count for the fight).
function M.ahead(snap, facts, mob, worth, loss)
    worth          = worth or value.baseline(snap, facts)
    loss           = loss or party.death(snap, facts, snap, worth)
    local ready    = ground.need(snap, facts)
    local charging = combat.buffs(snap).charge
    if charging ~= nil then
        ready = math.max(ready, charging.cost + math.max(2 * M.burst(snap), M.closing(snap)))
    end
    return {
        kite = combat.kiting(snap, facts, mob),
        stake = worth.value > 0 and loss / worth.value * 1000 or math.huge,
        ready = ready,
        regen = party.regained(snap, facts)
    }
end

local function estimate(snap, facts, mob, entry, worth, loss, mana)
    local struck  = thinned(snap, entry, mob)
    local hits    = combat.hits(mob) and mob.speed ~= nil and mob.speed > 0
    local taken   = (hits and entry.time / mob.speed * combat.blow(snap, mob) or 0) + survival.contact(snap, mob, entry.time).pressure * entry.time
    local now     = combat.lethal(snap, mob, entry.time, snap.self.hp)
    local left    = (mob.hp or 0) * (mob.ratio or 1) - (entry.damage or 0)
    local hp      = math.min(snap.self.max_hp, math.max(0, snap.self.hp - taken) + math.max(0, entry.hp or 0)) + math.min(0, entry.hp or 0)
    local mp      = math.min(snap.self.max_mp or 0, math.max(0, (snap.self.mp or 0) - (entry.mp or 0)))
    local rest    = { time = 0, p_die = 0 }
    local ending  = hp
    local refill  = 0
    local outlook = M.ahead(snap, facts, mob, worth, loss)
    local ready   = outlook.ready
    local regen   = outlook.regen
    if left > 0 and hp > 0 then
        local plenty = combat.buffs(snap).charge
        local ahead  = recovery.heal(snap)
        local fresh  = { hp = hp, mp = mp }
        if entry.kind == "HEAL" and plenty ~= nil and ahead ~= nil and mp >= plenty.mp and mp < ahead.mp + plenty.mp and hp > plenty.cost + 2 * M.burst(snap) then
            fresh  = {
                hp = hp - plenty.chance * plenty.cost,
                mp = mp - plenty.mp + plenty.chance * ((snap.self.max_mp or 0) - mp + plenty.mp)
            }
            refill = combat.cast(snap)
        end
        local cooling = snap.buff_left
        if (entry.delay or 0) > 0 and entry.maneuver.kind == MANEUVER.CAST then
            cooling = copy(snap.buff_left or {}, { [entry.key] = entry.delay * 1000 })
        end
        local after   = copy(snap, { self = copy(snap.self, fresh), buff_left = cooling, world = struck.world })
        local applied = {}
        for name in pairs(entry.applied or {}) do
            applied[name] = true
        end
        if entry.debuff ~= nil then
            applied[entry.debuff] = true
        end
        local prey            = copy(mob, { ratio = left / math.max(mob.hp or 1, 1), applied = applied })
        -- The fight after this blow meets the mob as this blow does, with the debuffs on it and this blow's own: a
        -- crewmate's debuff not cast yet lands when it lands, so the blow now and every blow after it go without it
        -- alike. Taken as cast in the fight after the blow alone, a crewmate's 혼마술 doubled the 백호참 after a swing
        -- and not the one now, and a 귀검 at full hp beside a 흉노평민 its 백호참 now left at 667,820 of 1,407,828
        -- swung, its 백호참 744만 against the swing's 777만 (offline profile wppp seed 0, 206.7s, run 20261122-091558;
        -- user 11-22: a striker at full hp strikes).
        local backing         = escort.backing(snap, facts)
        local unaided         = backing ~= nil and setmetatable({ assist = {} }, { __index = backing }) or nil
        local context, fought = escort.context(after, facts, prey, unaided, nil, recovery.rates(after).hp, outlook)
        rest                  = survival.joined(after, facts, prey, context,
            fought or survival.fight(after, facts, prey, context))
        ending                = rest.ending
    elseif hp <= 0 then
        rest = { time = 0, p_die = 1 }
    end
    local p_die = 1 - (1 - now) * (1 - rest.p_die)
    -- A blow that ends its mob leaves me to the next one closing in, so what it left of my bar must hold that one's
    -- first blows, with what the heals ready beside me give back before it is at my side: weighed as the end of the
    -- fight, a 검황 cast 동귀어진 from its full bar on the first 흉노 of a floor it had just stepped onto, ahead of its
    -- poets, and the next 흉노 ended its 10 hp (offline profile wmpp seeds 1 and 2, run 20261119-152424). Those already
    -- striking me beside it are staked with the hp the blow spends (delay).
    if left <= 0 and hp > 0 then
        local crew = escort.backing(snap, facts)
        local worst = 0
        for _, other in ipairs(struck.world.mobs or {}) do
            if other.oid ~= mob.oid and other.x ~= nil and combat.hits(other) and combat.seeks(other) and (other.speed or 0) > 0 and M.attacking(snap, other) == false then
                local gap    = math.abs(other.x - snap.world.x) + math.abs(other.y - snap.world.y)
                local cover  = hp + escort.ready(crew, math.max(0, gap - 1) * other.speed)
                local volley = combat.blow(snap, other)
                worst        = volley > 0 and math.max(worst, math.max(0, math.min(1, (2 * volley - cover) / volley))) or worst
            end
        end
        p_die = 1 - (1 - p_die) * (1 - worst)
    end
    local blows = M.burst(struck)
    local near  = 0
    -- A strike made of hp stakes its death in delay, over the blows until the heals come back and the step off after
    -- it; staked again here on the next blow alone, the same death was counted twice (user 11-19).
    if blows > 0 and left > 0 and (entry.melee == nil or (entry.hp or 0) >= 0) then
        local cover = hp + escort.ready(escort.backing(snap, facts), combat.cast(snap))
        near        = math.max(0, math.min(1, (2 * blows - cover) / blows))
        p_die       = 1 - (1 - p_die) * (1 - near)
    end
    -- The mobs a blow strikes and leaves alive come for me, whoever they were on (ai::retarget, data.aggro), as many
    -- at once as stand beside me, each from where it is, and what the blow left of my bar holds them with the heals
    -- ready by then, two volleys of them the flight they call for (flee DOOMED).
    local drawn = {}
    for _, hit in ipairs(entry.extra or {}) do
        local other = hit.mob
        if other.x ~= nil and hit.damage < (other.hp or 0) * (other.ratio or 1) and combat.hits(other) and (other.speed or 0) > 0 and M.attacking(snap, other) == false then
            local gap = math.abs(other.x - snap.world.x) + math.abs(other.y - snap.world.y)
            table.insert(drawn, { wait = math.max(0, gap - 1) * other.speed, blow = combat.blow(snap, other) })
        end
    end
    if #drawn > 0 and hp > 0 then
        table.sort(drawn, function(left, right)
            return left.wait < right.wait
        end)
        local crew   = escort.backing(snap, facts)
        local volley = blows
        local worst  = 0
        for index = 1, math.min(#drawn, data.adjacent) do
            volley      = volley + drawn[index].blow
            local cover = hp + escort.ready(crew, drawn[index].wait)
            worst       = volley > 0 and math.max(worst, math.max(0, math.min(1, (2 * volley - cover) / volley))) or worst
        end
        p_die = 1 - (1 - p_die) * (1 - worst)
    end
    local mend = recovery.heal(snap)
    if refill == 0 and entry.kind ~= "CHARGE" and combat.buffs(snap).charge ~= nil and mend ~= nil and hp > 0 and mp < mend.mp + combat.buffs(snap).charge.mp then
        local exposed = 1 - math.min(1, M.burst(snap) / hp)
        p_die = 1 - (1 - p_die) * (mp < combat.buffs(snap).charge.mp and exposed * exposed or exposed)
    end
    local time  = (entry.time - (entry.overlap or 0) + refill + rest.time) / 1000
    local short = math.max(0, ready - math.max(ending, 0))
    local crew  = escort.present(snap, facts)
    if short > 0 and regen > 0 then
        time = time + short / regen
    end
    -- Hp a blow spends comes back at the rate I am healed, my crew's heals with it, as a strike's does (delay): left
    -- free beside a healer, 금강퇴 filled the cast between every two swings once its time overlapped the swing's
    -- cooldown, 1962 to 4119 casts a run, and 홍주 went 1555 to 1835 (offline WA+PO 흉가, runs 11:55 and 17:32).
    if entry.melee ~= nil then
        time = time + delay(snap, facts, mob, entry, regen, taken, loss, worth.value)
    elseif (entry.hp or 0) < 0 and regen > 0 then
        time = time - entry.hp / regen
    end
    if (entry.wasted or 0) > 0 then
        local refill = recovery.rates(snap).mp + recovery.refilling(snap, "mp")
        time         = refill > 0 and time + entry.wasted / refill or time
    end
    local bonus  = aside_gain(snap, entry.extra, mob, entry)
    local risk   = (1 - p_die) * (combat.gain(mob, snap) + bonus) - (p_die + near) * loss
    local backer = escort.backing(snap, facts)
    local drain  = combat.pressure(struck, struck, 1000)
    local wait   = backer ~= nil and (backer.delay or 0) or math.huge
    local lasts  = 0
    if hp > 0 and drain <= 0 then
        lasts = math.huge
    elseif hp > 0 and hp <= drain * wait / 1000 then
        lasts = hp / drain * 1000
    elseif hp > 0 then
        local net = drain - backer.heal
        lasts     = net > 0 and wait + (hp - drain * wait / 1000) / net * 1000 or math.huge
    end
    local plan   = {
        time = time * 1000,
        p_die = p_die,
        ending = ending,
        rest = rest.time,
        extra = #(entry.extra or {}),
        drained = rest.drained or 0,
        lasts = lasts
    }
    -- Hp is the fuel of a strike that spends it (value.convertible), and the heals that come in while I do anything else
    -- past my full bar are fuel thrown away: at full hp the strike goes first and the swing waits for the hp it is made
    -- of. Uncounted, a swing then a strike came out level with a strike first, and a warrior beside its poet swung at
    -- full hp (brain unit test, warrior99 beside poet99 at 주해골).
    local inflow = recovery.rates(snap).hp + (crew ~= nil and crew.heal or 0)
    local fuel   = (entry.hp or 0) >= 0 and inflow > 0 and value.convertible(snap, mob) or 0
    if fuel > 0 then
        local room = snap.self.max_hp - math.max(0, snap.self.hp - taken)
        risk       = risk - math.max(0, inflow * entry.time / 1000 - room) * fuel
    end
    -- The mana the rest of the fight spends goes into the strikes it already counts, so it costs what getting it back
    -- costs (value.strike), not what a strike would make of it: priced so, a swing beside a 3rd promotion crew paid
    -- for the 백호참 after it twice, came out at -40M against +9.6M before it, and a warrior with no 백호참 ready stood
    -- beside its mob (online 001330; brain unit probe, 흉노전사 at 흉노족5).
    -- A dose drunk now is one the lap no longer has, all of it however little I lack, so the hp it holds is hp the
    -- heals and the rest of the bag would bring back later, at the rate they do (regen), and what of its mana I have
    -- no room for is lost: it costs that wait and that mana, and pays only where the fight it changes is worth more.
    -- Priced at the shop alone, a 검황 drank a 빨간시약 for every 백호참 and emptied its bag in two minutes, and drank
    -- its 50 팔과탕 at full mana between swings for 1000 hp each (offline profile wrpp; online 134148, user 11-17).
    -- Its mana is lost at the price a point of mana has for the lap (value.spend), not at what this fight would make of
    -- it: at what the fight makes of it, mana above the strike's floor was worth nothing, and a 검황 at 3816 of 3916
    -- mana drank 팔과탕 between swings for its 1000 hp (online 185623).
    local dose    = entry.kind == "USE" and entry.dose or nil
    local wasted  = dose ~= nil and math.max(0, dose.mp + (entry.mp or 0)) or 0
    local stocked = dose ~= nil and ((regen > 0 and dose.hp / regen * worth.value or 0) + (wasted > 0 and wasted * value.spend(snap, facts, mob) or 0)) or 0
    return
        risk - time * worth.value - (entry.price or 0) * worth.exchange - stocked - (entry.spend or entry.mp or 0) * mana - (rest.drained or 0) * value.strike(snap, facts, worth),
        ending > 0 and (entry.kind == "CHARGE" or entry.kind ~= "CHARGE" and hp > M.burst(struck) and (left <= 0 or hp > combat.spike(snap, { { mob = mob, count = 1 } }))),
        ending,
        plan
end

-- An action that ends one of several ways is worth what each way is worth by its chance, and it survives only when
-- every way it can end does: weighed at the hp of its average way, a 공력증강 that more often than not left 114 hp
-- came out at 470, and a mage at 1,044 hp beside a spider charged and died (offline watch mage60 seed 0, run 18:20).
local function gamble(snap, facts, mob, entry, worth, loss, mana)
    local value    = 0
    local ending   = 0
    local survives = true
    local plan     = { time = 0, p_die = 0, ending = 0, rest = 0, extra = 0, drained = 0, lasts = 0 }
    for _, outcome in ipairs(entry.outcomes) do
        local found, safe, left, planned = estimate(snap, facts, mob, copy(entry, { hp = outcome.hp, mp = outcome.mp }),
            worth, loss, mana)
        value                            = value + outcome.share * found
        ending                           = ending + outcome.share * left
        survives                         = survives and (outcome.share <= 0 or safe)
        for key in pairs(plan) do
            plan[key] = plan[key] + (outcome.share > 0 and outcome.share * (planned[key] or 0) or 0)
        end
    end
    return value, survives, ending, plan
end

local function lasting(snap, name, at)
    if combat.lasting(name, at, snap.now) == false then
        return false
    end
    local spell = magic.spells[name]
    return spell == nil or (spell.paralysis ~= true and spell.blind ~= true) or snap.self.struck == nil or snap.self.struck > snap.now - at
end

local function remembered(snap, mob)
    local state  = { opened = false, refused = {}, applied = combat.marks(snap, mob.oid) }
    local memory = snap.record.memory.battle
    if memory ~= nil and memory.oid == mob.oid then
        state.opened = memory.opened == true
        state.since  = memory.awaiting ~= nil and memory.awaiting.since or nil
        -- A spell refused at a mob is refused again only from where it was refused at the mob where it stood: what
        -- the server refused was that cast across those tiles, and once the mob stepped off a strike that hits the
        -- tile in front of me strikes it again when it steps back. Kept for my tile alone, a warrior whose 백호참 met
        -- a 흉노 stepping off swung at it at full hp, back in front of it, until it died (online 20261122-122910).
        local spot   = memory.spot
        local stays  = spot ~= nil and spot.x == snap.world.x and spot.y == snap.world.y and (spot.mob == nil or (spot.mob.x == mob.x and spot.mob.y == mob.y))
        if memory.refused ~= nil and (memory.denied or {})[memory.refused] == nil then
            state.refused[memory.refused] = true
        end
        if stays then
            for name in pairs(memory.denied or {}) do
                state.refused[name] = true
            end
        end
        for name, at in pairs(memory.applied or {}) do
            if lasting(snap, name, at) then
                state.applied[name] = true
            end
        end
    end
    for _, profile in ipairs(snap.party or {}) do
        local shared = profile.battle
        if type(shared) == "table" and shared.oid == mob.oid and shared.map == snap.world.map then
            for name, at in pairs(shared.applied or {}) do
                if lasting(snap, name, at) then
                    state.applied[name] = true
                end
            end
        end
    end
    return state
end

-- What fighting from a mob's side deals a second that a step off it gives up: the swing, and the casts struck from
-- its side (투명, 비영승보) past the best spell cast from afar instead; and the damage a strike made of hp deals for each
-- point of it, which the blows spared stay as (user 11-19: a step off weighs the blows it spares against the swing
-- family it gives up, whatever the level).
function M.sided(snap, facts, mob)
    local swing = combat.strike(snap, facts, mob) * 1000 / data.swing
    local close = 0
    local far   = 0
    local fuel  = 0
    for _, entry in ipairs(candidates(snap, facts, mob, remembered(snap, mob), true)) do
        local rate = (entry.damage or 0) * 1000 / math.max(entry.time or 0, 1)
        if entry.kind == "STRIKE" and (entry.hp or 0) < 0 then
            fuel = math.max(fuel, (entry.damage or 0) / -entry.hp)
        elseif entry.kind == "CAST" and (entry.moves == true or (magic.multipliers or {})[entry.key] ~= nil) then
            close = math.max(close, rate)
        elseif entry.kind == "CAST" and entry.maneuver.self ~= true then
            far = math.max(far, rate)
        end
    end
    return swing + math.max(0, close - far), fuel
end

local evaluate   = nil
local endings    = setmetatable({}, { __mode = "k" })
local focused    = nil
local references = {}

function M.focus(snap)
    focused = snap
end

function M.focused(snap)
    return snap == focused and data.shadow ~= true
end

function M.forget()
    focused = nil
    for name in pairs(references) do
        references[name] = nil
    end
end

local function recalled(snap, owner, key, ids)
    local book = references[owner]
    if book == nil or book.map ~= snap.world.map or book.mobs ~= M.present(snap) then
        return nil
    end
    local known = book.known[key]
    if known == nil or known.best == nil or known.now >= snap.now then
        return nil
    end
    local sorted = { table.unpack(ids) }
    table.sort(sorted)
    if table.concat(sorted, ",") ~= known.keys or math.abs((snap.self.hp or 0) - known.hp) > M.burst(snap) or party.endangered(snap, known.crew) then
        return nil
    end
    return known
end

local function remember(snap, facts, owner, key, ids, listed, lefts, best)
    local entries = {}
    local first   = nil
    local tallest = nil
    local safest  = nil
    local sorted  = {}
    for index, entry in ipairs(listed) do
        if tallest == nil or lefts[entry] > lefts[listed[tallest]] then
            tallest = index
        end
        if safest == nil or entry.plan.p_die < listed[safest].plan.p_die then
            safest = index
        end
        entries[ids[index]] = {
            key = entry.rank or entry.value,
            value = entry.value,
            rank = entry.rank,
            survives = entry.survives,
            plan = entry.plan,
            left = lefts[entry]
        }
        first               = entry == best and ids[index] or first
        sorted[index]       = ids[index]
    end
    table.sort(sorted)
    local book = references[owner]
    local mobs = M.present(snap)
    if book == nil or book.map ~= snap.world.map or book.mobs ~= mobs then
        book              = { map = snap.world.map, mobs = mobs, known = {} }
        references[owner] = book
    end
    book.known[key] = {
        now = snap.now,
        keys = table.concat(sorted, ","),
        hp = snap.self.hp or 0,
        crew = party.floors(snap, facts),
        entries = entries,
        best = first,
        tallest = tallest ~= nil and ids[tallest] or nil,
        safest = safest ~= nil and ids[safest] or nil
    }
end

-- The hp a fight with a mob ends at is kept apart for each reach it was weighed with: kept as one, a mob weighed out
-- of reach, where blows cannot end it, left its endless fight for the hp a rogue needed beside it (battle.need), and
-- the rogue walked on to the next floor below half its hp (offline solo seed 201, 562s, run 19:39).
local function ended(mob, reachable)
    return tostring(mob.oid or mob.name) .. "|" .. tostring(reachable ~= false)
end
local targets = {}
local SAMPLE  = 5

local chosen = setmetatable({}, { __mode = "k" })

local function lined(snap, facts, mob)
    for _, choice in ipairs(combat.options(snap, mob).lane) do
        if blocked(snap, facts, mob, choice.clear) == false then
            return true
        end
    end
    return false
end

local function kindred(snap, facts, mob, flag)
    if mob.x == nil or mob.id == nil then
        return nil
    end
    local distance = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y)
    local memory   = snap.record.memory.battle
    if distance <= 1 or (memory ~= nil and memory.oid == mob.oid) or lined(snap, facts, mob) then
        return nil
    end
    for _, profile in ipairs(snap.party or {}) do
        if type(profile.battle) == "table" and profile.battle.oid == mob.oid then
            return nil
        end
    end
    for _, name in ipairs(snap.buffs or {}) do
        if (magic.splashes or {})[name] ~= nil then
            return nil
        end
    end
    return table.concat({ mob.id, mob.ratio or 1, distance, tostring(sighted(snap, mob)), tostring(flag) }, "|")
end

local listed = setmetatable({}, { __mode = "k" })

-- Mobs of one kind at one distance share one weighing, that of the first the snapshot lists. Shared from whichever
-- was asked about first, a fight's worth hung on the order of the questions: asking fewer of them and nothing else
-- moved the fights of 4 of 65 episodes (offline 25 teams and solos, runs 19:33 and 19:48).
local function first_listed(snap, facts, key, flag)
    local byflag = listed[snap]
    if byflag == nil then
        byflag       = {}
        listed[snap] = byflag
    end
    local bykey = byflag[flag]
    if bykey == nil then
        bykey = {}
        for _, mob in ipairs(snap.world.mobs or {}) do
            local own = kindred(snap, facts, mob, flag)
            if own ~= nil and bykey[own] == nil then
                bykey[own] = mob
            end
        end
        byflag[flag] = bykey
    end
    return bykey[key]
end

-- A fight is weighed apart only for a mob I cannot walk to: named reachable or left open, its candidates are the
-- same. Kept under two keys, a mob was weighed twice in one decision, once to ask whether I would walk to it
-- (field.walking) and once to pick it (target): 162,094 weighings for 26,735 decisions (offline 8 teams, 5 minutes
-- each, run 19:36).
function M.choose(snap, facts, mob, reachable)
    local bysnap = chosen[snap]
    if bysnap == nil then
        bysnap = {}
        chosen[snap] = bysnap
    end
    local byreach = bysnap[mob]
    if byreach == nil then
        byreach = {}
        bysnap[mob] = byreach
    end
    local flag = reachable ~= false
    if byreach[flag] == nil then
        local key  = kindred(snap, facts, mob, flag)
        local same = key ~= nil and bysnap[key] or nil
        if same == nil then
            local first = key ~= nil and first_listed(snap, facts, key, flag) or mob
            same        = {
                choice = evaluate(snap, facts, first, reachable) or false,
                ending = endings[snap] ~= nil and endings[snap][ended(first, reachable)] or nil
            }
            if key ~= nil then
                bysnap[key] = same
            end
        end
        endings[snap]                        = endings[snap] or {}
        endings[snap][ended(mob, reachable)] = same.ending
        byreach[flag]                        = same.choice
    end
    return byreach[flag] or nil
end

-- A blow of mine that puts me ahead of all a mob was dealt by its margin turns the mob on me (data.aggro), off the
-- crewmate the crew fights behind (vanguard), so it costs the blows the mob lands on me until the crew ends it, priced
-- as hp of mine is (value.vigor), and the death they risk past the heals coming in, as two volleys weigh it (rest.mend
-- itself asks this fight for my need). A mob already on me stays on me the longer for each blow of mine, as the vanguard
-- must outdo it to draw the mob off (user 11-20: a poet striking back keeps the mob on itself and heals nobody
-- meanwhile; a poet at full hp struck a 흉노 on it with 지진 142 times, offline profile wppp, run 20261120-071051).
-- The vanguard pays nothing for it, nor does a crewmate the leader sent to draw the mob, nor anyone with no vanguard on
-- the floor. Uncounted, three 진인 cast 지진 at 흉노 their 검황 had
-- not touched, 232 of the 256 mobs that came for a poet were drawn by its own damage, and a poet struck to a third
-- of its bar fled the floor while its crew waited 230s at the entrance (offline profile wppp, runs 20261120-044953 and
-- 052842; user 11-20: a poet's strike next to nothing beside its striker's must not take the mob from it).
-- Those blows are weighed against the ones the vanguard takes for the fight left without my blow, the same blows priced
-- the same on whoever takes them: my damage ends the fight the sooner by what I deal a second at my main attack beside
-- the crew's (score.expected), so the mob costs me only what it lands on me past what the vanguard would have taken.
-- The weak pay and the strong do not, with no line drawn between them (user 11-21: only a bot whose damage is nothing
-- beside its crew's leaves a mob alone for the aggro; 진인 holds back and 검황, 귀검 and 현인 strike as usual). Charged
-- the whole fight with no such fight to weigh it against, a 검황 striking beside its 귀검 paid 3,112,394 for 백호참 and
-- swung or drank, its penalty above zero in 3,516 of its 4,955 attacks; weighed so, none was, and it chose 807 attacks
-- in the place of 287 while its 진인, at 0.8% of the crew's damage a second, kept every choice and struck nothing
-- (offline profiles wrpp and wmpp, run 20261120-141311 replayed).
local function struck(snap, facts, who, mob, span, price, death)
    local blow = combat.hits(mob) and (mob.speed or 0) > 0 and combat.blow(who, mob) or 0
    local pace = blow * 1000 / math.max(mob.speed or 1, 1)
    if span <= 0 or pace <= 0 then
        return 0
    end
    local inflow = escort.healing(snap, facts) + recovery.natural(who)
    local net    = math.max(0, pace - inflow) * span
    local risk   = math.max(0, math.min(1, (net + 2 * blow - who.self.hp) / math.max(who.self.hp, 1)))
    return pace * span * price + risk * death
end

local function stealing(snap, facts, mob, damage)
    if (damage or 0) <= 0 or mob.oid == nil or mob.x == nil then
        return 0
    end
    local front = party.vanguard(snap, facts)
    if front == nil or front.self.ghost or front.world.map ~= snap.world.map then
        return 0
    end
    local key    = tostring(mob.oid)
    local mine   = (M.threat(snap.record.memory.dealt, snap.world.map)[key] or {}).damage or 0
    local healed = escort.healing(snap, facts)
    local ahead  = score.expected(front, facts, mob, healed)
    local crew   = ahead
    local most   = 0
    for _, member in ipairs(party.members(snap)) do
        local entry = (member.dealt or {})[key]
        most        = math.max(most, entry ~= nil and entry.damage or 0)
        if member.self.name ~= front.self.name and member.world.map == snap.world.map and not member.self.ghost and entry ~= nil and entry.damage > 0 then
            crew = crew + score.expected(member, facts, mob, healed)
        end
    end
    local left   = (mob.hp or 0) * (mob.ratio or 1)
    local alone  = left / math.max(crew, 1e-9)
    local joined = left / math.max(crew + score.expected(snap, facts, mob, healed), 1e-9)
    local beside = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) <= 1
    local span   = 0
    if M.aim(snap, mob, snap) == "ME" then
        span = math.min(joined, damage * data.aggro.melee / math.max(ahead, 1e-9))
    elseif mine + damage > most * (beside and data.aggro.melee or data.aggro.ranged) then
        span = joined
    end
    if span <= 0 then
        return 0
    end
    local worth = value.baseline(snap, facts)
    local mana  = math.max(value.spend(snap, facts, nil), value.held(snap, facts, mob))
    local price = value.vigor(snap, facts, worth, mana)
    local death = party.death(snap, facts, snap, worth)
    local with  = struck(snap, facts, snap, mob, span, price, death) + struck(snap, facts, front, mob, joined - span, price, death)
    return math.max(0, with - struck(snap, facts, front, mob, alone, price, death))
end

function M.stolen(snap, facts, mob, entry)
    local total = stealing(snap, facts, mob, entry.damage)
    for _, hit in ipairs(entry.extra or {}) do
        total = total + stealing(snap, facts, hit.mob, hit.damage)
    end
    return total
end

-- A strike cast from afar (초혼비무, 쇄혼비무) is a bonus taken only where it beats walking up: the blows struck beside
-- the mob are weighed as if I stood there (the walk is priced once a mob is picked, battle.target), so it is ranked
-- with the walk it spares. Only its rank holds the walk, never its worth: priced into every blow struck beside the mob,
-- the walk changed what a rogue did for its poet seven tiles off, eating 웅담 or casting 백열장 there instead of
-- walking up (user 11-17: the bonus must leave every other choice as it was).
local function ahead(entry, other)
    if other ~= nil and (entry.rank or entry.value) ~= (other.rank or other.value) then
        return (entry.rank or entry.value) > (other.rank or other.value)
    end
    return other == nil or entry.value > other.value or
        (entry.value == other.value and ((entry.damage or 0) > (other.damage or 0) or ((entry.damage or 0) == (other.damage or 0) and entry.key < other.key)))
end

-- When none survives, the plan that keeps me alive longest is taken, as something may still come before the end (a
-- crewmate, a heal, a way out), and the same order picks among equal ones: taken by its value, a 검황 a second ahead
-- of its poets cast 동귀어진 from its full bar, the least loss of three sure deaths, and died of it (offline profile
-- wmpp seed 2, 192.79s, run 20261119-190721; user 11-20: alone it spends as little hp as it can until the crew
-- comes). Taking the first listed of equal values, a solo warrior beaten by a crab cast 백열장 rather than the swing it
-- tied with (offline solo seed 201, run 06:06).
local function longer(entry, other)
    local mine   = entry.plan.lasts or 0
    local theirs = other ~= nil and (other.plan.lasts or 0) or nil
    if theirs == nil or mine ~= theirs then
        return theirs == nil or mine > theirs
    end
    return ahead(entry, other)
end

-- The hp I come to from a bar while I hold back what spends it, and the wait to it: what the crew's heals and mine bring
-- before the mobs coming for me are at my side and their blows outpace them, no more than my healers' mana holds.
-- With no healer beside me there is nothing to wait for.
local function crest(snap, facts, hp)
    local crew = escort.present(snap, facts)
    if crew == nil then
        return hp, 0
    end
    local room   = math.min(snap.self.max_hp - hp, crew.stock)
    local crit   = 1 + data.critical.chance * (data.critical.factor - 1)
    local net    = party.regained(snap, facts)
    local gained = 0
    local wait   = 0
    for _, arrival in ipairs(M.arrivals(snap)) do
        local span = math.max(0, arrival.at - wait)
        if net <= 0 or gained + net * span / 1000 >= room then
            break
        end
        gained, wait      = gained + net * span / 1000, wait + span
        local least, most = combat.spread(snap, arrival.mob)
        net               = net - ((arrival.mob.speed or 0) > 0 and (least + most) / 2 * crit * 1000 / arrival.mob.speed or 0)
    end
    if net <= 0 then
        return hp + gained, wait
    end
    return hp + room, wait + (room - gained) / net * 1000
end

-- What a cast made of hp gains by waiting for that hp, the cast as it would then be weighed, and what each point of
-- that hp adds to it: the same cast from the fuller bar, less the wait at what my hunt's time is worth and the part of
-- its cooldown the wait is.
local function deferred(snap, facts, mob, entry, found, baseline, loss, mana)
    local hp         = snap.self.hp
    local high, wait = crest(snap, facts, hp)
    if high <= hp then
        return 0, 0, 0
    end
    local share = high / hp
    local extra = {}
    for index, hit in ipairs(entry.extra or {}) do
        extra[index] = { mob = hit.mob, damage = hit.damage * share }
    end
    local later = estimate(copy(snap, { self = copy(snap.self, { hp = high }) }), facts, mob,
        copy(entry, { damage = entry.damage * share, hp = entry.hp * share, extra = extra }), baseline, loss, mana)
    local slip  = math.max(0, later) * wait / (entry.delay * 1000)
    return later - found - wait / 1000 * baseline.value - slip, later, (later - found) / (high - hp)
end

-- What a strike that spends hp takes from a cast held for the fuller bar: the bar it leaves comes to a lower one before
-- the mobs are on me, or to the same one later, and the cast is worth that much less, cast at once after the strike
-- where that is the better of the two.
local function put_off(snap, facts, held, spent, worth)
    local hp         = snap.self.hp
    local high, wait = crest(snap, facts, hp - spent)
    local kept       = math.max(-held.slope * spent, held.slope * (high - hp) - wait / 1000 * worth)
    return math.max(0, held.gain - kept)
end

function evaluate(snap, facts, mob, reachable)
    local baseline = value.baseline(snap, facts)
    local loss     = party.death(snap, facts, snap, baseline)
    local mana     = value.spend(snap, facts, mob)
    local best     = nil
    local ending   = -math.huge
    local last     = nil
    local state    = remembered(snap, mob)
    local listed   = candidates(snap, facts, mob, state, reachable)
    local melee    = nil
    local swung    = nil
    for _, entry in ipairs(listed) do
        if entry.kind == "SWING" then
            melee = entry
            melee.applied = state.applied
            swung = table.pack(estimate(snap, facts, mob, melee, baseline, loss, mana))
            melee.value, melee.plan = swung[1], swung[4]
        end
    end
    local share   = combat.gain(mob, snap) / math.max(mob.hp or 1, 1)
    local blocked = snap.record.memory.blocked
    local hemmed  = melee ~= nil and type(blocked) == "table" and snap.now - blocked.at < melee.plan.time
    local plan    = party.plan(snap, facts)
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        hemmed = hemmed and floor.map ~= snap.world.map
    end
    local owner  = snap.self.name or ""
    local crew   = escort.backing(snap, facts)
    local marked = {}
    for name in pairs(state.applied) do
        table.insert(marked, name)
    end
    for name in pairs(crew ~= nil and crew.assist or {}) do
        table.insert(marked, "+" .. name)
    end
    table.sort(marked)
    local key     = tostring(mob.oid or mob.name) .. "|" .. tostring(reachable ~= false) .. "|" .. table.concat(marked, ",")
    local ids     = {}
    local counted = {}
    for index, entry in ipairs(listed) do
        local id    = tostring(entry.kind) .. ":" .. tostring(entry.key)
        counted[id] = (counted[id] or 0) + 1
        ids[index]  = counted[id] > 1 and id .. "#" .. counted[id] or id
    end
    local reference = M.focused(snap) and recalled(snap, owner, key, ids) or nil
    local lefts     = {}
    local fresh     = {}
    local measured  = {}
    local priced    = function(entry)
        return (entry.kind == "STRIKE" or entry.drain or entry.kind == "CAST" and (entry.hp or 0) < 0) and value.strike(snap, facts, baseline) or
            entry.kind == "USE" and value.restock(snap, facts, mob, -(entry.mp or 0)) or mana
    end
    local measure   = function(entry)
        if measured[entry] == nil then
            entry.applied   = state.applied
            -- The rest of a fight with a mob I cannot walk to is fought from where I stand too: fought on with blows,
            -- 백열장 at a mob out of a warrior's reach came out worth a whole melee kill and was cast at mobs on nobody
            -- 8,468 times in a run (offline, run 18:59).
            measured[entry] = table.pack((entry.outcomes ~= nil and gamble or estimate)(snap, facts,
                reachable == false and copy(mob, { walled = true }) or mob, entry, baseline, loss, priced(entry)))
        end
        return measured[entry]
    end
    -- A cast made of hp that comes back once in minutes deals by the hp I hold as I cast it, so one cast while the crew
    -- is still filling my bar throws away what the fuller bar would have dealt: a 검성 at 51% of its hp, its two 진선
    -- healing it and no 흉노 within five tiles, cast 혈겁만파 for 623,586 on each where its full bar deals 1,230,606,
    -- drew all it struck and fled at 2,208 hp 16s later (online 20261125-075700, 08:01:01-17). It is held while the
    -- hp the heals bring before the mobs coming for me outpace them (crest) makes more of it than the wait costs:
    -- then a swing is worth more than it by that much, and a strike that spends hp pays what it takes from the cast
    -- (put_off). A strike with no such cooldown is not held, its hp being fuel that deals the same whenever it is
    -- spent (delay; user 11-19), nor is a cast that would not beat a swing from the fuller bar either.
    -- The swing that waits for it is worth the cast it waits for: with the held cast weighed down to the swing instead,
    -- a 검성 at 95% of its bar with seven 흉노평민 three to five tiles off weighed its 혈겁만파 at 6,973,972 where cast
    -- at once it was worth 25,409,654 and from the full bar 0.3s on 26,288,272, and cast 백호참 at 7,738,015 over the
    -- swing's 7,718,951 (brain unit test, the 검성 its 진선 are filling).
    local holds     = nil
    local holding   = function()
        if holds == nil then
            holds = { gains = {} }
            for _, entry in ipairs(melee ~= nil and listed or {}) do
                if entry.kind == "CAST" and (entry.hp or 0) < 0 and (entry.delay or 0) > 0 and entry.outcomes == nil then
                    local gain, later, slope = deferred(snap, facts,
                        reachable == false and copy(mob, { walled = true }) or mob, entry, measure(entry)[1], baseline,
                        loss, value.strike(snap, facts, baseline))
                    if gain > 0 and later > melee.value then
                        holds.gains[entry] = gain
                        holds.worth        = math.max(holds.worth or -math.huge, measure(entry)[1] + gain)
                        if holds.gain == nil or gain > holds.gain then
                            holds.gain, holds.slope = gain, slope
                        end
                    end
                end
            end
        end
        return holds
    end
    -- A strike at a mob a crewmate's 혼마술 or 저주 is still to land on deals what the weakened mob takes only once it
    -- has landed (user 11-27: every strike's first blow should fall on a cursed mob, the striker no trading blows with
    -- one meanwhile). It is held, a swing worth more than it by the gain, while the strike at the weakened mob is worth
    -- more than the one now by more than the wait for it: the crewmate's landing on my floor and a cast of it, or as
    -- long as I have held it already, so a curse that does not come is waited for no longer than it has been.
    -- Struck at once, 84% to 95% of the mobs a crew's strikes met bore the curse by the first strike, and the poets
    -- cursed the rest a median 0.3s after it, healing until then, or landed a second after their vanguard that struck
    -- on its landing (offline profiles w4pp, wppp, wrpp, wmpp seeds 6-15, runs 20261126-220927 and 223651).
    -- A strike that hits many mobs waits for the curse on every one it would hit, a cast of it for as many as the
    -- crewmates cast at once (user 11-27: 포효검황, 혈겁만파 and 분혼경천 deal physical damage, cast once all bear the
    -- curse). The cast elsewhere on the floor it gives up is the same whether it waits or not: weighed with what the
    -- cursed blow would give up, a 포효검황 among nine 흉노 its 진선 were to curse came out at 2,579만 against 3,164만
    -- now and was cast with one of them cursed (offline profile w4pp, 216.3s, run 20261127-041456).
    local dues      = nil
    local awaiting  = function()
        if dues == nil then
            dues         = {}
            local assist = crew ~= nil and next(crew.assist) ~= nil and crew.assist or nil
            if melee ~= nil and assist ~= nil then
                local bare    = combat.debuffs(snap, copy(mob, { applied = state.applied }))
                local laid    = combat.debuffs(snap, copy(mob, { applied = state.applied, assist = assist }))
                local options = combat.options(snap, combat.exposed(mob, laid))
                local dealt   = {}
                for _, choice in ipairs(options.strike) do
                    dealt[choice.name] = choice.damage
                end
                for _, choice in ipairs(options.offense) do
                    dealt[choice.name] = choice.damage
                end
                local casters = 0
                for _, member in ipairs(crew.members) do
                    local able = false
                    for _, learned in ipairs(member.spells or {}) do
                        local spell = magic.spells[learned.name]
                        able = able or
                            spell ~= nil and spell.role == "DEBUFF" and spell.stats ~= nil and type(spell.mp or 0) == "number" and (spell.mp or 0) <= (member.self.mp or 0)
                    end
                    casters = casters + (able and 1 or 0)
                end
                for _, entry in ipairs(listed) do
                    if (entry.kind == "STRIKE" or entry.kind == "CAST") and entry.outcomes == nil and (entry.damage or 0) > 0 and casters > 0 then
                        local left  = {}
                        local extra = entry.extra
                        if laid.defense > bare.defense and (dealt[entry.key] or 0) > entry.damage then
                            table.insert(left, mob.oid)
                        end
                        if (magic.spells[entry.key] or {}).physical == true and #(entry.extra or {}) > 0 then
                            extra = {}
                            for _, hit in ipairs(entry.extra) do
                                local cursed = taken(snap, hit.mob, entry.key, assist)
                                if cursed > hit.damage then
                                    table.insert(left, hit.mob.oid)
                                end
                                table.insert(extra, { mob = hit.mob, damage = math.max(cursed, hit.damage) })
                            end
                        end
                        if #left > 0 then
                            local wait   = math.max((crew.delay or 0) + combat.cast(snap) * math.ceil(#left / casters),
                                state.since ~= nil and snap.now - state.since or 0)
                            local primed = copy(entry, {
                                damage = math.max(dealt[entry.key] or 0, entry.damage),
                                extra = extra,
                                applied = copy(state.applied, assist)
                            })
                            local later  = estimate(snap, facts,
                                reachable == false and copy(mob, { walled = true }) or mob, primed, baseline, loss,
                                priced(entry)) + held_back(snap, mob, primed) - held_back(snap, mob, entry)
                            local gain   = later - measure(entry)[1] - wait / 1000 * baseline.value
                            if gain > 0 and later > melee.value then
                                dues[entry] = { gain = gain, mobs = left }
                            end
                        end
                    end
                end
            end
        end
        return dues
    end
    local weigh
    weigh           = function(entry)
        entry.applied = state.applied
        local left
        if entry == melee then
            entry.value, entry.survives, left, entry.plan = table.unpack(swung, 1, 4)
            entry.value                                   = math.max(entry.value, holding().worth or -math.huge)
        else
            entry.value, entry.survives, left, entry.plan = table.unpack(measure(entry), 1, 4)
        end
        -- A spell that hits harder than a swing is worth the swing and the extra damage, less what its mana
        -- would make in a strike that mana holds back: counted free, 백열장 beat every swing and took the mana a
        -- warrior's 건곤대나이 needed (online group, 12:28). Without such a strike it stays free, as before. One
        -- that hits no harder is worth the swing less the more of that and its refill: priced by the refill alone,
        -- which a full bar makes nothing, 백열장 tied the swing of a solo warrior whose 건곤대나이 needed the mana.
        -- Both count every mob they hit: counted on the mob aimed at alone, 극진화열참주'첨 among four skeletons was
        -- worth 133 less than 극진화열참주 and was never cast (online WA+MA 152615, 127 casts among four).
        -- A spell made of hp is a strike on every mob it catches (포효검황, 혈겁만파): its mana goes where a strike's
        -- goes and costs what getting it back costs, and it is weighed as it stands. Priced at what a 백호참 makes of
        -- each point, a 검성 beside two 진선 among eight 흉노평민 weighed its 포효검황 at -409,145,000 where its 백호참
        -- was worth 5,720,000 (brain unit probe, 11-25).
        if entry.kind == "CAST" and melee ~= nil and hemmed == false and (entry.mp or 0) > 0 and (entry.hp or 0) >= 0 then
            local whole  = (mob.hp or 0) * (mob.ratio or 1)
            local direct = math.max(0,
                math.min(entry.damage or 0, whole) * share + aside_gain(snap, entry.extra, mob, entry) - math.min(melee.damage or 0, whole) * share - aside_gain(snap, melee.extra))
            local empty  = 1 - (snap.self.mp or 0) / math.max(snap.self.max_mp or 1, 1)
            local held   = value.held(snap, facts, mob)
            -- A spell that spends all the mana is refilled at once after it (a dose for 공력증강, then 공력증강), as
            -- 필살검무 is: its mana costs the refill, and the heals it holds back only for the casts the refill takes.
            -- Priced whole at what my heals make of a crewmate's strikes, a mage beside its warrior and poet never
            -- cast 헬파이어 while its pair of mages cast it 99 times (online 20261115-120942; user 11-15: the mage
            -- there deals and heals beside the poet).
            local spent  = entry.mp * held
            if entry.drain then
                local charge = combat.buffs(snap).charge
                local heal   = recovery.heal(snap)
                local casts  = 1 + (charge ~= nil and charge.chance > 0 and 1 / charge.chance or 0)
                spent        = entry.mp * value.strike(snap, facts, baseline) + (heal ~= nil and heal.mp or 0) * casts * held
            end
            entry.value = direct > 0 and melee.value + direct - spent or
                math.min(entry.value, melee.value - (entry.drain and spent or entry.mp * math.max(held, empty * value.sip(snap, facts, mob))))
        elseif entry.kind == "USE" and melee ~= nil and (entry.hp or 0) <= 0 then
            -- A drink holds the fight back for the part of its cast my swing does not cool through, at the time my hunt
            -- is worth: worth the swing and the mana alone, any dose beat the swing while a point of mana was missing,
            -- a 검황 drank 동동주 at 7,921,197 against its swing's 7,918,601 ten times a second beside a 흉노 (offline
            -- profile wrpp seed 0, 79.8-80.7s, run 20261120-152239), and a 귀검 at full hp drank 동동주 under the 흉노
            -- from 15:09:09 until it died at 15:09:52 without a strike (online 20261120-150550).
            local gain  = entry.survives and -(entry.mp or 0) * value.restock(snap, facts, mob, -(entry.mp or 0)) or 0
            local held  = math.max(0, (entry.time or 0) - (entry.overlap or 0)) / 1000 * baseline.value
            entry.value = math.min(entry.value, melee.value + gain - held)
        end
        entry.value = entry.value - M.stolen(snap, facts, mob, entry)
        local held  = (entry.hp or 0) < 0 and entry ~= melee and holding() or nil
        if held ~= nil and held.gains[entry] ~= nil then
            if fresh[melee] == nil then
                weigh(melee)
            end
        elseif held ~= nil and held.gain ~= nil then
            entry.value = entry.value - put_off(snap, facts, held, -entry.hp, baseline.value)
        end
        local due = entry ~= melee and awaiting()[entry] or nil
        if due ~= nil then
            if fresh[melee] == nil then
                weigh(melee)
            end
            entry.value = math.min(entry.value, melee.value - due.gain)
        end
        entry.rank   = entry.spared ~= nil and entry.value + entry.spared * (snap.pace.step or data.walk) / 1000 * baseline.value or nil
        lefts[entry] = left
        fresh[entry] = true
    end
    -- A fight weighed in full at a decision is weighed again at the next only in the actions that could now come
    -- first: the one that came first then and those it led by no more than twice what its own value has moved since,
    -- and the ones the most hp ended at and the least chance of death came from (battle.need, flee DOOMED), which are
    -- then taken from those weighed again alone, while nothing the weighing did not see has come: other actions to
    -- choose from, anyone in sight moved, come or gone, a blow on me past the worst within a cast, a crewmate below its
    -- floor. Weighed in full at every decision, the fights took most of a decision's time; checked so, 47% of the
    -- actions are weighed and 1.35% of the checked fights pick another action (offline 10 teams, run 20261121-172153,
    -- shadow, before positions were kept).
    if reference == nil then
        for _, entry in ipairs(listed) do
            weigh(entry)
        end
    else
        local anchor = nil
        for index, entry in ipairs(listed) do
            anchor = ids[index] == reference.best and entry or anchor
        end
        local before = reference.entries[reference.best]
        if melee ~= nil then
            weigh(melee)
        end
        if anchor ~= nil and fresh[anchor] == nil then
            weigh(anchor)
        end
        for index, entry in ipairs(listed) do
            if fresh[entry] == nil and (ids[index] == reference.tallest or ids[index] == reference.safest) then
                weigh(entry)
            end
        end
        local moved = anchor ~= nil and math.abs((anchor.rank or anchor.value) - before.key) or math.huge
        for index, entry in ipairs(listed) do
            local gap = before.key - reference.entries[ids[index]].key
            if fresh[entry] == nil and (moved ~= moved or gap ~= gap or gap <= 2 * moved) then
                weigh(entry)
            end
        end
        for index, entry in ipairs(listed) do
            local known = reference.entries[ids[index]]
            if fresh[entry] == nil then
                entry.value, entry.rank, entry.survives, entry.plan = known.value, known.rank, known.survives, known
                    .plan
            end
        end
    end
    local safest = 1
    local picked = function()
        best, last, ending, safest = nil, nil, -math.huge, 1
        for _, entry in ipairs(listed) do
            if fresh[entry] then
                if longer(entry, last) then
                    last = entry
                end
                if entry.survives and ahead(entry, best) then
                    best = entry
                end
                ending = math.max(ending, lefts[entry])
                safest = math.min(safest, entry.plan.p_die)
            end
        end
    end
    picked()
    -- With none of those weighed again surviving, the rest are weighed again too: one weighed at the last decision may
    -- survive where they all die now.
    if reference ~= nil and best == nil then
        for _, entry in ipairs(listed) do
            if fresh[entry] == nil then
                weigh(entry)
            end
        end
        picked()
    end
    local due = nil
    for _, held in pairs(dues or {}) do
        due = (due == nil or held.gain > due.gain) and held or due
    end
    if reference == nil and M.focused(snap) and due == nil then
        remember(snap, facts, owner, key, ids, listed, lefts, best)
    end
    endings[snap] = endings[snap] or {}
    endings[snap][ended(mob, reachable)] = ending
    best = best or last
    if best ~= nil then
        best.safest   = safest
        best.awaiting = due ~= nil and (dues or {})[best] == nil and due or nil
    end
    if data.shadow then
        require("brain.shadow").battle(snap, facts, mob, reachable, listed, best, ending, safest, baseline.value,
            M.burst(snap), ahead, longer)
    end
    if best ~= nil and (data.trace or data.journal) then
        best.rivals = {}
        for _, entry in ipairs(listed) do
            table.insert(best.rivals, { key = entry.key, value = entry.value })
        end
    end
    return best
end

-- The hp a fight asks of me is that of the fights that are mine: the crowd's for whoever stands in front of the crew
-- (rest crowded), a mob that comes for me (aim) for a crewmate behind it. Asked of the nearest seeking mob in sight
-- whoever it came for, a 진선 behind its 검성 needed 660,000 to 187,330,000 hp of its 751,200, 7,500,000 at the median,
-- was short at any hp below full and cast its heal on itself before its 검성 in 30 of 32 such moments, at 67% of its
-- bar with its 검성 at 25% at the median, a mob striking it in one of them (offline profile w4pp seeds 6-17, run
-- 20261125-143554, every such moment replayed).
function M.need(snap, facts)
    local front   = #party.members(snap) == 0 and snap.self.name or party.vanguard_name(snap, facts)
    local leading = front == nil or front == snap.self.name
    local nearest = nil
    local closest = math.huge
    for _, mob in ipairs(snap.world.mobs) do
        if mob.x ~= nil and combat.seeks(mob) and combat.hits(mob) and (leading or M.aim(snap, mob, snap) == "ME") then
            local distance = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y)
            if distance < closest then
                nearest = mob
                closest = distance
            end
        end
    end
    if nearest == nil then
        return 0
    end
    local known = endings[snap] ~= nil and endings[snap][ended(nearest, nil)] or nil
    if known == nil then
        M.choose(snap, facts, nearest)
        known = endings[snap][ended(nearest, nil)]
    end
    return snap.self.hp - known + 1
end

-- A mob I cannot beat beside the only way left is passed when the blows taken on the way cost less than
-- waiting for the way to open. One that keeps up with my steps or kills in one blow is never passed
-- (danger.deadly), nor one whose blows on the way could end me. With a crewmate on the map the wait lasts
-- its walk to me; alone it lasts until the mob moves, which it did not.
function M.braves(snap, facts, mob, steps)
    if mob == nil or steps <= 0 or danger.deadly(snap, facts, mob) then
        return false
    end
    local step    = snap.pace.step or data.walk
    local _, high = combat.spread(snap, mob)
    local hit     = math.ceil(steps * step / math.max(mob.speed or step, 1)) * high
    if hit >= snap.self.hp then
        return false
    end
    local gap = math.huge
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            gap = math.min(gap, math.abs(member.world.x - snap.world.x) + math.abs(member.world.y - snap.world.y))
        end
    end
    if gap == math.huge then
        return true
    else
        local worth = value.baseline(snap, facts)
        return hit * value.vigor(snap, facts, worth, value.mana(snap, facts)) < gap * step / 1000 * worth.value
    end
end

function M.marginal(snap, found)
    local mob = found.mob
    return (found.choice.damage or 0) / math.max(mob.hp or 1, 1) * combat.gain(mob, snap)
end

-- A strike cast from afar (초혼비무, 쇄혼비무) lands from a tile straight off the mob with the tiles between clear, so
-- the walk up to a mob goes by the nearest such tile when the strike weighed from there, less the walk to it, beats
-- the walk up: I stand there and weigh it again, and walk the last tiles up if it does not pay (user 11-17). A warp
-- is no tile to strike from, as the step onto it takes me off the map: a 검황 walked to the way out at 27,0 of 흉노족5-
-- to strike a 흉노 from it, landed on the floor before, walked back and stepped on it again 662 times in 166s (offline
-- profile wppp seed 3, 221-387s, 2 kills against 26, run 20261124-103328 against 045544).
local function waypoint(snap, facts, found, net, step, worth)
    local mob = found.mob
    if facts.steps == nil or mob.x == nil or snap.world.x == nil or (found.steps or 0) <= 0 then
        return nil
    end
    -- A lane tile farther from the mob than I stand is a step back from it, which a bonus strike never earns (user
    -- 11-17: no backing off to make room for 초혼비무): with the walk up valued without the lane strikes, a 검황 two
    -- tiles from its 흉노전사 walked two tiles away to strike it (brain unit test).
    local lanes = {}
    local tiles = {}
    local goals = {}
    local apart = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y)
    for _, choice in ipairs(combat.options(snap, mob).lane) do
        if choice.reach > 1 and choice.reach <= apart and choice.mp <= (snap.self.mp or 0) then
            lanes[choice.name] = true
            for _, way in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                local tile  = { x = mob.x + way[1] * choice.reach, y = mob.y + way[2] * choice.reach }
                local taken = tile.x < 0 or tile.y < 0 or occupant(snap, tile.x, tile.y, nil) ~= nil or (facts.floor ~= nil and facts.floor(snap.world.map, tile.x, tile.y) ~= true) or
                    (facts.warp ~= nil and facts.warp(snap.world.map, tile.x, tile.y) == true)
                for _, member in ipairs(snap.party or {}) do
                    taken = taken or (member.world ~= nil and member.world.map == snap.world.map and member.world.x == tile.x and member.world.y == tile.y)
                end
                for _, spot in ipairs(snap.world.occupied or {}) do
                    taken = taken or (spot.x == tile.x and spot.y == tile.y)
                end
                if taken == false and blocked(snap, facts, mob, choice.clear, tile) == false then
                    table.insert(tiles, tile)
                    table.insert(goals, { x = tile.x, y = tile.y, range = 0 })
                end
            end
        end
    end
    local paths   = #goals > 0 and facts.steps(snap.world.map, snap.world.x, snap.world.y, goals, nil, true) or {}
    local nearest = nil
    local least   = math.huge
    for index, tile in ipairs(tiles) do
        local walk = paths[index]
        if type(walk) == "number" and walk > 0 and walk < least then
            nearest, least = tile, walk
        end
    end
    if nearest == nil or escort.tethered(snap, facts, nearest.x, nearest.y, function() return true end) == false then
        return nil
    end
    local there  = copy(snap, { world = copy(snap.world, { x = nearest.x, y = nearest.y }) })
    local choice = M.choose(there, facts, mob, true)
    if choice == nil or lanes[choice.key] ~= true then
        return nil
    end
    local gaps   = spacing.costs(snap, facts, { { x = snap.world.x, y = snap.world.y }, nearest })
    local spread = gaps ~= nil and gaps[2] - gaps[1] or 0
    if choice.value - least * step / 1000 * worth - spread > net then
        return nearest
    end
    return nil
end

function M.target(snap, facts, accept)
    local step  = snap.pace.step or data.walk
    local plain = value.baseline(snap, facts)
    local worth = plain.value
    local found = nil
    local best  = nil
    local near  = {}
    local goals = {}
    -- A mob my walk could not reach is still struck from where I stand; one a spell from here was refused at is not.
    -- Dropped whole for the walk, a warrior behind its poet in a corridor one tile wide never weighed the 백열장 at
    -- the skeleton on the poet, and the poet swung at it alone for 720s (offline WA+PO 세작 seed 2, 180-900s, run 08:34).
    for _, mob in ipairs(snap.world.mobs) do
        local barred = mob.x ~= nil and M.blocked(snap, mob) or nil
        if mob.x ~= nil and (barred == nil or barred.cast ~= true) and accept(mob) then
            local distance = math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y)
            table.insert(near, { mob = mob, distance = distance, walled = barred ~= nil })
            table.insert(goals, { x = mob.x, y = mob.y, range = 1 })
        end
    end
    local paths = #goals > 0 and facts.steps ~= nil and facts.steps(snap.world.map, snap.world.x, snap.world.y, goals, nil, true) or {}
    -- Moved by a plan I walk only its steps (walk.held), and a strike walked up to is a walk of my own: keeping 16,13 of
    -- 사마귀굴 416 for a plan, a 전사 left it for 16,14 by the swing it walked up to a 거미랑 with, and the plan was
    -- called off (offline profile trio seed 16, 389.95s, run 20261126-083130; user 11-26: the plan stops my steps and
    -- nothing else).
    local stuck = terrain.jammed(snap, facts) or require("brain.policies.traffic").underway(snap, facts)
    for index, entry in ipairs(near) do
        local steps     = paths[index]
        entry.steps     = type(steps) == "number" and steps or math.max(0, entry.distance - 1)
        entry.reachable = steps ~= false and entry.walled == false and (stuck == false or entry.steps == 0)
    end
    table.sort(near, function(left, right)
        return left.steps < right.steps
    end)
    local tiles = { { x = snap.world.x, y = snap.world.y } }
    for _, entry in ipairs(near) do
        table.insert(tiles, { x = entry.mob.x, y = entry.mob.y })
    end
    local gaps  = #near > 0 and spacing.costs(snap, facts, tiles) or nil
    -- A mob is weighed only while the most it can be worth beats the best so far.
    -- Ending a mob on a crewmate spares it the blows the mob would land meanwhile, worth what a heal of that hp is to it
    -- (aid.relief), for any striker (user 11-20: the kill saves the crewmate as a heal does). Counted for a striker the
    -- leader sent alone, 232 of the 256 mobs that came for a poet were ones it had drawn itself and nobody else was
    -- worth anything for ending (offline profile wppp, run 20261120-044953).
    -- A bot that strikes from a mob's side fights first the mobs its blow needs the fewest steps for, as every step is
    -- time out of the fight and a kite already takes one a blow; of those, one its blow ends, then one it strikes with
    -- no other striker on the tile behind it, and the worth of each last (user 11-28, watching online 20261127-184538:
    -- a 검황 walked many steps to a mob on its 진인 with mobs beside it, and swung at the full ones beside it while one
    -- a blow from its end held the room to kite).
    local melee = score.melee(snap, facts)
    local aid   = require("brain.tasks.aid")
    for index, entry in ipairs(near) do
        local travel = entry.reachable and entry.steps * step / 1000 * worth or 0
        local ending = aid.shortened(snap, facts, entry.mob, math.huge)
        local guard  = aid.relief(snap, facts, entry.mob, ending, ending)
        local apart  = gaps ~= nil and gaps[index + 1] - gaps[1] or 0
        local most   = combat.gain(entry.mob, snap) + guard - math.min(apart, 0)
        local ranked = melee and found ~= nil and (found.walked > 0 or found.kill == false or found.open == false)
        if best == nil or most > best or ranked then
            local choice = M.choose(snap, facts, entry.mob, entry.reachable)
            local net    = choice ~= nil and choice.value + guard - (choice.approach and travel + apart or 0) or nil
            if net ~= nil and (entry.reachable or net > 0) then
                local walked = melee and choice.approach == true and entry.steps or 0
                local left   = (entry.mob.hp or 0) * (entry.mob.ratio or 1)
                local kill   = melee and left > 0 and (choice.damage or 0) >= left
                local open   = melee and walked == 0 and facing.open(snap, snap.world, facing.toward(snap.world, entry.mob))
                local over   = found == nil
                if found ~= nil and walked ~= found.walked then
                    over = walked < found.walked
                elseif found ~= nil and kill ~= found.kill then
                    over = kill
                elseif found ~= nil and open ~= found.open then
                    over = open
                elseif found ~= nil then
                    over = net > best
                end
                if over then
                    found = {
                        mob = entry.mob,
                        choice = choice,
                        steps = entry.steps,
                        distance = entry.distance,
                        walked = walked,
                        kill = kill,
                        open = open
                    }
                    best  = net
                end
            end
        end
    end
    if found ~= nil then
        found.forecast = M.forecast(snap, facts, found.mob, found.choice)
        found.via      = found.choice.approach == true and waypoint(snap, facts, found, best, step, worth) or nil
        local owner    = snap.self.name or ""
        local last     = targets[owner]
        if last == nil or last.oid ~= found.mob.oid then
            local count    = (last ~= nil and last.count or 0) + 1
            targets[owner] = { oid = found.mob.oid, count = count }
            if count % SAMPLE == 1 then
                found.forecast.snapshot = M.capture(snap)
            end
        end
    end
    return found
end

function M.capture(snap)
    local memory = snap.record.memory or {}
    return {
        self = snap.self,
        buffs = snap.buffs,
        spells = snap.spells,
        gear = snap.gear,
        bag = snap.bag,
        world = { map = snap.world.map, x = snap.world.x, y = snap.world.y, mobs = snap.world.mobs, items = snap.world.items },
        record = { failures = {}, memory = { battle = memory.battle, perils = memory.perils } },
        pace = snap.pace,
        now = snap.now,
        persona = snap.persona,
        group = snap.group,
        party = snap.party,
    }
end

function M.forecast(snap, facts, mob, choice)
    local crew            = escort.present(snap, facts)
    local context, fought = escort.context(snap, facts, mob, crew)
    local fight           = fought or survival.fight(snap, facts, mob, context)
    local model           = combat.outcome(snap, facts, mob, nil, context.aid)
    local finite          = function(number)
        return number ~= nil and number < math.huge and number > -math.huge and number or -1
    end
    return {
        key = choice.key,
        kind = choice.kind,
        value = finite(choice.value),
        step = choice.plan,
        crew = crew ~= nil and #crew.members or 0,
        aid = finite(context.aid or 0),
        hp = snap.self.hp,
        mp = snap.self.mp or 0,
        ratio = mob.ratio or 1,
        fight = {
            time = finite(fight.time),
            taken = finite(fight.taken),
            healed = finite(fight.healed),
            ending = finite(fight.ending),
            p_die = finite(fight.p_die),
            spent = finite(fight.spent or 0)
        },
        model = {
            time = finite(model.time),
            casts = finite(model.casts),
            swings = finite(model.swings),
            taken = finite(model.taken),
            healed = finite(model.healed),
            drained = finite(model.drained)
        },
    }
end

-- A walk to strike goes no farther than the walk the strike was weighed with: walked to wherever the mob went, a
-- warrior beside its poet struck at a mantis beside it, followed it through a gap and walked 40 steps round the wall
-- after it, out of its poet's sight (offline WA63+PO65 seed 1, 795-806s, run 19:45). Nor does it take a way round
-- the bodies in between that is longer than that walk by more than a walk's leeway (decide): weighed at 14 steps
-- to the scorpion on its poet seven tiles off, a rogue took the way round the mobs between them, and its 14 steps
-- ended 17 tiles from the poet, each fighting alone for 37s (offline profile 50+65 form seed 4, 235-276s, run 04:28).
function M.propose(found, extra)
    -- A strike walked up to is walked to as the swing's approach is, bounded alike and kept off no kind of mob: kept
    -- off the kinds a walk shuns, a rogue's walks to the 흑령 it was to strike were blocked three times on end at its
    -- poet's side (offline RO+PO 세작 seed 0, 3.3-4.5s, run 20261122-114028-sim).
    local walk = found.choice.walk
    if walk ~= nil then
        local via = found.via
        return {
            kind = ACTION.MOVE,
            dest = {
                map = walk.map,
                x = via ~= nil and via.x or walk.x,
                y = via ~= nil and via.y or walk.y,
                range = via ~= nil and 0 or 1,
                steps = via == nil and found.steps ~= nil and math.max(1, found.steps) or nil,
                leeway = escort.reach(),
                placed = true,
                mob = found.mob.oid
            }
        }
    end
    local maneuver = found.choice.maneuver
    if found.choice.approach == true and found.steps ~= nil then
        maneuver = copy(maneuver, { steps = math.max(1, found.steps), leeway = escort.reach(), via = found.via })
    end
    local drinking = maneuver.kind == MANEUVER.USE
    local action   = {
        kind = ACTION.ATTACK,
        oid = found.mob.oid,
        maneuver = maneuver,
        key = drinking and maneuver.item or found.choice.key,
        opener = found.choice.opener == true,
        awaiting = found.choice.awaiting,
        moves = found.choice.moves == true,
        debuff = found.choice.debuff,
        mob = found.mob.name,
        mob_id = found.mob.id,
        damage = drinking == false and found.choice.damage or nil,
        forecast = found.forecast,
        rivals = found.choice.rivals,
        scale = found.choice.value,
    }
    for key, entry in pairs(extra or {}) do
        action[key] = entry
    end
    return action
end

local GOING = { STRUCK = true, DONE = true, REFUSED = true, APPROACHED = true, WAITED = true }

-- The damage I dealt each mob of this floor, posted so a crewmate can tell whether a blow of its own would draw
-- that mob off whoever it strikes. A mob keeps what each attacker dealt it until the attacker leaves its floor or dies
-- (the server's threat table): forgotten after 10s instead, a warrior holding three skeletons off its poet drew them
-- again every 10-11s (online 053346, 51 백열장). Hits are counted at the damage the choice expected: a client sees a
-- mob's hp only as a share, crewmates' blows included. A poison is counted at the hp its ticks will take (aid.ticked):
-- counted at none, a mage's poisoned skeletons looked drawable to its warrior, which left its own for them (online
-- 20261115-181437).
function M.threat(dealt, map)
    local kept = {}
    for oid, entry in pairs(dealt or {}) do
        if entry.map == map then
            kept[oid] = entry
        end
    end
    return kept
end

-- The mobs an area spell struck beside its target, as the tiles it strikes are counted elsewhere (combat.caught).
function M.splashed(mobs, at, struck, action)
    local spell = magic.spells[action.key]
    if spell == nil or spell.role ~= "AREA" or struck == nil or struck.x == nil then
        return {}
    end
    return combat.caught({ world = { mobs = mobs, x = at.x, y = at.y } }, struck, spell)
end

-- What I dealt a mob is what it knows me by (party.chaser). The mobs an area spell caught beside its target took its
-- blow too and know me as the target does: tallied for the target alone, two 진선 that had cast 지진 756 times among
-- 13 흉노 knew two of them for theirs, and the rest stood for mobs that would go for their 검성 once raised beside
-- them (online 20261128-225252, 22:57:18-23:01:48).
function M.tally(dealt, oid, action, event, now, map, splashed)
    local kept = M.threat(dealt, map)
    if event == "KILLED" then
        kept[tostring(oid)] = nil
    end
    local blow = (action.damage or 0) + (action.ticks or 0)
    if (event == "DONE" or event == "KILLED") and blow > 0 then
        local struck = event == "DONE" and { { oid = oid } } or {}
        for _, mob in ipairs(splashed or {}) do
            table.insert(struck, mob)
        end
        for _, mob in ipairs(struck) do
            local entry             = kept[tostring(mob.oid)] or { damage = 0 }
            kept[tostring(mob.oid)] = { damage = entry.damage + blow, at = now, since = entry.since or now, map = map }
        end
    end
    return kept
end

function M.going(kind)
    return GOING[kind] == true
end

function M.blocked(snap, mob)
    local entry = (snap.record.memory.unreachable or {})[tostring(mob.oid)]
    return entry ~= nil and entry.map == snap.world.map and entry.x == mob.x and entry.y == mob.y and (entry.at == nil or snap.now - entry.at < data.rerank) and entry or nil
end

local function standing(blocked, visible, map)
    local kept  = {}
    local count = 0
    for key, entry in pairs(blocked or {}) do
        local mob = visible[key]
        if mob ~= nil and entry.map == map and mob.x == entry.x and mob.y == entry.y then
            kept[key] = entry
            count     = count + 1
        end
    end
    return kept, count
end

-- A heal lands at once, and the crewmate it mends posts its hp only at its next decision, so each heal I land is kept
-- with the time it landed for my crew to add to the hp that crewmate last posted (aid standing). Read from the posted hp
-- alone, two 진선 cast 백호의희원, 백호의희원'첨 and 백호의희원 within 0.7s into a 검성 its first heal had already filled,
-- and its 백호의희원 waited out its delay when the 검성 fell to 7% twenty seconds later (online 20261202-024135, 87.6-108s).
function M.mended(list, action, event, mp, oid, now, by)
    local spell = magic.spells[action.key or ""]
    if action.maneuver.kind ~= MANEUVER.CAST or event ~= "DONE" or spell == nil or spell.role ~= "HEAL" then
        return list
    end
    local hp   = type(spell.hp) == "function" and spell.hp({ mp = mp or 0, crew = 1 }) or (spell.hp or 0)
    local kept = {}
    for _, entry in ipairs(list or {}) do
        if now - entry.at < combat.landed then
            table.insert(kept, entry)
        end
    end
    table.insert(kept, { at = now, oid = spell.group and 0 or oid, hp = hp, by = by })
    return kept
end

function M.settle(memory, blocked, oid, map, action, event, now, visible, moved, spot)
    if action.moves and event.type == "DONE" and moved == false then
        event = { type = "REFUSED" }
    end
    if memory == nil or memory.oid ~= oid or memory.map ~= map then
        memory = { oid = oid, map = map, opened = false }
    end
    memory.opened   = memory.opened or action.opener == true
    memory.awaiting = action.awaiting ~= nil and {
        gain = action.awaiting.gain,
        mobs = action.awaiting.mobs,
        since = memory.awaiting ~= nil and memory.awaiting.since or now
    } or nil
    if action.debuff ~= nil and event.type == "DONE" then
        memory.applied                = memory.applied or {}
        memory.applied[action.debuff] = now
    end
    memory.refused = event.type == "REFUSED" and action.key or nil
    if event.type == "REFUSED" and action.key ~= nil and action.maneuver.self ~= true then
        local denied = {}
        for name in pairs(memory.denied or {}) do
            denied[name] = true
        end
        denied[action.key] = true
        local mob          = visible[tostring(oid)]
        memory.denied      = denied
        memory.spot        = {
            x = spot.x,
            y = spot.y,
            mob = mob ~= nil and mob.x ~= nil and { x = mob.x, y = mob.y } or nil
        }
    end
    local kept, count = standing(blocked, visible, map)
    local seen        = visible[tostring(oid)]
    local aimed       = event.type == "REFUSED" and action.maneuver.kind == MANEUVER.CAST and action.maneuver.self ~= true and action.moves ~= true
    local missed      = aimed and seen ~= nil and math.abs(seen.x - spot.x) + math.abs(seen.y - spot.y) > 1
    if (event.type == "UNREACHABLE" or event.type == "OCCUPIED" or missed) and seen ~= nil then
        local mob           = seen
        kept[tostring(oid)] = { map = map, x = mob.x, y = mob.y, at = now, cast = missed }
        count               = count + 1
    end
    return GOING[event.type] and memory or nil, count > 0 and kept or nil
end

-- A walk to a mob that found no way there is the hunter's UNREACHABLE: left unknown, the walk was chosen again every
-- period, and a warrior and its rogue stood 8 minutes by the warp of 동부여물망동 the mob lay beyond (online 183732,
-- 18:40:23-18:48:56).
function M.unreached(blocked, oid, map, now, visible)
    local kept, count = standing(blocked, visible, map)
    local mob         = visible[tostring(oid)]
    if mob ~= nil and mob.x ~= nil then
        kept[tostring(oid)] = { map = map, x = mob.x, y = mob.y, at = now }
        count               = count + 1
    end
    return count > 0 and kept or nil
end

-- A cast waits out what is left of its cooldown where it is sent, as a swing does (step): its decision starts before
-- the cooldown ends, by the time a decision takes (decide.decision).
function M.cool(brain, bot)
    local cooling = combat.cooldown(snapshot.take(brain, bot))
    if cooling > 0 and brain:active(bot) then
        brain:watch(bot, 0, cooling)
    end
end

-- Every swing waits out the previous one here, where it happens: a decision never picks a swing inside the
-- cooldown, but the job and tutorial hunts and the clearing of a blocked path swing outside decisions, and a
-- commoner swung 11 times in 311ms at a squirrel (job gather_offering, online). The approach walks at the
-- walking pace of the data for the same reason it does everywhere else. The cooldown runs from the moment
-- the swing is sent, which engage records: timed from the reply instead, every swing also waited the
-- round trip (DEFEND held 1746s longer over the solo scenario), and an engage that only approached
-- held back the next swing as if it had swung.
-- A spell at a mob that took none of its damage was cast at no one: the server takes the mana and strikes only
-- what stands in front, and the mob's hp bar, sent before the cast is answered, stays where it was. Taken as cast,
-- a warrior whose skeleton had stepped off cast 건곤대나이 three times in 0.9s at full hp (online trio 113100). It is
-- refused then, as a cast the server turned down is. Only a blow the bar would show is told so: the bar counts
-- whole percents. A strike that took the mob's hp off its bar or its hp off mine landed, the server taking a
-- strike's hp only once it struck, whatever my mana shows: judged by the mana alone, a strike cast as the mana a
-- poet gave came in was refused, and so was one whose mob's bar came after the cast was answered, 11 of the 30
-- refused at the mob beside them, and a warrior refused swung at full hp at that mob until it died (online
-- 20261122-122910, 12 of 12 full-hp swings). The hp counts as spent when it fell nearer the strike's cost than
-- nothing.
function M.answered(action, event, seen, hp, struck, target)
    if action.maneuver.kind ~= MANEUVER.CAST or action.maneuver.self == true or struck == nil or target == nil then
        return event
    end
    local spell  = magic.spells[action.key] or {}
    local cost   = (spell.hp_cost or 0) > 0 and type(spell.hp) == "function" and seen.hp ~= nil and spell.hp(seen) or 0
    local landed = (target.ratio or 1) < (struck.ratio or 1) or (cost > 0 and (seen.hp or 0) - (hp or 0) > cost / 2)
    if event == "REFUSED" and landed then
        return "DONE"
    elseif event == "DONE" and landed == false and (action.damage or 0) >= (target.hp or math.huge) / 100 then
        return "REFUSED"
    else
        return event
    end
end

function M.step(brain, bot, oid, action)
    local swing = action.maneuver.kind == MANEUVER.SWING
    local snap  = (swing or action.counter == true) and snapshot.take(brain, bot) or nil
    local pause = swing and combat.backswing(snap) or 0
    if pause > 0 and brain:active(bot) then
        brain:watch(bot, oid, pause)
    end
    if action.maneuver.kind == MANEUVER.CAST then
        M.cool(brain, bot)
    end
    -- A mob that comes for me is waited for where I stand and struck as it steps beside me, so it spends its action on
    -- the walk (user 11-21: strike, step off, wait for it to come, strike again): walked to, a 검황 that had stepped
    -- off the 흉노 on it met it a step sooner and was struck there on the mob's next action, every 0.25-0.5s (offline
    -- profile wrpp seed 1, 76.9-79.8s, run 20261120-184458).
    local coming = nil
    for _, mob in ipairs(snap ~= nil and snap.world.mobs or {}) do
        if mob.oid == oid and mob.x ~= nil and (mob.speed or 0) > 0 then
            local chaser = party.chaser(snap, mob, snap.world)
            coming       = chaser ~= nil and chaser.name == snap.self.name and mob or nil
        end
    end
    local waits = coming ~= nil and math.abs(coming.x - snap.world.x) + math.abs(coming.y - snap.world.y) - 1 or 0
    if waits > 0 and action.guard ~= nil and brain:active(bot) then
        brain:face(bot, action.guard.x, action.guard.y)
    end
    -- The wait for a mob I stepped off is one step of it at a time, and I decide anew after each: the mob I wait for
    -- is one of those that come, and the others get beside me on their way while I watch it alone. Waited out to its
    -- last step, a 검성 that had stepped three tiles off stood up to 2.25s for the 흉노 it had fought and was struck
    -- by those that came first before it did anything (online 20261130-144809, seen by the user; a step of one tile
    -- waits one step, so it never showed there).
    -- The watch is no longer than leaves me a step off a mob that came beside me as it began: another mob gets beside
    -- me while I watch this one, and its clock runs from then.
    local watch = coming ~= nil and coming.speed or 0
    for _, mob in ipairs(coming ~= nil and snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
            watch = math.min(watch, mob.speed)
        end
    end
    if coming ~= nil then
        watch = math.max(1, watch - (snap.pace.step or data.walk) - ((snap.pace or {}).turn or 0))
    end
    local waited = waits > 0
    if waits > 0 then
        brain:watch(bot, oid, watch)
    end
    if action.counter == true or waited then
        local at     = bot:position()
        local beside = false
        for _, mob in ipairs(brain:mobs(bot)) do
            beside = beside or (mob.oid == oid and mob.x ~= nil and math.abs(mob.x - at[1]) + math.abs(mob.y - at[2]) == 1)
        end
        if beside == false then
            return { type = "WAITED" }
        end
    end
    local seen   = brain:observe(bot)
    local before = bot:position()
    local struck = nil
    for _, mob in ipairs(brain:mobs(bot)) do
        struck = mob.oid == oid and mob or struck
    end
    local event  = brain:engage(bot, oid, setmetatable({ pace = data.walk }, { __index = action.maneuver }))
    local target = nil
    for _, mob in ipairs(brain:mobs(bot)) do
        target = mob.oid == oid and mob or target
    end
    if action.maneuver.kind == MANEUVER.CAST then
        local told = M.answered(action, event.type, seen, brain:observe(bot).hp, struck, target)
        if told ~= event.type then
            event = { type = told }
        end
    end
    if target ~= nil and target.x ~= nil and M.vault_past(brain, bot, event, target.x, target.y) then
        event = brain:engage(bot, oid, setmetatable({ pace = data.walk }, { __index = action.maneuver }))
    end
    local after   = bot:position()
    local visible = {}
    for _, mob in ipairs(brain:mobs(bot)) do
        visible[tostring(mob.oid)] = mob
    end
    trace.engage(brain, bot, oid, action, event.type)
    ledger.engage(brain, bot, action, event, seen, struck, target)
    local landed = brain:recall(bot, "mended")
    local mended = M.mended(landed, action, event.type, seen.mp, oid, seen.now or 0, bot:name())
    if mended ~= landed then
        brain:remember(bot, "mended", mended)
        local posted = party.posted[bot:name()]
        if posted ~= nil then
            posted.mended = mended
            brain:post(bot, posted)
        end
    end
    local memory, blocked = M.settle(brain:recall(bot, "battle"), brain:recall(bot, "unreachable"), oid, seen.map,
        action, event, brain:observe(bot).now, visible, before[1] ~= after[1] or before[2] ~= after[2],
        { x = after[1], y = after[2] })
    if data.journal and event.type == "REFUSED" then
        local mob = visible[tostring(oid)]
        log("debug",
            string.format("[brain:refused] bot=%s key=%s at=%s,%s mob=%s %s,%s hp=%s mp=%s", bot:name(),
                tostring(action.key),
                tostring(after[1]), tostring(after[2]), tostring(mob ~= nil and mob.name), tostring(mob ~= nil and mob.x),
                tostring(mob ~= nil and mob.y), tostring(mob ~= nil and mob.hp), tostring(bot:mp())))
    end
    brain:remember(bot, "battle", memory)
    brain:remember(bot, "unreachable", blocked)
    brain:remember(bot, "dealt",
        M.tally(brain:recall(bot, "dealt"), oid, action, event.type, brain:observe(bot).now, seen.map,
            M.splashed(brain:mobs(bot), { x = before[1], y = before[2] }, struck, action)))
    if event.type == "DONE" and action.maneuver.kind == MANEUVER.CAST then
        brain:remember(bot, "cooled", combat.cooled(brain:recall(bot, "cooled"), action.key, brain:observe(bot).now))
    end
    return event
end

return M
