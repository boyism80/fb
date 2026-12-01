local data     = require("brain.data.combat")
local magic    = require("brain.data.spells")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local sweep    = require("brain.policies.sweep")
local value    = require("brain.policies.value")

local M = {}

local SIDES = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

local function cover(snap)
    for _, learned in ipairs(snap.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "BUFF" and spell.trigger == "COVER" then
            return learned, spell
        end
    end
    return nil, nil
end

function M.cast(snap)
    local learned, spell = cover(snap)
    if learned == nil or combat.can_cast(snap) == false or (snap.self.mp or 0) < (spell.mp or 0) or combat.covered(snap) > 0 then
        return nil
    end
    return { kind = ACTION.CAST, slot = learned.slot, key = learned.name }
end

function M.off_way(snap)
    if snap.world.x == nil then
        return true
    end
    for _, member in ipairs(party.members(snap)) do
        if member.blocker ~= nil and member.world.map == snap.world.map and member.blocker.x == snap.world.x and member.blocker.y == snap.world.y then
            return false
        end
    end
    return true
end

-- A mob on my own tile lands no blow on me, as the server's mobs strike the tile beside them and walk at no one on
-- their own, and 차폐 shuts it in there, where no crewmate strikes it (battle.target). Cast there, a 도사 landed on
-- a 거미랑 on 사마귀굴 416 cast it on that tile and again as it ran out, and its 전사 and 도적 stood by it for the
-- rest of the run (offline profile trio seed 13, 342.8s and 363.9s, run 20261126-034004).
function M.alone(snap)
    if snap.world.x == nil then
        return true
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x == snap.world.x and mob.y == snap.world.y then
            return false
        end
    end
    return true
end

-- 차폐 is for one that stays where it stands, and a crewmate that gathers mobs for its area cast is followed (user
-- 11-30: the healers go with it, healing and cursing on the move). Cast as the crew stepped onto the floor, two 진선
-- were rooted from 1.2s and 3.7s, each told the other it could not move, both waited beside one another, and their
-- 검성 walked seven tiles off with no tile left in their sight (offline floor-entry scene, profile w4pp seed 6).
function M.staying(snap)
    return sweep.posted(snap) == nil
end

-- 차폐 shuts the mobs out of my tile and the four beside it for its 21s, shuts in those already on them, and roots me
-- for all of it (spell 4005; mob cover_blocks_move, move handler): the mobs that come for me land no blow, the ones
-- beside me land theirs, and neither I nor the crew that stays by a rooted crewmate walks on until it is over (user
-- 11-25: weighed against keeping my distance and 금강불체, cast where the fight stays here and is dangerous, never
-- where it leaves the crew waiting or me behind).
-- The fight that stays where I stand is the mobs beside me and those coming for me, ended one after another at the
-- pace the crew ends a mob and rests from it on this floor, its walks left out (plan floor tempo).
-- It is worth the blows of the mobs coming for me that keeping my distance does not shed, each from when it would be
-- beside me with no room left to step off it (combat.kiting) until the crew would have ended it, with the death those
-- that get that far risk (recovery.peril with and without them).
-- It costs its mana and cast; the blows of the mobs beside me until they are ended and the death they risk, as shut
-- in with me they are drawn off by no crewmate and stepped off by me no more; and the hunt of every one of us for the
-- time it lasts past that fight. Standing where a crewmate's walk is stopped at me (party blocker) I do not cast it.
-- Charged for the mobs beside me only where a step would have taken me off them, a 진인 with a 흉노평민 and a
-- 흉노전사 beside it and no tile to step to cast it, its 검황 cast 유인 six times in 11s at mobs that could not leave,
-- and fled at 6% of its hp 14s on (offline profile wppp seed 6, 219.5-233.8s, run 20261125-065641).
-- With the fight taken to last while any mob was in sight, at the floor's pace with its walks, and every mob coming
-- for me counted as striking me to the end of it, 도사 cast it 180 times in nine teams of three 8-minute seeds, 177 of
-- them with no mob beside them, their crews stood by them, and a warrior of 63 with its rogue and 도사 ended 168
-- mobs for 646 (offline runs 20261125-041924 and 20261125-054627). With the death they risk still counted for every
-- mob coming, a 도사 of 65 beside a warrior that ends a mob in 1.2s cast it 15 times as before, and they ended 266
-- mobs for 307 (offline WA+PO, run 20261125-062505). With their blows counted though I step off them, that 도사 cast
-- it every 21 to 27s among the 흑령 of an open floor where it had taken no blow without it, and its warrior ended 91
-- mobs for 112 (offline WA+PO seed 6, 344-480s, runs 20261125-041924 and 20261125-063852).
function M.worth(snap, query)
    local learned, spell = cover(snap)
    if learned == nil or snap.world.x == nil then
        return nil
    end
    local battle  = require("brain.policies.battle")
    local spacing = require("brain.policies.spacing")
    local plan    = party.plan(snap, query)
    local pace    = 0
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        if floor.map == snap.world.map then
            pace = floor.tempo or 0
        end
    end
    local open    = (spell.buff_time or 0) * 1000
    local each    = pace > 0 and 1000 / pace or 0
    local ended   = function(count)
        return pace > 0 and math.min(open, count * each) or open
    end
    local kept    = 0
    local held    = 0
    local here    = 0
    local staying = {}
    local coming  = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 and spacing.besets(snap, query, mob, snap.world, {}) then
            -- The mobs beside me strike me for the whole of it: shut in with me they are stepped off no more, and the
            -- crew that ends them at the floor's pace is not a thing to count on. Counted until the crew would have
            -- ended them, three 진인 of a 검황 cast it again every 21s ahead of the 흉노 coming for them, one of them
            -- under it for its last 60 decisions with two 흉노 beside it whose hp stood still for over 30s; it fled at
            -- DOOMED, and the crew fled in each of three seeds and ended 49 mobs for 88 (offline profile wppp seeds 6-8,
            -- 326-349s, run 20261126-110110 against 20261126-102459; user 11-26: not cast with mobs beside me already).
            local _, high = combat.spread(snap, mob)
            here          = here + 1
            held          = held + high * open / mob.speed
        end
    end
    local comers = {}
    local goals  = {}
    for _, arrival in ipairs(battle.arrivals(snap, true)) do
        local mob = arrival.mob
        if (mob.speed or 0) > 0 and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) > 1 then
            local mine   = spacing.comes(snap, query, mob, snap.world, {})
            local chaser = mine == false and party.chaser(snap, mob, snap.world) or nil
            if mine or chaser ~= nil then
                table.insert(comers,
                    { mob = mob, at = arrival.at, mine = mine, chased = chaser ~= nil and chaser.name or nil })
                table.insert(goals, { x = mob.x, y = mob.y, range = 1 })
            end
        end
    end
    -- A mob that comes for me is beside me by its walk, not by the tiles between us, and one with no way to me never
    -- is. With every mob in sight that would come for any of us counted by the tiles between, a 도사 on 24,7 of
    -- 사마귀굴 414 cast 차폐 six times on end, every 21s, at 17 mobs six to nine tiles off behind the walls west of it,
    -- 45 to 60 steps by the way round, its 전사 and 도적 standing by it (offline profile trio seed 6, 245-351s, run
    -- 20261126-100424; user 11-26: only the mobs that come for me count).
    local walks = #goals > 0 and query.steps ~= nil and query.steps(snap.world.map, snap.world.x, snap.world.y, goals, nil, true) or {}
    for index, comer in ipairs(comers) do
        local walk = walks[index]
        comer.at   = walk == false and math.huge or math.max(comer.at, (walk or 0) * comer.mob.speed)
    end
    table.sort(comers, function(left, right)
        return left.at < right.at
    end)
    local blows = {}
    for _, comer in ipairs(comers) do
        local mob = comer.mob
        if comer.at < open and comer.mine then
            local _, high   = combat.spread(snap, mob)
            local reach     = comer.at + combat.kiting(snap, query, mob)
            here            = here + 1
            kept            = kept + high * math.max(0, ended(here) - reach) / mob.speed
            coming[mob.oid] = ended(here) > reach and "strikes" or "ended"
            table.insert(blows, high * math.max(0, ended(here) - comer.at) / mob.speed)
        end
    end
    -- Ahead of the blows it is cast for what those mobs, as many as I have free sides, would deal from when they stand
    -- beside me until the crew ends them, whatever of it my mana would heal off: a blow not taken is never worse than
    -- one healed (user 11-26: where the mobs that come for me threaten me and the fight lasts the 21s or more it is
    -- cast whatever my mana, as fewer blows from the start cost nothing). The crew stays by me for all of it and waits
    -- out what is left of the 21s past the fight about me (below), and that wait is the price.
    local taken = {}
    for _, tile in ipairs(snap.world.occupied or {}) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil then
            taken[mob.x .. "," .. mob.y] = true
        end
    end
    for _, member in ipairs(party.members(snap)) do
        if member.world.map == snap.world.map and member.world.x ~= nil then
            taken[member.world.x .. "," .. member.world.y] = true
        end
    end
    local free = 0
    for _, side in ipairs(SIDES) do
        local x, y = snap.world.x + side[1], snap.world.y + side[2]
        if taken[x .. "," .. y] == nil and (query.floor == nil or query.floor(snap.world.map, x, y)) then
            free = free + 1
        end
    end
    table.sort(blows, function(left, right)
        return left > right
    end)
    local dealt = 0
    for index = 1, math.min(free, #blows) do
        dealt = dealt + blows[index]
    end
    kept = math.max(kept, dealt)
    if kept <= 0 then
        return -math.huge
    end
    local struck = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if coming[mob.oid] == nil then
            table.insert(staying, mob)
        end
        if coming[mob.oid] ~= "ended" then
            table.insert(struck, mob)
        end
    end
    local worth = value.baseline(snap, query)
    local mana  = value.spend(snap, query, nil)
    local point = value.vigor(snap, query, worth, mana)
    local death = party.death(snap, query, snap, worth)
    local among = function(mobs)
        return setmetatable({ world = setmetatable({ mobs = mobs }, { __index = snap.world }) }, { __index = snap })
    end
    local peril = recovery.peril(among(struck), query, snap.self.hp)
    local stays = recovery.peril(among(staying), query, snap.self.hp)
    local gain  = math.max(0, peril - stays) * death + math.min(snap.self.hp, kept) * point
    local cost  = (spell.mp or 0) * mana + combat.cast(snap) / 1000 * worth.value
    if held > 0 then
        cost = cost + stays * death + math.min(snap.self.hp, held) * point
    end
    -- The fight about me is every mob within the screen round me that comes at whoever it sees or is on one of us
    -- already, as a mob goes for a character only within its own screen (ai find_target_in_sight), ended one after
    -- another at the floor's pace with its walks left out (user 11-29: the mobs in range times the time each takes, six
    -- of 5s being 30s; the time they take to come is no part of it). Counted by the walk any mob I knew of would take
    -- within the 21s, three of the six counted stood 17 to 20 tiles off, out of the screen (online 20261128-162703,
    -- 16:28:37): the fight came to the whole 21s each time a 진선 cast it, the wait cost nothing (online
    -- 20261128-171951), and after that cast the fight there ended in 6s and its crew stood by it 15s more.
    local ranged = 0
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and combat.hits(mob) and math.abs(mob.x - snap.world.x) <= data.sight.x and math.abs(mob.y - snap.world.y) <= data.sight.y and (combat.seeks(mob) or coming[mob.oid] ~= nil or math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1) then
            ranged = ranged + 1
        end
    end
    local stay   = pace > 0 and math.min(open, ranged * each) or 0
    -- The tiles beside me are shut to the mobs, and those of them that are beside a crewmate striking at arm's length
    -- too take none of the mobs that come for it: as many of those stand beside it as it has sides left open, and the
    -- blows of the rest are spared it while the fight lasts by me. It is added to a cover worth weighing for the mobs
    -- that come for me, never its reason (user 11-26: the four tiles help the striker too, as a bonus; that the fight
    -- lasts and a blow is a great one must hold all the same). A 진선 diagonal to its 검성 with four 흉노전사 coming
    -- for the 검성 gains by them over one straight beside it, and the same with none coming for it (brain unit test).
    local score  = require("brain.policies.score")
    local spared = 0
    for _, member in ipairs(party.members(snap)) do
        if member.self.ghost == false and member.world.map == snap.world.map and member.world.x ~= nil and score.melee(member, query) then
            local sides, shut = 0, 0
            for _, side in ipairs(SIDES) do
                local x, y = member.world.x + side[1], member.world.y + side[2]
                if taken[x .. "," .. y] == nil and (x ~= snap.world.x or y ~= snap.world.y) and (query.floor == nil or query.floor(snap.world.map, x, y)) then
                    sides = sides + 1
                    shut  = shut + (math.abs(x - snap.world.x) + math.abs(y - snap.world.y) == 1 and 1 or 0)
                end
            end
            local blows = {}
            for _, comer in ipairs(comers) do
                if comer.chased == member.self.name and comer.at < stay then
                    local _, high = combat.spread(member, comer.mob)
                    table.insert(blows, high * (stay - comer.at) / comer.mob.speed)
                end
            end
            table.sort(blows, function(left, right)
                return left > right
            end)
            local shed = 0
            for index = sides - shut + 1, math.min(sides, #blows) do
                shed = shed + blows[index]
            end
            spared = spared + math.min(member.self.hp or 0, shed)
        end
    end
    return gain + spared * point - cost - (open - stay) / 1000 * worth.value * (#party.members(snap) + 1)
end

return M
