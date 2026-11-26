local magic    = require("brain.data.spells")
local combat   = require("brain.policies.combat")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local value    = require("brain.policies.value")

local M = {}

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
    if learned == nil or combat.can_cast(snap) == false or (snap.self.mp or 0) < (spell.mp or 0) or
        combat.covered(snap) > 0 then
        return nil
    end
    return { kind = ACTION.CAST, slot = learned.slot, key = learned.name }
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
    for _, member in ipairs(party.members(snap)) do
        if member.blocker ~= nil and member.world.map == snap.world.map and member.blocker.x == snap.world.x and
            member.blocker.y == snap.world.y then
            return -math.huge
        end
    end
    -- A mob on my own tile lands no blow on me, as the server's mobs strike the tile beside them and walk at no one on
    -- their own, and 차폐 shuts it in there, where no crewmate strikes it (battle.target). Cast there, a 도사 landed on
    -- a 거미랑 on 사마귀굴 416 cast it on that tile and again as it ran out, and its 전사 and 도적 stood by it for the
    -- rest of the run (offline profile trio seed 13, 342.8s and 363.9s, run 20261126-034004).
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x == snap.world.x and mob.y == snap.world.y then
            return -math.huge
        end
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
        if mob.x ~= nil and combat.hits(mob) and (mob.speed or 0) > 0 and
            math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 and
            spacing.besets(snap, query, mob, snap.world, {}) then
            local _, high = combat.spread(snap, mob)
            here          = here + 1
            held          = held + high * ended(here) / mob.speed
        end
    end
    for _, arrival in ipairs(battle.arrivals(snap, true)) do
        local mob = arrival.mob
        if (mob.speed or 0) > 0 and arrival.at < open and
            math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) > 1 and
            spacing.comes(snap, query, mob, snap.world, {}) then
            local _, high   = combat.spread(snap, mob)
            local reach     = arrival.at + combat.kiting(snap, query, mob)
            here            = here + 1
            kept            = kept + high * math.max(0, ended(here) - reach) / mob.speed
            coming[mob.oid] = ended(here) > reach and "strikes" or "ended"
        end
    end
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
    local stay = pace > 0 and math.min(open, here * each) or 0
    return gain - cost - (open - stay) / 1000 * worth.value * (#party.members(snap) + 1)
end

return M
