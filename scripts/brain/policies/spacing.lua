local data   = require("brain.data.combat")
local combat = require("brain.policies.combat")
local escort = require("brain.policies.escort")
local ground = require("brain.policies.ground")
local score  = require("brain.policies.score")

local M = {}

-- The gap to a crewmate costs what being apart may lose over one action of mine: the hunting it does with the
-- crew, and its death rate alone on this floor times what its death costs. The death rate alone left no cost
-- at all on a floor where nobody dies alone, and a healer there never closed in. Inside the reach where
-- support ends the cost grows e-fold for every step the crewmate can walk while I act, so closing in matters
-- little beside it and more the farther it is: a crew kept within reach only by a hard limit let a poet heal
-- from behind a wall until its warrior walked off round it (offline profile trio rooted seed 1, 11-25s). Past
-- the reach it goes on at the slope it had there: grown e-fold per step without end, the walk round a wall to
-- a crewmate in sight outweighed healing that crewmate at 40% hp under blows (unit: a healer far from its
-- hurt crewmate). The crew hunts one plan, so my own worth prices every crewmate: a crewmate's copy has no
-- plan of its own and planning one for it on every decision made group lanes half again slower.
local scales = setmetatable({}, { __mode = "k" })

local function scale(snap, query, member)
    local known = scales[snap]
    if known == nil then
        known        = {}
        scales[snap] = known
    end
    local name = member.self.name or ""
    if known[name] == nil then
        local floor = ground.floor_at(member.world.map)
        local total = 0
        if floor ~= nil then
            local rested  = score.rested(member, ground.mode(member))
            local exposed = ground.evaluate(rested, query, floor, score.capability(rested, query), nil)
            local worth   = require("brain.policies.value").baseline(snap, query)
            total         = worth.value + (exposed.deaths or 0) * require("brain.policies.party").death(snap, query, member, worth)
        end
        known[name] = total
    end
    return known[name]
end

local function crew(snap)
    local found = {}
    for _, member in ipairs(require("brain.policies.party").members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil then
            table.insert(found, member)
        end
    end
    return found
end

-- A tile is stood on until I can step off it again: from a cast there to my next decision (measured, turn), and the
-- step off. Weighed over the cast alone (333ms), a 흉노 two tiles off, 750ms from my side, cost nothing where I stood,
-- so in the moments they had a mob within a tile, poets of seven never stepped off once, 154 and 375 times; their
-- next decision after a cast came at a median of 0.24s but past 0.8s a quarter of the time (online 20261121-021747,
-- 045404; user 11-21: a poet keeps itself out of danger at all times).
local function stay(snap)
    return math.max(combat.cast(snap), (snap.pace or {}).turn or 0) + (snap.pace.step or data.walk)
end

-- A crewmate that walks is weighed where its walk has it by the time I can step again (stay), not where it stands:
-- its place is told with its move (party.profile going), and it walks that long at its own pace. Weighed where it
-- stood, a 진선 took the tile the fewest blows reached within the crew's reach of its 검성, which kited the other way
-- with the mobs after it: it walked from (25,7) to (22,7) while the 검성 stood at (30,8) and went on east, 66 of its
-- 185 steps between heals led away from it, 40 of them to six tiles or more, and its heals fell to a third of their
-- pace with the 검성 at 4% of its bar (online 20261130-124316, 79.1-79.8s and 140-160s).
local function ahead(snap, query, member)
    local going = member.going
    if type(going) ~= "table" or going.map ~= member.world.map or going.x == nil then
        return member
    end
    local left = math.floor(stay(snap) / ((member.pace or {}).step or data.walk))
    local x, y = member.world.x, member.world.y
    local dx   = math.max(-left, math.min(left, going.x - x))
    left       = left - math.abs(dx)
    local dy   = math.max(-left, math.min(left, going.y - y))
    x, y       = x + dx, y + dy
    if (x == member.world.x and y == member.world.y) or (query.floor ~= nil and query.floor(member.world.map, x, y) ~= true) then
        return member
    end
    return setmetatable({
        self  = setmetatable({ name = (member.self.name or "") .. ">" }, { __index = member.self }),
        world = setmetatable({ x = x, y = y }, { __index = member.world }),
    }, { __index = member })
end

function M.weight(snap, steps)
    local stride = math.max(combat.cast(snap) / (snap.pace.step or data.walk), 1e-9)
    local over   = (steps - escort.reach()) / stride
    return over <= 0 and math.exp(over) or 1 + over
end
-- With several crewmates I stand where the sum is least, which is between them and nearer the one that
-- loses most alone; my own loss counts toward the nearest one, who would come to me first. The first tile
-- is where I stand: a crewmate I can reach from there and not from another tile makes that tile endless,
-- and one I cannot reach from there counts nowhere. Counted as no cost, a wall tile no crewmate reaches
-- looked like the best spot of all.
function M.costs(snap, query, tiles)
    local members = crew(snap)
    if #members == 0 or ground.floor_at(snap.world.map) == nil then
        return nil
    end
    local horizon = stay(snap) / 1000
    local own     = scale(snap, query, snap)
    local fields  = {}
    local sizes   = {}
    for index, member in ipairs(members) do
        fields[index] = escort.steps(snap, query, ahead(snap, query, member), tiles)
        sizes[index]  = scale(snap, query, member)
    end
    local result = {}
    local far    = {}
    for tile = 1, #tiles do
        local total   = 0
        local nearest = nil
        local walk    = 0
        for index = 1, #members do
            local steps = fields[index][tile]
            if steps ~= false then
                local weight = M.weight(snap, steps)
                total        = total + sizes[index] * weight
                nearest      = math.min(nearest or weight, weight)
                walk         = math.max(walk, steps)
            elseif fields[index][1] ~= false then
                total = math.huge
            end
        end
        result[tile] = total == math.huge and math.huge or (total + own * (nearest or 0)) * horizon
        far[tile]    = total == math.huge and math.huge or walk
    end
    return result, far
end

local OFFSETS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

local function stuck(snap, query, mob, target, tile, taken)
    local gap = math.abs(mob.x - target.x) + math.abs(mob.y - target.y)
    if gap <= 1 then
        return false
    end
    for _, offset in ipairs(OFFSETS) do
        local x, y = mob.x + offset[1], mob.y + offset[2]
        if math.abs(x - target.x) + math.abs(y - target.y) < gap and taken[x .. "," .. y] == nil and (x ~= tile.x or y ~= tile.y) and (query.floor == nil or query.floor(snap.world.map, x, y)) then
            return false
        end
    end
    return true
end

-- Whether a mob comes for whoever stands at a tile: one that comes for me there (party.chaser), or one beside it that
-- comes for a crewmate it cannot step toward and strikes whoever stands beside it, as the server's mobs do
-- (aggressive_ai). The tiles taken are those a mob cannot step on.
function M.comes(snap, query, mob, tile, taken)
    local chaser = require("brain.policies.party").chaser(snap, mob, tile)
    if chaser == nil then
        return false
    elseif chaser.name == snap.self.name then
        return true
    else
        return math.abs(mob.x - tile.x) + math.abs(mob.y - tile.y) == 1 and stuck(snap, query, mob, chaser.world, tile, taken)
    end
end

-- A bot that keeps off the mobs, healing or striking from afar, has every mob that seeks and strikes beside its tile
-- on it, whomever the mob comes for: the one it comes for steps off or is blocked and the mob strikes whoever stands
-- beside it (aggressive_ai); one that only strikes back strikes only the one it is on. Counted only for the mobs that came for it there, a 진선 took a tile beside two 흉노평민 on its
-- 귀검, charged on the way to 84,784 hp as its 귀검 stepped off, fled at DOOMED and took its crew off the floor, and
-- neither its step off, its 금강불체 nor its 귀검's draw ever counted them (offline profile wppp seed 0, 245.6-245.9s,
-- run 20261122-072527; user 11-22: a poet keeps its distance, guards where it cannot, and never dies).
function M.besets(snap, query, mob, tile, taken)
    if mob.x ~= nil and mob.attack ~= "RETALIATE" and combat.hits(mob) and math.abs(mob.x - tile.x) + math.abs(mob.y - tile.y) == 1 and score.melee(snap, query) == false then
        return true
    end
    return M.comes(snap, query, mob, tile, taken)
end

-- A tile costs the blows I take there over one action of mine, priced by what my hp costs to win back: a mob that
-- comes for me strikes once it has walked to my side, and one beside the tile that comes for a crewmate it cannot
-- step toward strikes whoever stands beside it, as the server's mobs do (aggressive_ai). The walk there costs the
-- blows of the steps beside a mob that comes for me. With the tiles beside a striking mob only left out, a poet
-- the skeleton beside it had come for healed and swung where it stood (user 11-12: poets and mages keep off the
-- mobs and keep the crew's order).
local function blows(snap, query, tiles, routes, taken, price, horizon)
    local party    = require("brain.policies.party")
    local step     = snap.pace.step or data.walk
    local strikers = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
            table.insert(strikers,
                { mob = mob, rate = combat.blow(snap, mob) / mob.speed, now = party.chaser(snap, mob, snap.world) })
        end
    end
    local result = {}
    if #strikers == 0 then
        for index = 1, #tiles do
            result[index] = 0
        end
        return result
    end
    for index, tile in ipairs(tiles) do
        local damage = 0
        for _, striker in ipairs(strikers) do
            local mob = striker.mob
            local gap = math.abs(mob.x - tile.x) + math.abs(mob.y - tile.y)
            if M.besets(snap, query, mob, tile, taken) then
                damage = damage + striker.rate * math.max(0, horizon - math.max(0, gap - 1) * mob.speed)
            end
            if striker.now ~= nil and striker.now.name == snap.self.name then
                for _, at in ipairs(routes ~= nil and routes[index] or {}) do
                    if math.abs(mob.x - at.x) + math.abs(mob.y - at.y) == 1 then
                        damage = damage + striker.rate * step
                    end
                end
            end
        end
        result[index] = damage * price
    end
    return result
end

local function beside(snap)
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
            return true
        end
    end
    return false
end

local function nothing(count)
    local result = {}
    for index = 1, count do
        result[index] = 0
    end
    return result
end

-- A crewmate on another floor is past every tile of mine, and the walk to it is the rally's. With the blows alone
-- left to weigh, a poet two tiles from the stairs its rogue had crossed stepped back off the skeleton on it after
-- every blow and took that step again with the rally, 15s on the spot (offline profile 50+65 form seed 1, 629-644s,
-- run 20:51). A crewmate fallen on my floor holds the crew there for its raise (raise.abandoned), so no rally walks me
-- off meanwhile: weighed as parted, the 진선 by the corpse of their 검황, one of their crew on the floor before, had
-- their step off gated out 269 times while the 흉노 coming for them stood beside the corpse, and the 검황 lay unraised
-- for 35s (offline staged scenes profile wppp seed 6 and wrpp seed 7, run 20261126-164259).
local function parted(snap)
    for _, member in ipairs(require("brain.policies.party").members(snap)) do
        if member.self.ghost and member.world.map == snap.world.map then
            return false
        end
    end
    for _, member in ipairs(require("brain.policies.party").members(snap)) do
        local map = member.world.map
        if member.self.ghost == false and map ~= snap.world.map and ground.floor_at(map) ~= nil then
            return true
        end
    end
    return false
end

-- On the tile my vanguard stands on I landed after it, and I take no place until it has stepped off: every free tile
-- beside us is a way off the landing it has yet to take, and it goes in first (user 11-14). Placed ahead of it, a 진선
-- that landed on its 검황's tile on 1,17 of 부여비밀세작의집2 took 1,16, the one free tile beside them, in the gap after a
-- cast, and the 검황's walks stopped at it 24 times in 38s (online 20261124-143159, 14:35:42-14:36:21).
local function stacked(snap, query)
    local lead = require("brain.policies.party").vanguard(snap, query)
    return lead ~= nil and lead.self.ghost == false and lead.world.map == snap.world.map and lead.world.x == snap.world.x and lead.world.y == snap.world.y
end

local function walled(snap, query, tile)
    if query.detour == nil or query.floor == nil then
        return false
    end
    for _, offset in ipairs(OFFSETS) do
        if query.floor(snap.world.map, tile.x + offset[1], tile.y + offset[2]) == false then
            return true
        end
    end
    return false
end

-- Where a mob that comes for me stands once it has walked to my side at a tile: its own tile if it is beside the tile
-- already, else the free tiles beside the tile nearest to it.
local function standing(snap, query, mob, tile, taken)
    if math.abs(mob.x - tile.x) + math.abs(mob.y - tile.y) == 1 then
        return { { x = mob.x, y = mob.y } }
    end
    local found, near = {}, math.huge
    for _, offset in ipairs(OFFSETS) do
        local x, y = tile.x + offset[1], tile.y + offset[2]
        if taken[x .. "," .. y] == nil and (query.floor == nil or query.floor(snap.world.map, x, y)) then
            local gap = math.abs(mob.x - x) + math.abs(mob.y - y)
            if gap < near then
                found, near = { { x = x, y = y } }, gap
            elseif gap == near then
                table.insert(found, { x = x, y = y })
            end
        end
    end
    return found
end

-- A crewmate fallen on my floor is raised once no mob stands beside its corpse (raise.worth), so a tile where a mob
-- that comes for me would stand beside that corpse holds the raise off while I stand there, at the time the fallen
-- and the crew left there go without it, as its raise is worth (user 11-26: the 도사 keeps alive by its distance
-- while the mobs about let go, and raises then). Weighed without it, a mob stood beside the corpse of their 검황 in
-- 465 of the 887 decisions its 진선 made while it lay there, most of them mobs coming for a 진선, and it was raised
-- 6-21s after it fell or not within 35s (offline staged scenes, run 20261126-164259). Counted only while a raise is to
-- come (raise.soonest): with none, there is nothing to hold off.
local function holding(snap, query, tiles, taken, horizon)
    local result = nothing(#tiles)
    local party  = require("brain.policies.party")
    local raise  = require("brain.policies.raise")
    local worth  = nil
    for _, member in ipairs(party.members(snap)) do
        local corpse = member.world
        if member.self.ghost and corpse.map == snap.world.map and corpse.x ~= nil and raise.soonest(snap, member) ~= nil then
            worth      = worth or require("brain.policies.value").baseline(snap, query)
            local cost = (party.alone(snap, member, 1, worth) + worth.value) * horizon / 1000
            for index, tile in ipairs(tiles) do
                local held = false
                for _, mob in ipairs(snap.world.mobs or {}) do
                    if held == false and mob.x ~= nil and combat.hits(mob) and M.comes(snap, query, mob, tile, taken) then
                        for _, at in ipairs(standing(snap, query, mob, tile, taken)) do
                            held = held or math.abs(at.x - corpse.x) + math.abs(at.y - corpse.y) <= 1
                        end
                    end
                end
                result[index] = result[index] + (held and cost or 0)
            end
        end
    end
    return result
end

local places = setmetatable({}, { __mode = "k" })

-- The best tile within the steps I can walk now, off tiles taken by others; its gain is the cost it saves
-- against standing still, the crew's gaps and the blows there together. While every crewmate stays within the reach
-- the crew's order holds (escort.reach), the tile with the fewest blows comes first and the nearer one next. Weighed
-- as one sum there, a tile farther from a crewmate cost 70-150 more and a mob's blow 15-190, as its own heal makes a
-- poet's hp cheap: with a free tile beside it a poet stayed under the mob on it 80 times in 88 (offline 25 teams,
-- run 19:16; user 11-12: poets and mages keep off the mobs within the crew's order). Past that reach the sum
-- decides, as getting back comes before the blows. With no crew on the floor there is no gap
-- to keep and the blows alone weigh the tile (user 11-12: a bot alone keeps off the mobs as well). Left out of the
-- choice, a bot alone cast where the mob beside it struck: mages alone took 115,006 hp for 1,082 kills over six
-- 15-minute seeds (offline MA and profile mage60, run 20:18).
function M.place(snap, query, budget, accept)
    places[snap] = places[snap] or {}
    if accept == nil and places[snap][budget] ~= nil then
        return places[snap][budget] or nil
    end
    local found = nil
    if budget > 0 and snap.world.x ~= nil and parted(snap) == false and stacked(snap, query) == false then
        local taken = {}
        for _, tile in ipairs(snap.world.occupied or {}) do
            taken[tile.x .. "," .. tile.y] = true
        end
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.x ~= nil then
                taken[mob.x .. "," .. mob.y] = true
            end
        end
        -- The tile a crewmate's walk stopped at is on its way and no place of mine: the tile south of their warrior,
        -- its only way to the stairs of 흉가 92, was the best place beside it for its rogue and its poet, and one of
        -- them was back on it at each of the warrior's tries for 400s (offline profile trio rooted seed 6, 320-740s,
        -- run 22:38, walker held to the judged way). The tile a crewmate walks to is no place of mine either: while a
        -- poet had stepped off 2,12 in a one-tile corridor of 흑령굴, its warrior and its mage both took that tile as
        -- their place, the poet came back to it, and the three blocked one another for five minutes (online 004028,
        -- 00:43:20). Nor is a tile a crewmate's plan still has to walk through: a rogue that had stepped aside from
        -- 15,9 for its poet took it again as its place beside the vanguard before the poet stepped on, and the plan
        -- was dropped and made again twice in 20s (online 020937, 02:13:13-02:13:34).
        local members = crew(snap)
        local mates   = {}
        for _, member in ipairs(members) do
            taken[member.world.x .. "," .. member.world.y] = true
            mates[member.world.x .. "," .. member.world.y] = true
            if member.blocker ~= nil then
                taken[member.blocker.x .. "," .. member.blocker.y] = true
            end
            if type(member.going) == "table" and member.going.map == snap.world.map and member.going.x ~= nil then
                taken[member.going.x .. "," .. member.going.y] = true
            end
            local planned = query.directed ~= nil and query.directed(member.self.name) or nil
            if type(planned) == "table" and planned.map == snap.world.map then
                for index = (planned.done or 1) + 1, #(planned.steps or {}) do
                    local step = planned.steps[index]
                    taken[step.x .. "," .. step.y] = true
                end
            end
        end
        -- A bot whose strongest blow is struck from a mob's side gives that blow up by stepping off: weighed with the
        -- crew's gaps alone, a warrior whose poet stood six tiles off stepped off the skeleton it fought, as a step
        -- nearer was worth 80 times its swing (unit: a mob beside me keeps a striker), and held beside every mob a poet
        -- healed where the skeleton beside it struck it (user 11-12: poets and mages keep off the mobs). Beside the mob
        -- it fights, the step spares the blows of the steps the mob takes after it, a mob acting once a speed, and gives
        -- up the swing family until the mob is back (user 11-19: one step off at once trades the swings for the blows,
        -- worth it when the blows cost more than the swings, as they do once heals fall short or the hp is a strike's
        -- fuel). The crew's gap only bounds that step, never pays for it, so the old step toward the poet stays out.
        -- Away from its fight it takes no tile for the blows: the mob it steps from follows before it ever struck, and
        -- weighed so, warriors and rogues alone stepped back from the mobs their 백열장 had called and killed 38,428 for
        -- 40,736 (offline 120 solos, runs 21:06 and 19:16).
        local melee = score.melee(snap, query)
        local ways  = {}
        for _, member in ipairs(melee == false and members or {}) do
            -- A striker is pressed by a mob that is beside it within its next act and the walk the striker takes off
            -- it, not only by one beside it now: between two walks of a kite no mob is beside it, and told by the
            -- mob beside it alone a 진선 stepped beside its kiting 검성 in such a gap, to (19,15) south of it at
            -- (19,14) by a wall, and one 흉노 east of it held it there for 96 blows (offline floor-entry scene, profile
            -- w4pp seed 1116, 26.4-27.3s).
            local pressed = false
            for _, mob in ipairs(score.melee(member, query) and snap.world.mobs or {}) do
                local near = mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 and
                    math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) <= math.floor(mob.speed / (snap.pace.step or data.walk)) + 1
                local chaser = near and require("brain.policies.party").chaser(snap, mob, snap.world) or nil
                pressed = pressed or (chaser ~= nil and chaser.name == member.self.name)
            end
            -- The tiles a pressed striker walks to off its mobs before they act again are no place of mine either
            -- (user 12-01: a striker kites and is never shut in): standing two tiles behind their 검성, two 진선 were
            -- the ends of its walks west and it stepped between the two tiles left it until three 흉노 shut it in
            -- (offline floor-entry scene, profile w4pp seed 6, 28.2-28.9s).
            -- Under a mob myself I keep only off the striker's sides: the step off my own mob comes first, and kept
            -- off every tile two strikers walk to, a 진선 with its bar emptied stood under the 흉노 beside it (unit:
            -- a poet with its bar emptied steps off).
            local beset = false
            for _, mob in ipairs(snap.world.mobs or {}) do
                beset = beset or (mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1)
            end
            local walk = 0
            for _, mob in ipairs(pressed and beset == false and snap.world.mobs or {}) do
                if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
                    walk = math.max(walk, math.floor(mob.speed / (snap.pace.step or data.walk)) - 1)
                end
            end
            for dx = -walk, walk do
                for dy = -(walk - math.abs(dx)), walk - math.abs(dx) do
                    if dx ~= 0 or dy ~= 0 then
                        ways[(member.world.x + dx) .. "," .. (member.world.y + dy)] = true
                    end
                end
            end
            for _, side in ipairs(pressed and OFFSETS or {}) do
                ways[(member.world.x + side[1]) .. "," .. (member.world.y + side[2])] = true
            end
        end
        local barring = ways[snap.world.x .. "," .. snap.world.y] == true
        for key in pairs(ways) do
            taken[key] = true
        end
        local fought = nil
        local memory = snap.record.memory.battle
        for _, mob in ipairs(melee and snap.world.mobs or {}) do
            if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 and (fought == nil or (memory ~= nil and memory.oid == mob.oid)) then
                fought = mob
            end
        end
        -- Only a mob that comes for me walks after me, so a mob I fight that comes for a crewmate is fought where it
        -- stands, as one away from my fight is: weighed as if it followed, a 검황 stepped off the 흉노 on its 귀검 and
        -- walked back to it under the one on itself, out and back every 0.25-0.5s, 42 of its 101 steps off in five
        -- minutes (offline profile wrpp seed 1, 76.9-79.8s, run 20261120-184458).
        local chaser = fought ~= nil and require("brain.policies.party").chaser(snap, fought, snap.world) or nil
        if chaser ~= nil and chaser.name ~= snap.self.name then
            fought = nil
        end
        -- Beside the mob I fight, a step lasts while the mob walks after me, so the steps I take before it acts again are
        -- within one step off (user 11-19: kite so as never to be shut in, more than one tile at a time if need be).
        local step   = snap.pace.step or data.walk
        local extent = fought ~= nil and math.max(budget, math.floor((fought.speed or 0) / step)) or budget
        -- A tile that warps leaves the floor: a poet closing in on its rogue by the stairs of 흉가 93 stepped on
        -- the warp to 92, and the rally sent it back, five times in 10s (online team, 19:53).
        local tiles  = { { x = snap.world.x, y = snap.world.y } }
        for dx = -extent, extent do
            for dy = -(extent - math.abs(dx)), extent - math.abs(dx) do
                local x, y = snap.world.x + dx, snap.world.y + dy
                if (dx ~= 0 or dy ~= 0) and x >= 0 and y >= 0 and taken[x .. "," .. y] == nil and (query.floor == nil or query.floor(snap.world.map, x, y)) and (query.warp == nil or query.warp(snap.world.map, x, y) == false) and (accept == nil or accept(x, y)) then
                    table.insert(tiles, { x = x, y = y })
                end
            end
        end
        local costs, far = nil, nil
        if melee == false or beside(snap) == false or fought ~= nil then
            costs, far = M.costs(snap, query, tiles)
        end
        if costs ~= nil or melee == false or fought ~= nil then
            costs         = costs or nothing(#tiles)
            local value   = require("brain.policies.value")
            local price   = value.vigor(snap, query, value.baseline(snap, query), value.spend(snap, query, nil))
            -- Beside the mob I fight a step off pays over one action of that mob, as the fight after the blow weighs it
            -- (combat.outcome): the mob spends the action walking after me, so its blows and those of every mob my
            -- steps outpace are spared for the whole action, and the swings are given up only for the walk (user 11-19:
            -- strike, step off, strike again as it comes back). Weighed over one cast of mine, the swings of the cast
            -- outweighed a third of a 칼든해골's blow, and a warrior at a third of its hp swung under two of them while
            -- its poet had no mana (brain unit test, once hp was no longer sold).
            local horizon = (fought ~= nil and (fought.speed or 0) > step) and fought.speed or stay(snap)
            local forgone = 0
            local kill    = math.huge
            -- The hp a blow spared stays only while the heals have room for it: with my bar full and the heals coming
            -- past it, it was hp they would have brought back. Below that, for a strike made of hp, it is the damage
            -- the strike makes of it. A point of damage on the mob I fight is worth the time it takes off the kill, so
            -- the swings given up and the fuel kept are priced by the time my hunt is worth.
            -- The hp that comes back by itself is waited for only once I stop for hp, under what I do asks of me
            -- (rest.asked), so of the blows a step spares that share costs its wait as far as they take me under it; the
            -- share my crew's heals bring back costs them their casts at any hp. Priced whole, a bot of 100 hp with no
            -- heal stepped off a 다람쥐 at its full bar, the step worth 114 against 26 for the blow (brain state case 6;
            -- user 11-23: step off as the hp runs short, not always).
            if fought ~= nil then
                local battle      = require("brain.policies.battle")
                local sided, fuel = battle.sided(snap, query, fought)
                local plan        = battle.choose(snap, query, fought, true)
                local left        = (fought.hp or 0) * (fought.ratio or 1)
                kill              = plan ~= nil and plan.plan ~= nil and plan.plan.time or math.huge
                local each        = left > 0 and kill < math.huge and value.baseline(snap, query).value * kill / 1000 / left or 0
                local recovery    = require("brain.policies.recovery")
                local blows       = combat.pressure(snap, snap, horizon)
                local inflow      = escort.ready(escort.present(snap, query), horizon) + recovery.rates(snap).hp * horizon / 1000
                -- The hp my crew's heals would bring back is priced as well, at what those heals cost (value.vigor),
                -- however much room they have: counted free while they covered the blows and my bar, no tile was
                -- worth the swings a step gave up in 171 of 183 decisions of a 검성 with two or three 흉노 beside it and
                -- two 진선 healing it, 16 to 20 of the 24 tiles about it with fewer mobs coming, and it took 166 blows
                -- and 3.6M in 120s where it stood (offline floor-entry scene, profile w4pp seed 6; user 11-30: kiting,
                -- I am hardly struck, and the heals it takes are not free).
                local natural     = recovery.natural(snap)
                local healed      = escort.healing(snap, query)
                local own         = natural + healed > 0 and natural / (natural + healed) or 0
                local under       = math.max(0,
                    require("brain.tasks.rest").asked(snap, query) - (snap.self.hp + inflow - blows))
                local short       = blows > 0 and math.min(1, under / blows) or 1
                price             = math.max(price * (1 - own * (1 - short)), fuel * each)
                forgone           = sided * each * step / 1000
            end
            local goals = {}
            for _, tile in ipairs(tiles) do
                table.insert(goals, { x = tile.x, y = tile.y, range = 0 })
            end
            -- A tile past a mob is no place for a bot that cannot jump it: counted by the bare walk, a 검황 shut in at
            -- 21,25 of 흉노족5- took the tile past the 흉노평민 north of it as two steps off, swung at it as the walk's
            -- blocker 30 times in 28s and turned its back on the 흉노전사 south of it at every blow (online
            -- 20261128-051626, 05:22:10-38; user 11-28: with no 비영승보 there is nowhere to go).
            local walks, routes = nil, nil
            if query.steps ~= nil then
                walks, routes = query.steps(snap.world.map, snap.world.x, snap.world.y, goals, true,
                    require("brain.policies.battle").ambush(snap) == nil)
            else
                walks = escort.steps(snap, query, snap, tiles)
            end
            local struck = (melee and fought == nil) and nothing(#tiles) or blows(snap, query, tiles, routes, taken, price, horizon)
            local lost   = nothing(#tiles)
            for index = 2, #tiles do
                if fought ~= nil and math.abs(fought.x - tiles[index].x) + math.abs(fought.y - tiles[index].y) ~= 1 then
                    lost[index] = forgone * (type(walks[index]) == "number" and walks[index] or 1)
                end
            end
            -- Where the steps off the mob run out the blows of the mobs that come for me land till the fight is over, so
            -- a tile is worth the room its steps keep (combat.room), and standing keeps the room of my freest side tile
            -- (combat.kiting): weighed by the next blow alone, a 검황 stepped tile by tile into a pocket of six 흉노 and
            -- fled from it at 41% of its hp (offline profile trio3 seed 2, 143s, run 20261119-111305).
            local trap = nothing(#tiles)
            if fought ~= nil and kill < math.huge and price > 0 then
                local party  = require("brain.policies.party")
                local coming = 0
                for _, mob in ipairs(snap.world.mobs or {}) do
                    if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
                        local chaser = party.chaser(snap, mob, snap.world)
                        coming       = coming + ((chaser ~= nil and chaser.name == snap.self.name) and combat.blow(snap, mob) / mob.speed or 0)
                    end
                end
                for index, tile in ipairs(tiles) do
                    local span  = index == 1 and combat.kiting(snap, query, fought) or combat.room(snap, query, tile) * fought.speed
                    trap[index] = coming * math.max(0, kill - span) * price
                end
            end
            -- A bot that refills its bar with 공력증강 pays for a tile in the mobs' reach in the charge it cannot cast
            -- there, as the charge costs the hp a blow then ends (recovery.strain): its hp is cheap only out of reach. The
            -- emptier the bar the sooner that charge is cast. Priced by the hp the blows take, which a 진선's own heal
            -- wins back for next to nothing, a 흉노 beside it spared 263,463 by a step that cost 1,170,748 of hunting, and
            -- the poet charged there instead (online 20261121-045404, 04:58:16; user 11-21: a poet keeps out of danger,
            -- priced by the risk of its charge where it stands).
            local risk   = nothing(#tiles)
            local charge = combat.buffs(snap).charge
            local top    = snap.self.max_mp or 0
            local need   = (charge ~= nil and top > 0) and math.max(0, 1 - (snap.self.mp or 0) / top) or 0
            if need > 0 then
                local recovery = require("brain.policies.recovery")
                local death    = require("brain.policies.party").death(snap, query, snap, value.baseline(snap, query))
                for index, tile in ipairs(tiles) do
                    local world = setmetatable({ x = tile.x, y = tile.y }, { __index = snap.world })
                    local view  = setmetatable({ world = world }, { __index = snap })
                    risk[index] = need * recovery.strain(view, query) * death
                end
            end
            -- An aura of mine reaches a striker from the tiles within its radius of it, so a tile outside is charged
            -- what the aura adds to the hunt for the time I stand there and the steps back into it (aid.reaching).
            -- Charged for the steps back alone, a quarter of a second a tile, three 진선 were within the three tiles of
            -- their 검성 for 50 to 69% of the time their 파력무참 was on, as before, and of the 192s they were outside
            -- they stepped for 76s and came nearer for 62s (online 20261130-020240).
            local shed = nothing(#tiles)
            for _, reach in ipairs(melee == false and require("brain.tasks.aid").reaching(snap, query) or {}) do
                for index, tile in ipairs(tiles) do
                    local out   = math.max(0, math.abs(tile.x - reach.world.x) - reach.radius, math.abs(tile.y - reach.world.y) - reach.radius)
                    shed[index] = shed[index] + reach.rate * (out > 0 and horizon + out * step or 0) / 1000
                end
            end
            local hold        = holding(snap, query, tiles, taken, horizon)
            -- One that follows a striker keeps nearer it than the crew's reach by what the striker walks in a mob's
            -- act, so the striker's next walk off the mobs is still in its sight (user 12-01: kiting never takes the
            -- striker out of its healers' reach, and the healers follow it): held to the reach alone, two 진선 stood
            -- at (25,18) and (26,19) for a minute while their 검성 kited inside their sight, and at its edge the 검성
            -- had no tile left to step to and was shut in (offline floor-entry scene, profile w4pp seeds 7 and 8).
            -- Under a mob myself the reach is the crew's own: the step off my mob comes before the following, and held
            -- nearer, a 진선 with its bar emptied four tiles from its 검황 had no tile to step to off the 흉노 beside it
            -- (unit: a poet with its bar emptied steps off).
            local lead, under = 0, false
            for _, mob in ipairs(melee == false and snap.world.mobs or {}) do
                if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 then
                    lead  = math.max(lead, math.floor(mob.speed / step))
                    under = under or math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1
                end
            end
            local reach = math.max(1, escort.reach() - (under and 0 or lead))
            local kept  = far == nil or far[1] <= reach
            local order = function(index)
                return far == nil or far[index] <= reach
            end
            -- A striker in its fight is the one the crew comes to, so its step keeps it in the sight of those that do
            -- not come: the other strikers, each in a fight of its own, and a crewmate that cannot walk (pinned, 차폐,
            -- walled in). Sight is where the heals reach from. Held to the walk the crew's order counts for those that
            -- follow, a 검성 with a mob between it and its 진선 counted the walk to them past seven, took no step off,
            -- and stood while the 흉노 filled its four sides: 29 of the 33 scenes it weighed a step in and took none,
            -- before 18 of its deaths, with tiles of 46 to 139 free ones behind them a step away (replay of the online
            -- runs 20261128-234648 to 20261129-075652; user 11-29: strikers are free of the crew's reach and the
            -- others follow, but strikers must not part from one another and a striker must not leave a healer that
            -- cannot follow).
            if fought ~= nil then
                local tied = {}
                for _, member in ipairs(members) do
                    if member.pinned == true or member.walled == true or score.melee(member, query) then
                        table.insert(tied, member.world)
                    end
                end
                local function unseen(tile, at)
                    return math.max(0, math.abs(tile.x - at.x) - data.sight.x) + math.max(0, math.abs(tile.y - at.y) - data.sight.y)
                end
                kept  = true
                order = function(index)
                    for _, at in ipairs(tied) do
                        if unseen(tiles[index], at) > unseen(snap.world, at) then
                            return false
                        end
                    end
                    return true
                end
            end
            for index = 2, #tiles do
                local steps = type(walks[index]) == "number" and walks[index] or false
                -- A step off is walked in the gap between casts, so a tile reached only through a crewmate's tile is
                -- no step: the walk stopped at the warrior, which made way onto that very tile, and the poet ended
                -- between its warrior and the skeletons, struck for 92s (offline profile 63+65 form seed 0, 735-828s,
                -- run 20:51).
                for _, at in ipairs(routes ~= nil and routes[index] or {}) do
                    steps = steps ~= false and mates[at.x .. "," .. at.y] == nil and steps
                end
                -- A tile on a crewmate's only way to where I stand shuts it in: a rogue walked into a dead end of 흉가 91
                -- to cast across its wall, its poet stepped after it to the mouth, and for 300s the mobs that came
                -- for the rogue struck the poet while the rogue reached none (offline RO+PO seed 1, 410-720s, run
                -- 01:54). A way round, however long, leaves the crewmate its way out.
                for _, member in ipairs(members) do
                    steps = steps ~= false and (walled(snap, query, tiles[index]) == false or query.detour(snap.world.map, member.world, snap.world, tiles[index]) ~= math.huge) and
                        steps
                end
                local eased  = risk[1] - risk[index] + hold[1] - hold[index] + shed[1] - shed[index]
                local spared = struck[1] - struck[index] - lost[index] + trap[1] - trap[index] + eased
                local closer = fought == nil and costs[1] - costs[index] or 0
                local gain   = fought == nil and costs[1] + struck[1] - costs[index] - struck[index] + eased or spared
                local ahead  = false
                local wide   = fought ~= nil and combat.room(snap, query, tiles[index]) or 0
                if steps ~= false and steps <= extent and kept then
                    ahead = order(index) and (barring or spared > 0 or (spared == 0 and closer > 0)) and
                        (found == nil or wide > found.wide or (wide == found.wide and (spared > found.spared or (spared == found.spared and closer > found.closer))))
                    -- Within the reach the crew's order holds wherever I stand, so the step is worth what it spares and
                    -- any gap it closes, never charged for the gap it opens: summed with that gap, a tile one step
                    -- farther from the warrior cost 1,360-3,082 against 135-747 of blows spared, and the poet swung
                    -- where it stood in 40 of the 46 moments a better tile was there (online team, run 03:11, rebuilt).
                    gain  = spared + math.max(closer, 0)
                elseif steps ~= false and steps <= extent then
                    ahead = (barring or gain > 0) and (found == nil or gain > found.gain)
                end
                if ahead then
                    found = {
                        x = tiles[index].x,
                        y = tiles[index].y,
                        steps = steps,
                        gain = gain,
                        wide = wide,
                        spared = spared,
                        closer = closer,
                        engaged = fought ~= nil,
                        forgone = forgone,
                    }
                end
            end
        end
    end
    if accept == nil then
        places[snap][budget] = found or false
    end
    return found
end

return M
