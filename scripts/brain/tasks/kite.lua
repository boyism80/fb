local data    = require("brain.data.combat")
local magic   = require("brain.data.spells")
local battle  = require("brain.policies.battle")
local combat  = require("brain.policies.combat")
local facing  = require("brain.policies.facing")
local party   = require("brain.policies.party")
local score   = require("brain.policies.score")
local spacing = require("brain.policies.spacing")

local M = {}

local SIDES = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
local SPAN  = 3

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
        if (step.x ~= tile.x or step.y ~= tile.y) and shut[step.x .. "," .. step.y] == nil and barred(centers, step) == false and (facts.floor == nil or facts.floor(snap.world.map, step.x, step.y)) then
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
        if shut[tile.x .. "," .. tile.y] == nil and barred(centers, tile) == false and (facts.floor == nil or facts.floor(snap.world.map, tile.x, tile.y)) and (facts.warp == nil or facts.warp(snap.world.map, tile.x, tile.y) == false) then
            local found, rate, stays = {}, 0, false
            for _, other in ipairs(snap.world.mobs or {}) do
                stays = stays or (other.oid ~= gone.oid and other.x ~= nil and combat.hits(other) and apart(tile, other) <= 1)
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
        if mob.x ~= nil and combat.hits(mob) and apart(mob, snap.world) == 1 and (found == nil or (memory ~= nil and memory.oid == mob.oid)) then
            found = mob
        end
    end
    return found ~= nil and chases_me(snap, found) and found or nil
end

local function stride(snap)
    return math.floor(combat.cast(snap) / (snap.pace.step or data.walk) + 0.5)
end

-- When a mob may next act. A mob acts once a speed and no sooner (server mob::action, checked every 100ms), a walk or
-- a blow alike, and strikes whoever it finds beside it as it acts: so from the look that showed it step beside me I
-- have its speed, less what passed since, to strike it and be off its side, and beside it past that I am struck.
-- Where its last act is told (acted) that is its clock; where only its place is (the bot's own sight), it is the
-- look before the one that showed it moved, the earliest it can have stepped, and a mob first seen beside me may act
-- at once.
local looks   = {}
local clocked = setmetatable({}, { __mode = "k" })

local function clocks(snap)
    local known = clocked[snap]
    if known ~= nil then
        return known
    end
    local name = snap.self.name or ""
    local now  = snap.now or 0
    local kept = looks[name]
    if kept == nil or kept.map ~= snap.world.map or now < kept.at then
        kept = { map = snap.world.map, at = now, mobs = {} }
    end
    known = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            local was   = kept.mobs[mob.oid]
            local since = mob.acted
            local moved = was ~= nil and was.x == mob.x and was.y == mob.y and was.moved or now
            if since == nil and was == nil then
                since = now - (mob.speed or 0)
            elseif since == nil and (was.x ~= mob.x or was.y ~= mob.y) then
                since = kept.at
            elseif since == nil then
                since = was.since
            end
            known[mob.oid] = { x = mob.x, y = mob.y, since = since, moved = moved }
        end
    end
    looks[name]   = { map = snap.world.map, at = now, mobs = known }
    clocked[snap] = known
    return known
end

-- A mob that only strikes back strikes no one until it is struck (server: retaliate_ai), told by its bar.
local function strikes(snap, mob)
    return mob.x ~= nil and combat.hits(mob) and (combat.seeks(mob) or (mob.ratio or 1) < 1) and (mob.speed or 0) > 0 and facing.held(snap, mob) == false
end

-- The mobs that strike me, each with the time of its next act: those that come for me, and one beside me that
-- comes for a crewmate it cannot step toward, which strikes whoever stands beside it (spacing.comes). A mob on a
-- crewmate that can reach it is none of mine to step off: it walks on, and the hunt frees the crewmate of it.
local listed = setmetatable({}, { __mode = "k" })

local function threats(snap, facts)
    if listed[snap] ~= nil then
        return listed[snap]
    end
    local now   = snap.now or 0
    local seen  = clocks(snap)
    local taken = {}
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
        end
    end
    local list = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if strikes(snap, mob) and spacing.comes(snap, facts, mob, snap.world, taken) then
            table.insert(list, { mob = mob, due = math.max(now, seen[mob.oid].since + mob.speed) })
        end
    end
    listed[snap] = list
    return list
end

-- The earliest a blow can land on whoever stands on a tile from a given time on: a mob beside the tile strikes as
-- it next acts, one farther as many acts later as it has steps to the tile's side, and each act of a mob before
-- that time has brought it a step nearer.
local function earliest(list, x, y, from)
    local soonest = math.huge
    for _, entry in ipairs(list) do
        local gap = math.max(1, math.abs(entry.mob.x - x) + math.abs(entry.mob.y - y))
        local due = entry.due
        while due < from do
            gap = math.max(1, gap - 1)
            due = due + entry.mob.speed
        end
        soonest = math.min(soonest, due + (gap - 1) * entry.mob.speed)
    end
    return soonest
end

local floors = {}
local plays  = setmetatable({}, { __mode = "k" })

-- Where I walk to and what it costs me, weighed by the clock (user 12-01: kiting, I am not struck, never shut in and
-- never out of my healers' reach). A walk is any way of tiles no longer than I walk in a mob's act, each a step's
-- time after the last, begun once my strike is done (lead), and what I take of it now is its first straight stretch,
-- the rest weighed anew from there: held to straight lines, a 검성 the mobs had pushed to the corner of its rooted
-- 진선's sight had no line left and stood there struck (offline floor-entry scene, profile w4pp seed 7, 17.7-20.0s).
-- A mob lands a blow on a walk where its act finds me on a tile beside it, so the blows of a
-- walk are the mobs whose next act does, and a walk of several tiles past a mob costs none where I am gone by its act
-- (held to the tiles I reach before the first act, a 검성 with five 흉노 about it and 366ms left had a tile three steps
-- off no mob was near and took none: offline floor-entry scene, profile w4pp seed 6, 19.6s).
-- The walk taken is the one with the fewest blows; then one whose end leaves me the time to step off again before any
-- mob can strike there (stepped beside a mob 132ms from its act, that 검성 was struck and shut in by three within two
-- seconds, same scene, 26.5-28.1s); then one whose end keeps a side I could still leave by; then the end on the
-- most open ground, the floor within a mob's act of my walk about it, as a wall takes it off as a pocket does; then
-- the end with two such sides; then the fewest steps, then the end nearest the mobs that come for me, as they are
-- struck again the sooner. The open ground goes before the second side: the tile straight off the pack always keeps
-- two, and taken for that a 검성 walked from (22,19) to the wall at (19,19), its ground 24, 20 and 15 tiles on the
-- way against 25 a step to the side, and was shut in there by three (same scene, 57.0-60.1s). Every tile of it is
-- on floor no one stands on. An end in every crewmate's sight goes before one that is not (user 12-01: kiting never
-- takes me out of my healers' reach), yet after the blows and the way off: shut in is worse than a step out of
-- sight I walk back from. After that sight goes the end fewer mobs are two tiles or less from, past the one I
-- strike as it comes: the mobs that reach my side in one act come from as many sides, and a 검성 with six 흉노 north
-- and east of it and one more coming from the south stepped south, the wall west of it, and had three beside it an
-- act later (same scene, seed 7, 16.9-17.7s). The open ground goes next, before how long the end is left alone,
-- the way to the nearest tile that is no floor: taken after, a 검성 stepped into the corner at (19,21) of 흉노족4,
-- two walls beside it, in two seeds of five and was held there by two 흉노 for the rest of the two minutes (same
-- scene, seeds 7 and 8). An end no mob can strike for a whole act goes next: beside a mob with the
-- time to step off again and no more, a 검성 stepped from one such tile to the next, 265ms and then 15ms left it,
-- and was struck on the third (same scene, seed 6, 19.7-20.2s). An end that leaves a walk more inside the crew's
-- sight goes before open ground: at its
-- edge the next walk has no tile, and a 검성 nine tiles east of its 진선 had only the two tiles north and south of it
-- to step between until three 흉노 shut it in (same scene, seed 6, 28.2-28.9s).
local function haven(snap, facts, most, lead, goal)
    if most < 1 then
        return nil
    end
    local list  = threats(snap, facts)
    local now   = snap.now or 0
    local step  = snap.pace.step or data.walk
    local turn  = math.max((snap.pace or {}).turn or 0, (snap.pace or {}).latency or 0)
    local slow  = 0
    local taken = {}
    for _, entry in ipairs(list) do
        slow = math.max(slow, entry.mob.speed)
    end
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
        end
    end
    local crew, crewed = {}, {}
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            table.insert(crew, member.world)
            taken[member.world.x .. "," .. member.world.y]  = true
            crewed[member.world.x * 65536 + member.world.y] = true
        end
    end
    local ground = floors[snap.world.map]
    if ground == nil then
        ground                 = {}
        floors[snap.world.map] = ground
    end
    local function floor(x, y)
        local key = x * 65536 + y
        if ground[key] == nil then
            ground[key] = x >= 0 and y >= 0 and (facts.floor == nil or facts.floor(snap.world.map, x, y)) and (facts.warp == nil or facts.warp(snap.world.map, x, y) ~= true)
        end
        return ground[key]
    end
    local function open(x, y)
        return taken[x .. "," .. y] == nil and floor(x, y)
    end
    -- A step is one the server lets me take: an object's side bars it between two tiles of floor, and counted as
    -- open a 검성 at (37,20) of 흉노족4 was told to step north to (37,19) eleven times in five seconds, its walk
    -- going round by (36,20) each time, beside the three 흉노 it stepped off (offline floor-entry scene, profile
    -- w4pp seed 616, 70.0-75.4s).
    local crossed = ground.crossed
    if crossed == nil then
        crossed        = {}
        ground.crossed = crossed
    end
    local function passes(x, y, dx, dy)
        if facts.crosses == nil then
            return true
        end
        local key = (x * 65536 + y) * 16 + (dx + 1) * 4 + dy + 1
        if crossed[key] == nil then
            crossed[key] = facts.crosses(snap.world.map, x, y, dx, dy)
        end
        return crossed[key]
    end
    -- Whether a tile is past the sight of every crewmate.
    local seen
    local function outside(x, y)
        local past = 0
        for _, at in ipairs(crew) do
            past = past + math.max(0, math.abs(at.x - x) - (data.sight.x - most)) + math.max(0, math.abs(at.y - y) - (data.sight.y - most))
        end
        return past, seen(x, y) == 0
    end
    -- The room the tile I stand on leaves me once every mob has taken its next step toward it: the tiles I could
    -- still walk to from it that none of them would then stand on or beside. With none I do not wait there: waited
    -- for on a tile by a wall with three sides open, three 흉노 two tiles off on those three sides stood on all of
    -- them an act later (offline floor-entry scene, profile w4pp seed 7, 43.1-44.2s). A walk's end is told by
    -- whether it leaves any, not by how much: taken for the most room, a 검성 walked out of its 진선's sight in 30%
    -- of its decisions against 15%, was struck 159 times against 123 and its 진선 258 times against 26 (same scene,
    -- seeds 6-8, 120s each).
    local rooms = {}
    local function room(x, y)
        local memo = x * 65536 + y
        if rooms[memo] ~= nil then
            return rooms[memo]
        end
        local shut = {}
        for _, entry in ipairs(list) do
            local mx, my = entry.mob.x, entry.mob.y
            local dx, dy = x - mx, y - my
            if math.abs(dx) + math.abs(dy) > 1 then
                if math.abs(dx) >= math.abs(dy) then
                    mx = mx + (dx > 0 and 1 or -1)
                else
                    my = my + (dy > 0 and 1 or -1)
                end
            end
            shut[mx .. "," .. my] = true
            for _, side in ipairs(SIDES) do
                shut[(mx + side[1]) .. "," .. (my + side[2])] = true
            end
        end
        local reached = { [x .. "," .. y] = true }
        local edge    = { { x = x, y = y } }
        local count   = 0
        for _ = 1, most do
            local next = {}
            for _, at in ipairs(edge) do
                for _, side in ipairs(SIDES) do
                    local nx, ny = at.x + side[1], at.y + side[2]
                    local key    = nx .. "," .. ny
                    if reached[key] == nil and shut[key] == nil and ((nx == snap.world.x and ny == snap.world.y) or open(nx, ny)) and passes(at.x, at.y, side[1], side[2]) then
                        reached[key] = true
                        count        = count + 1
                        table.insert(next, { x = nx, y = ny })
                    end
                end
            end
            edge = next
        end
        rooms[memo] = count
        return count
    end
    -- The ground that is mine from a tile: the floor in my crew's sight I get to before any mob can strike me on
    -- it, walking from that tile through such floor alone. A pocket, a wall's side and the edge of my healers' sight
    -- have little of it long before I am shut in there, and what is beside the tile does not tell: a 검성 stepping
    -- off three 흉노 north of it went down the west wall of 흉노족5-2 from (9,35) to (9,38), three sides open at each
    -- step, and at the wall south of (9,38) no walk was left it and the three took its three sides (offline
    -- floor-entry scene, profile w4pp seed 1116, 49.6-52.9s).
    -- A tile is mine once for each crewmate that sees it, and the way to it may leave their sight: held to the floor
    -- every crewmate sees, two 진선 rooted seven rows apart left a 검성 a band of 14 by 8 tiles, the pack behind it
    -- filled the band from wall to wall, and it stepped west along it for twenty seconds, 75 tiles its own down to
    -- none at the wall, where no walk round the pack was counted (same scene, seed 1416, 25.7-44.9s).
    local lx, hx, ly, hy = math.huge, -math.huge, math.huge, -math.huge
    for _, at in ipairs(crew) do
        lx, hx = math.min(lx, at.x - data.sight.x), math.max(hx, at.x + data.sight.x)
        ly, hy = math.min(ly, at.y - data.sight.y), math.max(hy, at.y + data.sight.y)
    end
    if #crew == 0 then
        lx, hx = snap.world.x - data.sight.x, snap.world.x + data.sight.x
        ly, hy = snap.world.y - data.sight.y, snap.world.y + data.sight.y
    end
    function seen(x, y)
        if #crew == 0 then
            return 1
        end
        local count = 0
        for _, at in ipairs(crew) do
            count = count + ((math.abs(at.x - x) <= data.sight.x and math.abs(at.y - y) <= data.sight.y) and 1 or 0)
        end
        return count
    end
    local struck = {}
    local function strikes_at(x, y)
        local key = x * 65536 + y
        if struck[key] == nil then
            local found = math.huge
            for _, entry in ipairs(list) do
                found = math.min(found, math.max(entry.due, now) + math.max(0, math.abs(entry.mob.x - x) + math.abs(entry.mob.y - y) - 1) * entry.mob.speed)
            end
            struck[key] = found
        end
        return struck[key]
    end
    local owned = {}
    local function mine(x, y)
        local memo  = x * 65536 + y
        local there = now + lead + (math.abs(x - snap.world.x) + math.abs(y - snap.world.y)) * step
        if owned[memo] ~= nil then
            return owned[memo]
        end
        local wx, ex  = math.min(lx, x - most), math.max(hx, x + most)
        local ny_, sy = math.min(ly, y - most), math.max(hy, y + most)
        local reached = { [x * 65536 + y] = true }
        local edge    = { x, y }
        local count   = 0
        local at      = there
        while #edge > 0 do
            at = at + step
            local next = {}
            for index = 1, #edge, 2 do
                for _, side in ipairs(SIDES) do
                    local tx, ty = edge[index] + side[1], edge[index + 1] + side[2]
                    local key    = tx * 65536 + ty
                    if reached[key] == nil and tx >= wx and tx <= ex and ty >= ny_ and ty <= sy then
                        reached[key] = true
                        if at + step + turn <= strikes_at(tx, ty) and ((tx == snap.world.x and ty == snap.world.y) or open(tx, ty)) and
                            passes(edge[index], edge[index + 1], side[1], side[2]) then
                            count = count + seen(tx, ty)
                            next[#next + 1] = tx
                            next[#next + 1] = ty
                        end
                    end
                end
            end
            edge = next
        end
        owned[memo] = count
        return count
    end
    -- The blows a tile costs me over the acts it takes the mobs after me to come to it, played out: each act a
    -- mob beside me strikes and one that comes for me steps toward me as the server's do, and I walk to the tile
    -- farthest from them that I reach in an act. A tile I am shut in on costs blows here and one I can leave costs
    -- none, whatever stands about it now: counted by the ground about a tile as the mobs stand, a 검성 at (19,17)
    -- of 흉노족4 took (19,20) for 240 tiles its own, a pocket by the west wall with an object's side south of it,
    -- found 2 there as the pack came up and was held in it by two 흉노 for the rest of the two minutes (offline
    -- floor-entry scene, profile w4pp seed 616, 75.4-78.4s).
    -- What a tile costs played out is the same whenever in this look I come to it, so the walk after a strike and
    -- the walk in its place share it.
    local shared = plays[snap]
    if shared == nil then
        shared = { chasing = {}, played = {} }
        for index, entry in ipairs(list) do
            shared.chasing[index] = chases_me(snap, entry.mob)
        end
        plays[snap] = shared
    end
    local chasing, played = shared.chasing, shared.played
    local function fled(x, y)
        local memo = x * 65536 + y
        if played[memo] ~= nil then
            return played[memo]
        end
        local mobs, held, acts = {}, {}, 0
        for index, entry in ipairs(list) do
            mobs[index] = { x = entry.mob.x, y = entry.mob.y, chases = chasing[index] }
            held[entry.mob.x * 65536 + entry.mob.y] = true
            if chasing[index] then
                acts = math.max(acts, math.abs(entry.mob.x - x) + math.abs(entry.mob.y - y))
            end
        end
        local function free(tx, ty)
            local key = tx * 65536 + ty
            return held[key] == nil and crewed[key] == nil and floor(tx, ty)
        end
        local mx, my, blows = x, y, 0
        for _ = 1, acts do
            for _, mob in ipairs(mobs) do
                local dx, dy = mx - mob.x, my - mob.y
                if math.abs(dx) + math.abs(dy) == 1 then
                    blows = blows + 1
                elseif mob.chases then
                    local wide = math.abs(dx) >= math.abs(dy)
                    for try = 1, 2 do
                        local sx, sy = 0, 0
                        if (try == 1) == wide then
                            sx = dx > 0 and 1 or (dx < 0 and -1 or 0)
                        else
                            sy = dy > 0 and 1 or (dy < 0 and -1 or 0)
                        end
                        local tx, ty = mob.x + sx, mob.y + sy
                        if (sx ~= 0 or sy ~= 0) and (tx ~= mx or ty ~= my) and free(tx, ty) and passes(mob.x, mob.y, sx, sy) then
                            held[mob.x * 65536 + mob.y] = nil
                            mob.x, mob.y                = tx, ty
                            held[tx * 65536 + ty]       = true
                            break
                        end
                    end
                end
            end
            local bx, by, near, kept, sum = mx, my, -1, -1, -1
            local function tried(tx, ty)
                local least, whole = math.huge, 0
                for _, mob in ipairs(mobs) do
                    local gap = math.abs(mob.x - tx) + math.abs(mob.y - ty)
                    least     = math.min(least, gap)
                    whole     = whole + gap
                end
                local sight = seen(tx, ty)
                if least > near or (least == near and (sight > kept or (sight == kept and whole > sum))) then
                    bx, by, near, kept, sum = tx, ty, least, sight, whole
                end
            end
            tried(mx, my)
            local reached = { [mx * 65536 + my] = true }
            local edge    = { mx, my }
            for _ = 1, most do
                local next = {}
                for index = 1, #edge, 2 do
                    for _, side in ipairs(SIDES) do
                        local tx, ty = edge[index] + side[1], edge[index + 1] + side[2]
                        local key    = tx * 65536 + ty
                        if reached[key] == nil and free(tx, ty) and passes(edge[index], edge[index + 1], side[1], side[2]) then
                            reached[key] = true
                            tried(tx, ty)
                            next[#next + 1] = tx
                            next[#next + 1] = ty
                        end
                    end
                end
                edge = next
            end
            mx, my = bx, by
        end
        played[memo] = blows
        return blows
    end
    local home  = room(snap.world.x, snap.world.y)
    local best  = nil
    local tiles = { { x = snap.world.x, y = snap.world.y } }
    local trod  = { [snap.world.x .. "," .. snap.world.y] = true }
    local function weigh(walk)
        local x, y  = tiles[walk + 1].x, tiles[walk + 1].y
        local there = now + lead + walk * step
        local blows = 0
        for _, entry in ipairs(list) do
            if entry.due < there then
                -- I stand on a tile from the moment its step begins, the step's time passing after (server: a move is
                -- taken as it comes): counted on it from the step's end, a 검성 stepping up to a 흉노 150ms from
                -- its act was taken to be a tile off still and was struck as it came, 47 of the 48 blows it took in
                -- two minutes (offline floor-entry scene, profile w4pp seed 616).
                local begun = entry.due < now + lead and 0 or math.min(walk, math.floor((entry.due - now - lead) / step) + 1)
                local at    = tiles[begun + 1]
                blows       = blows + ((math.abs(entry.mob.x - at.x) + math.abs(entry.mob.y - at.y) == 1) and 1 or 0)
            end
        end
        local spare = earliest(list, x, y, there) - there
        local safe  = spare >= step + turn
        local exits = 0
        for _, way in ipairs(SIDES) do
            local nx, ny = x + way[1], y + way[2]
            if ((nx == snap.world.x and ny == snap.world.y) or open(nx, ny)) and passes(x, y, way[1], way[2]) and earliest(list, nx, ny, there + step) - there - step >= step + turn then
                exits = exits + 1
            end
        end
        local coming = math.huge
        for index, entry in ipairs(list) do
            if chasing[index] then
                coming = math.min(coming, math.abs(entry.mob.x - x) + math.abs(entry.mob.y - y))
            end
        end
        local past, lost = outside(x, y)
        -- A walk that costs more before it is played out than the best one costs in all is not played out.
        if best ~= nil and blows + (safe and 0 or 1) > best.cost then
            return
        end
        -- An end with ground of my own goes before one with fewer blows: with none I am shut in there, the blows
        -- without end, and a 검성 two 흉노 were beside took the tile east of it no mob could strike within a step, no
        -- ground its own there, over the one south-east a mob could, 38 tiles its own, and four 흉노 stood on its
        -- four sides 750ms on (offline floor-entry scene, profile w4pp seed 1016, 30.5-31.3s). A blow a mob can land
        -- before I step off the end again is counted with those of the walk.
        -- Ground is counted up to what the mobs after me can take of it, each the tile it stands on and the four
        -- beside it: with as much I am not shut in, and more buys nothing a blow is worth. Told only as some or
        -- none, a 검성 with 14 tiles its own and 200 a step north-east went on down the strip between its 진선 and
        -- the west wall of 흉노족4 until two 흉노 held it at (19,14) (same scene, seed 616, 38.8-42.1s).
        local held = mine(x, y)
        local need = (#SIDES + 1) * #list
        -- An end nearer my crew's sight than a walk short of its edge goes before the more ground: ground is much
        -- the same every way on open floor and tells no way to go, and by it alone a 검성 stepped north off the pack
        -- once for each strike, seven tiles up from its 진선's sight to the top wall of 흉노족4, some 290 tiles its
        -- own north and 270 west at every step, and three 흉노 shut it in at the wall (same scene, seed 1116,
        -- 81.6-97.6s).
        local cost = blows + (safe and 0 or 1) + fled(x, y)
        local rank = { -cost, math.min(held, need), -past, safe and math.min(exits, 1) or spare, math.min(room(x, y), 1), held, math.min(spare, slow), -walk,
            -coming }
        if goal ~= nil then
            rank = { -cost, math.min(held, need), safe and math.min(exits, 1) or spare, math.min(room(x, y), 1), -(math.abs(goal.x - x) + math.abs(goal.y - y)), -walk }
        end
        local over = best == nil
        for at = 1, #rank do
            if over == false and rank[at] ~= best.rank[at] then
                over = rank[at] > best.rank[at]
                break
            end
        end
        if over then
            local leg = 1
            while leg < walk and tiles[leg + 2].x - tiles[leg + 1].x == tiles[2].x - tiles[1].x and tiles[leg + 2].y - tiles[leg + 1].y == tiles[2].y - tiles[1].y do
                leg = leg + 1
            end
            best = {
                x = tiles[leg + 1].x,
                y = tiles[leg + 1].y,
                steps = leg,
                rank = rank,
                blows = blows,
                safe = safe,
                spare = spare,
                exits = exits,
                lost = lost,
                whole = walk,
                last = { x = x, y = y },
                mine = math.min(held, need),
                ground = held,
                cost = cost
            }
        end
    end
    local function tread(walk)
        local from = tiles[walk]
        for _, side in ipairs(SIDES) do
            local x, y = from.x + side[1], from.y + side[2]
            local key  = x .. "," .. y
            if trod[key] == nil and open(x, y) and passes(from.x, from.y, side[1], side[2]) then
                trod[key]       = true
                tiles[walk + 1] = { x = x, y = y }
                weigh(walk)
                if walk < most then
                    tread(walk + 1)
                end
                tiles[walk + 1] = nil
                trod[key]       = nil
            end
        end
    end
    tread(1)
    return best, home, math.min(mine(snap.world.x, snap.world.y), (#SIDES + 1) * #list), mine(snap.world.x, snap.world.y), fled(snap.world.x, snap.world.y)
end

-- Whether no walk of the mobs about me, played out, shuts me in from where I stand, my walk in each of their acts
-- no longer than the quickest of them lets me: by the slowest, a mob that all but never acts gave a walk of
-- 400,000 tiles to search (brain unit test, area cast plan).
function M.calm(snap, facts)
    local quick = math.huge
    for _, entry in ipairs(threats(snap, facts)) do
        quick = math.min(quick, entry.mob.speed)
    end
    if quick == math.huge or snap.world.x == nil then
        return true
    end
    local _, _, _, _, stay = haven(snap, facts, math.max(1, math.floor(quick / (snap.pace.step or data.walk))), 0)
    return stay == nil or stay == 0
end

-- The ground that is mine where I stand (haven), my walk in each act of the mobs that come for me no longer than the
-- quickest of them lets me, against what each takes of it: the tile it stands on and the four beside it.
function M.ground(snap, facts)
    local list  = threats(snap, facts)
    local quick = math.huge
    for _, entry in ipairs(list) do
        quick = math.min(quick, entry.mob.speed)
    end
    if quick == math.huge or snap.world.x == nil then
        return math.huge, 0, #SIDES + 1
    end
    local _, _, _, mine = haven(snap, facts, math.max(1, math.floor(quick / (snap.pace.step or data.walk))), 0)
    return mine, (#SIDES + 1) * #list, #SIDES + 1
end

-- The answer to the mobs' clocks, before anything else a striker does. With a mob beside me: the strike and the walk
-- off in one where that leaves me unstruck and somewhere I can leave again; else the walk alone where it spares me
-- blows; else the strike where I stand. With none beside me but one a step from it, I leave a tile I could not get
-- off again for one I can.
local answers = setmetatable({}, { __mode = "k" })

-- The strike my last full decision chose at a mob beside me, and the swing it last chose: what a decision made on
-- the clocks alone strikes with (M.quick).
local struck = {}

local function recalled(snap, list)
    local memo = struck[snap.self.name or ""]
    if memo == nil or memo.last == nil then
        return nil
    end
    local mob = nil
    for _, entry in ipairs(list) do
        if apart(entry.mob, snap.world) == 1 and (mob == nil or entry.mob.oid == memo.last.oid or (mob.oid ~= memo.last.oid and (entry.mob.ratio or 1) < (mob.ratio or 1))) then
            mob = entry.mob
        end
    end
    local base = memo.last
    if base.maneuver.kind ~= MANEUVER.SWING and (combat.can_cast(snap) == false or combat.ready(snap, base.key) == false or (base.maneuver.cost or 0) > (snap.self.mp or 0)) then
        base = memo.swing
    end
    if mob == nil or base == nil then
        return nil
    end
    local action = {}
    for key, entry in pairs(base) do
        action[key] = entry
    end
    action.oid, action.mob, action.mob_id = mob.oid, mob.name, mob.id
    action.after, action.trail, action.awaiting = nil, nil, nil
    return action
end

local function answer(snap, facts, quick)
    if snap.self.ghost or snap.world.x == nil or score.melee(snap, facts) == false then
        return nil
    end
    -- A plan of an area cast leads my walks to its aura once its pack holds enough (tasks.sweep), the clocks first.
    local goal   = quick ~= true and require("brain.tasks.sweep").goal(snap, facts) or nil
    local now    = snap.now or 0
    local list   = threats(snap, facts)
    local slow   = 0
    local beside = 0
    local close  = false
    for _, entry in ipairs(list) do
        local gap = apart(entry.mob, snap.world)
        slow      = math.max(slow, entry.mob.speed)
        if gap == 1 then
            beside = beside + 1
        elseif gap == 2 then
            close = true
        end
    end
    local step  = snap.pace.step or data.walk
    local turn  = math.max((snap.pace or {}).turn or 0, (snap.pace or {}).latency or 0)
    local reach = math.max(1, math.floor(slow / step))
    local function walk(to)
        return { kind = ACTION.MOVE, dest = { map = snap.world.map, x = to.x, y = to.y, range = 0, steps = to.steps, placed = true, engaged = true } }
    end
    if beside == 0 then
        -- Out of a crewmate's sight I walk back into it before I wait for anything (user 12-01: kiting never takes me
        -- out of my healers' reach): a walk that had to leave it to keep me unstruck ended there, and waiting where
        -- it ended a 검성 stood out of its 진선's sight in 21% of its decisions over five seeds, 29% and 38% in the two
        -- it was struck least in (offline floor-entry scene, profile w4pp seeds 6-10, 120s each).
        local astray, mates = 0, 0
        for _, member in ipairs(party.members(snap)) do
            if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
                mates  = mates + 1
                astray = astray + ((math.abs(member.world.x - snap.world.x) > data.sight.x or math.abs(member.world.y - snap.world.y) > data.sight.y) and 1 or 0)
            end
        end
        astray = mates > 0 and astray == mates
        -- A tile with no ground of my own left is left for one with some before any mob is beside me: by then no
        -- walk off it is left (a 검성 waited at (19,19) with five 흉노 two and three tiles off it on three sides, no
        -- ground its own, and stepped between two tiles under their blows from there on until four shut it in:
        -- same scene, seed 1016, 30.0-31.3s).
        local near = false
        for _, entry in ipairs(list) do
            near = near or apart(entry.mob, snap.world) <= reach + 1
        end
        local off, here, ground, whole, stay = nil, nil, nil, nil, nil
        if near or astray then
            off, here, ground, whole, stay = haven(snap, facts, reach, 0, goal)
        end
        -- More ground is walked to whatever the walk costs, as a walk is ranked: waiting for a walk no mob could
        -- strike, a 검성 by its 진선 with 148 tiles its own a step off stood until three 흉노 took its other three
        -- sides (same scene, seed 1116, 6.9-7.2s).
        -- A walk that costs nothing is taken for any more ground, past what the mobs can take now: waiting, I
        -- give up no strike for it, and what they can take grows as more come (a 검성 waiting by its rooted 진선
        -- with nine 흉노 about had 150 tiles a step east, as much as nine take where it stood, and 16 anywhere
        -- 800ms on: same scene, seed 1316, 41.0-41.8s).
        if off ~= nil and (off.cost < stay or (off.cost == stay and off.mine > ground) or (off.blows == 0 and off.safe and (here == 0 or (astray and off.lost == false) or off.ground > whole))) then
            return walk(off)
        end
        return nil
    end
    local strike = nil
    if quick then
        strike = recalled(snap, list)
    else
        local aimed = battle.target(snap, facts, function(other)
            return other.x ~= nil and combat.hits(other) and apart(other, snap.world) == 1
        end)
        if aimed ~= nil and aimed.choice.walk ~= nil then
            local plain = {}
            for key, entry in pairs(aimed.choice) do
                plain[key] = entry
            end
            plain.walk, plain.approach = nil, nil
            aimed = setmetatable({ choice = plain }, { __index = aimed })
        end
        strike = aimed ~= nil and battle.propose(aimed) or nil
        if strike ~= nil and strike.kind ~= ACTION.ATTACK then
            strike = nil
        end
        if strike ~= nil and strike.maneuver ~= nil and (strike.maneuver.steps or 0) == 0 and strike.maneuver.kind ~= MANEUVER.USE then
            local memo = struck[snap.self.name or ""] or {}
            memo.last  = strike
            if strike.maneuver.kind == MANEUVER.SWING then
                memo.swing = strike
            end
            struck[snap.self.name or ""] = memo
        end
    end
    -- Mobs beside me that I do not strike and that do not come for me are none of this answer's: they are on a
    -- crewmate, and the hunt frees it of them.
    local chased = false
    for _, entry in ipairs(list) do
        chased = chased or (apart(entry.mob, snap.world) == 1 and chases_me(snap, entry.mob))
    end
    if strike == nil and chased == false then
        return nil
    end
    -- The strike is done once it may be made, a swing after its backswing and a cast after the last one's interval,
    -- and told: the walk off begins then.
    local spent = strike ~= nil and (strike.maneuver.kind == MANEUVER.SWING and combat.backswing(snap) or combat.cooldown(snap)) or 0
    -- A step's time is kept to spare past the strike: its wait is told in holds of the decide loop and runs over,
    -- and a strike the clock left room for to the millisecond was made 334ms after it was chosen, the walk off it
    -- 19ms late (offline floor-entry scene, profile w4pp seed 6, 53.0-53.6s).
    local after = strike ~= nil and haven(snap, facts, reach, spent + turn + step, goal) or nil
    if after ~= nil and after.blows == 0 and after.safe then
        local action = {}
        for key, entry in pairs(strike) do
            action[key] = entry
        end
        local expect, speed = {}, 0
        for _, entry in ipairs(list) do
            if apart(entry.mob, snap.world) == 1 and chases_me(snap, entry.mob) then
                table.insert(expect, entry.mob.oid)
                speed = math.max(speed, entry.mob.speed * math.max(1, apart(entry.mob, after) - 1))
            end
        end
        action.after = {
            dest = { map = snap.world.map, x = after.x, y = after.y, range = 0, steps = after.steps, placed = true },
            oid = strike.oid,
            expect = expect,
            speed = speed,
            covers = described(snap),
            always = beside > 1 or nil,
        }
        return action
    end
    local off = haven(snap, facts, reach, turn, goal)
    if off ~= nil and (off.blows < beside or (off.blows == beside and off.safe)) then
        return walk(off)
    end
    return strike
end

function M.await(snap, facts)
    if snap.self.ghost or snap.world.x == nil or score.melee(snap, facts) == false then
        return nil
    end
    local now       = snap.now or 0
    local list      = threats(snap, facts)
    -- A mob that comes for me is waited for where I stand and struck as it steps beside me, however far it still
    -- is: walked to, I am beside it with its act unknown to my walk (a 검성 that had stepped three tiles off two
    -- 흉노 walked back to them and stood beside both 50ms before they acted, and was shut in by three a quarter
    -- of a second on: offline floor-entry scene, profile w4pp seed 7, 11.0-11.4s). One that has not moved for two
    -- of its acts is not coming, and one farther off than I walk in its act and a step is walked toward as ever,
    -- the walk taken by the clock once it is that near (toward). With a mob in my sight that comes for a
    -- crewmate the wait is not mine to take before the rest of what I do: its draw and my crew's care come
    -- first, as ever (waited through, the mobs on two 진선 stayed on them and struck them 574 times in ten minutes
    -- against 57 in six: same scene, seeds 6-10).
    local seen      = clocks(snap)
    local centers   = covers(snap)
    local near, gap = nil, math.huge
    for _, entry in ipairs(list) do
        local mob = entry.mob
        local far = apart(mob, snap.world)
        if chases_me(snap, mob) == false then
            return nil
        end
        if far > 1 and far < gap and far <= math.max(1, math.floor(mob.speed / (snap.pace.step or data.walk))) + 1 and moves(snap, mob, centers) and
            now - seen[mob.oid].moved <= 2 * mob.speed then
            near, gap = mob, far
        end
    end
    local found = near ~= nil and battle.target(snap, facts, function(other)
        return other.oid == near.oid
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
    return action
end

-- A walk of mine that is no step of this answer is taken by the same clock while a mob that strikes me is within its
-- walk of me: the stretch of it toward where I go that no mob's act finds me beside, or none (false) where there is
-- no such stretch, and the walk as it was (nil) with no such mob. Walked as planned, a 검성 on its way to its crew's
-- rally went through seven 흉노, stood among four of them out of its 진선's sight and died there three seconds on
-- (offline floor-entry scene, profile w4pp seed 7, 28.1-31.2s).
function M.toward(snap, facts, dest, strike)
    if snap.self.ghost or snap.world.x == nil or score.melee(snap, facts) == false or dest == nil or dest.x == nil or dest.map ~= snap.world.map or dest.engaged == true then
        return nil
    end
    -- A walk told to keep off no mob is the step off a tile a crewmate lands on, and is taken as it is.
    if type(dest.threats) == "table" and #dest.threats == 0 then
        return nil
    end
    local list = threats(snap, facts)
    local step = snap.pace.step or data.walk
    local slow = 0
    local near = false
    for _, entry in ipairs(list) do
        slow = math.max(slow, entry.mob.speed)
    end
    local reach = math.max(1, math.floor(slow / step))
    for _, entry in ipairs(list) do
        near = near or apart(entry.mob, snap.world) <= reach + 1
    end
    if near == false then
        return nil
    end
    local turn = math.max((snap.pace or {}).turn or 0, (snap.pace or {}).latency or 0)
    local off, _, ground, _, stay = haven(snap, facts, reach, turn, dest)
    -- A walk up to a mob I mean to strike ends with the time to strike it and step off again, or is not begun.
    local need = strike and math.max(combat.backswing(snap), combat.cooldown(snap)) + step + turn or 0
    if off == nil or off.blows > 0 or off.safe == false or off.spare < need or off.cost > stay or (off.cost == stay and off.mine < ground) or math.abs(dest.x - off.last.x) + math.abs(dest.y - off.last.y) >= math.abs(dest.x - snap.world.x) + math.abs(dest.y - snap.world.y) then
        return false
    end
    return { map = snap.world.map, x = off.x, y = off.y, range = 0, steps = off.steps, placed = true, engaged = true }
end

function M.answer(snap, facts)
    if answers[snap] == nil then
        answers[snap] = answer(snap, facts) or false
    end
    return answers[snap] or nil
end

-- The answer to the clocks alone, with nothing else weighed: within a mob's act of a full decision that left me
-- fighting, the mobs have moved and the rest of what was weighed then has not, so I answer where they stand now
-- and strike with what that decision chose (user 12-01: the kite's step is decided fast and the rest a mob's act
-- apart). A full decision takes long enough for the mobs to move under it: with 60ms between the look and the act
-- a 검성 was struck 108 times in twenty minutes against 16 with none, and 59 with 25ms (offline floor-entry scene,
-- profile w4pp seeds 6-15). My life is weighed in full again as soon as the blows about me could end it, a
-- crewmate falls or rises, or the map changes.
local fulls = {}

local function living(snap)
    local count = 0
    for _, member in ipairs(party.members(snap)) do
        count = count + (member.self.ghost == false and 1 or 0)
    end
    return count
end

function M.forget()
    for name in pairs(fulls) do
        fulls[name] = nil
    end
    for name in pairs(struck) do
        struck[name] = nil
    end
end

function M.keep(snap, task)
    fulls[snap.self.name or ""] = { at = snap.now or 0, map = snap.world.map, crew = living(snap), fighting = task == "DEFEND" or task == "FIELD" }
end

function M.quick(snap, facts)
    if snap.record.memory.sweeping ~= nil then
        return nil
    end
    local last = fulls[snap.self.name or ""]
    if last == nil or last.fighting ~= true or last.map ~= snap.world.map or snap.self.ghost or snap.world.x == nil or score.melee(snap, facts) == false then
        return nil
    end
    local pace = math.huge
    for _, entry in ipairs(threats(snap, facts)) do
        pace = math.min(pace, entry.mob.speed)
    end
    if pace == math.huge or (snap.now or 0) - last.at >= pace or (snap.now or 0) < last.at or living(snap) ~= last.crew or snap.self.hp <= battle.burst(snap, true) then
        return nil
    end
    local found = answer(snap, facts, true)
    -- With a mob that close and no walk or strike to make, I wait for it where I stand: weighed in full, the wait
    -- was 32-45% of a 검성's decisions and each took long enough for the mob to come up under it.
    if found == nil and M.none(snap, facts) == false then
        return { kind = ACTION.HOLD }
    elseif found == nil or (found.kind ~= ACTION.MOVE and found.after == nil) then
        return nil
    end
    answers[snap] = found
    return found
end

-- The answer goes before the rest of what I do where it takes me off the mobs. A strike where I stand, no walk
-- left me, is one of the things the fight weighs: its food, its heals and its strikes are what is left to one shut
-- in.
function M.pressed(snap, facts)
    local found = M.answer(snap, facts)
    return found ~= nil and (found.kind == ACTION.MOVE or found.after ~= nil)
end

-- Whether no mob that strikes is within a walk and a step of a striker: its steps then are its own, and nearer one
-- they are the clock's (answer, toward).
function M.none(snap, facts)
    if snap.world.x == nil or score.melee(snap, facts) == false then
        return true
    end
    local step = snap.pace.step or data.walk
    for _, entry in ipairs(threats(snap, facts)) do
        if apart(entry.mob, snap.world) <= math.max(1, math.floor(entry.mob.speed / step)) + 1 then
            return false
        end
    end
    return true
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
        if wanted[mob.oid] and mob.x ~= nil and apart(mob, snap.world) > 1 and moves(snap, mob, centers) and chases_me(snap, mob) then
            table.insert(found, mob)
        end
    end
    -- The one that gets to me first is waited for, the mob I fought first among those as near.
    table.sort(found, function(left, right)
        local near, far = apart(left, snap.world), apart(right, snap.world)
        if near ~= far then
            return near < far
        end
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
