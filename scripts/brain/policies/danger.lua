local combat   = require("brain.policies.combat")
local data     = require("brain.data.combat")
local growth   = require("brain.data.growth")
local hunting  = require("brain.data.hunting")
local teleport = require("brain.data.teleport")
local escort   = require("brain.policies.escort")
local memo     = require("brain.policies.memo")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")
local survival = require("brain.policies.survival")

local M = {}

local perils   = {}
local revivals = {}

local function respawn(seen)
    return survival.respawn(hunting.mobs[seen.mob])
end

function M.period(seen)
    return respawn(seen)
end

function M.weight(snap, seen)
    local period = respawn(seen)
    if period <= 0 then
        return 0
    end
    return 0.5 ^ (math.max(0, snap.now - seen.at) / period)
end

function M.chance(snap, query, mob, expose)
    if expose <= 0 then
        return 0
    end
    local window = M.winnable(snap, query, mob) and math.min(expose, combat.outcome(snap, query, mob).time) or expose
    return combat.lethal(snap, mob, window, snap.self.hp)
end

function M.revival(snap, query, map)
    -- Without a map this is the trip back after dying where the bot stands: the route starts at its tile
    -- (bucketed by screen like supply trips) and is limited by its level. With a map it is the trip back
    -- after dying on that floor, as ground assessments need: their cache is keyed by the floor, so a
    -- position-based cost leaked one spot's trip into every later assessment of the floor.
    local key = map ~= nil and table.concat({ "floor", map, snap.self.nation or 0, snap.self.level or 0 }, "|") or
        table.concat({ snap.world.map, snap.self.nation or 0, snap.self.level or 0,
            (snap.world.x or 0) // data.sight.x, (snap.world.y or 0) // data.sight.y }, "|")
    if revivals[key] == nil then
        local maps  = teleport.returns[snap.self.nation] or {}
        local route = nil
        if #maps > 0 and map ~= nil then
            route = query.path({ maps = maps }, {}, {}, { map = map, x = 0, y = 0, level = snap.self.level })
        elseif #maps > 0 then
            route = query.route(maps)
        end
        revivals[key] = route ~= nil and route.cost or false
    end
    if revivals[key] == false then
        return 0
    end
    return revivals[key] * (snap.pace.step or data.walk) * 2 / 1000
end

function M.loss(snap, query, worth, away)
    local levels = growth[snap.self.class]
    local now    = levels ~= nil and levels[snap.self.level] or nil
    local after  = levels ~= nil and levels[snap.self.level + 1] or nil
    local exp    = 0
    if now ~= nil and after ~= nil then
        exp = math.min(math.max(0, (snap.self.exp or 0) - now.exp), (after.exp - now.exp) * data.penalty.exp)
    end
    local wear = 0
    for _, slot in ipairs(snap.gear or {}) do
        for _, name in ipairs(slot.names) do
            local item = query.item(name)
            wear = wear + (item ~= nil and item.price or 0) * data.penalty.durability
        end
    end
    return exp + away * worth.value + wear * worth.exchange
end

function M.combine(chances)
    local survive = 1
    for _, chance in ipairs(chances) do
        survive = survive * (1 - chance)
    end
    return 1 - survive
end

local verdicts = setmetatable({}, { __mode = "k" })
local recalls  = {}

local function team(snap, query, crew)
    if crew == false then
        return nil
    end
    return crew or escort.present(snap, query)
end

function M.fought(snap, query, mob, crew)
    local helpers       = team(snap, query, crew)
    local key           = helpers ~= nil and helpers.key or ""
    verdicts[snap]      = verdicts[snap] or {}
    verdicts[snap][key] = verdicts[snap][key] or {}
    local cached        = verdicts[snap][key]
    local slot          = mob
    if mob.id ~= nil and mob.x ~= nil then
        slot = table.concat({ mob.id, mob.ratio or 1,
            math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) }, "|")
    end
    -- The fight a decision weighed in full holds at the next while nothing it did not see has come (battle.evaluate)
    -- and my hp has moved by no more than the worst within a cast, a fight that ended farther than that from my death
    -- being won or lost as it was: weighed again at every decision, telling the mobs I cannot beat took a quarter of
    -- a decision's time (lane tap, offline run 20261121-143024).
    local battle = require("brain.policies.battle")
    local party  = require("brain.policies.party")
    local mine   = type(slot) == "string" and battle.focused(snap) and snap.self.name or nil
    local book   = mine ~= nil and recalls[mine] or nil
    if book ~= nil and (book.map ~= snap.world.map or book.mobs ~= battle.present(snap)) then
        book = nil
    end
    if cached[slot] == nil and book ~= nil then
        local known = book.known[key .. "|" .. slot]
        local worst = battle.burst(snap)
        if known ~= nil and known.now < snap.now and math.abs((snap.self.hp or 0) - known.hp) <= worst and
            math.abs(known.result.ending) > worst and party.endangered(snap, known.crew) == false then
            cached[slot] = known.result
        end
    end
    if cached[slot] == nil then
        -- A mob in sight is fought as a strike at it would weigh the fight (battle.ahead), stepping off the blows of
        -- all that cannot keep up with me: weighed without the step off, a 검황 beside its poets at 13% of its hp fled
        -- the 흉노전사 crowding it with a free tile to step to (brain unit test; user 11-19: stepping off, none of them
        -- lands a blow). The kinds a plan weighs from afar are weighed as before.
        local ahead           = mob.x ~= nil and battle.ahead(snap, query, mob) or nil
        local context, fought = escort.context(snap, query, mob, helpers, nil, recovery.rates(snap).hp, ahead)
        local result          = fought or survival.fight(snap, query, mob, context)
        if mob.oid ~= nil then
            result = survival.joined(snap, query, mob, context, result)
        end
        cached[slot] = result
        if mine ~= nil then
            if book == nil then
                book          = { map = snap.world.map, mobs = battle.present(snap), known = {} }
                recalls[mine] = book
            end
            book.known[key .. "|" .. slot] = {
                now = snap.now,
                hp = snap.self.hp or 0,
                crew = party.floors(snap, query),
                result = result
            }
        end
    end
    return cached[slot]
end

function M.forget()
    for name in pairs(recalls) do
        recalls[name] = nil
    end
end

function M.winnable(snap, query, mob, crew)
    return M.fought(snap, query, mob, crew).ending > 0
end

function M.penalty(snap)
    local levels = growth[snap.self.class]
    local now    = levels ~= nil and levels[snap.self.level] or nil
    local after  = levels ~= nil and levels[snap.self.level + 1] or nil
    if now == nil or after == nil then
        return 0
    end
    return (after.exp - now.exp) * data.penalty.exp
end

-- A walk keeps off a kind that seeks me where I cannot beat it, and where beating it takes more of the hunt's time
-- than its kill brings: the walk is not the hunt (user 11-19: won only over a long time, it is walked around where the
-- hunt is not the goal; stepping off its blows, a level 10 warrior beat a 까만소 of 30,000 hp in minutes).
function M.hostile(snap, query, mob)
    if not combat.seeks(mob) then
        return false
    end
    local fight = M.fought(snap, query, mob)
    if fight.ending <= 0 then
        return true
    end
    local worth = require("brain.policies.value").baseline(snap, query)
    return combat.gain(mob, snap) < fight.time / 1000 * worth.value
end

-- The walker keeps off the tiles beside these mobs at every step, wherever they stand by then. They are
-- kinds, so one of the same kind that walks into sight on the way is kept off too. A box fixed around
-- each mob when the walk started closed the exits of an open 20x20 map, was dropped as soon as it did,
-- and never followed the mob (danger scenario, 까만소 on 고구려왕초보사냥1).
function M.threats(snap, query)
    local kinds = {}
    local seen  = {}
    for _, mob in ipairs(snap.self.ghost and {} or snap.world.mobs) do
        if mob.id ~= nil and seen[mob.id] == nil and M.hostile(snap, query, mob) then
            seen[mob.id] = true
            table.insert(kinds, mob.id)
        end
    end
    return kinds
end

-- The fight is worked out last: most mobs neither keep up nor kill with one blow, and fought first for each of them,
-- telling the deadly ones took a quarter of the decision time (offline profile, run 16:14).
function M.deadly(snap, query, mob, crew)
    if not combat.seeks(mob) then
        return false
    end
    local step   = snap.pace.step or data.walk
    local chases = mob.speed ~= nil and mob.speed <= step
    local lethal = mob.damage ~= nil and combat.mitigate(mob.damage, snap.self.phydef or 0, 0) >= snap.self.hp
    return (chases or lethal) and M.winnable(snap, query, mob, crew) == false
end

function M.perilous(snap, query, crew)
    if snap.self.ghost then
        return {}
    end
    local helpers = team(snap, query, crew)
    local key     = score.signature(snap) .. (helpers ~= nil and helpers.key or "")
    return memo.get(perils, (snap.self.class or "") .. (snap.self.level or 0) .. (snap.hypothesis or ""),
        score.signature(snap, ""), key, function()
            local found  = {}
            local rested = score.rested(snap)
            for id, mob in pairs(hunting.mobs) do
                if M.deadly(rested, query, mob, helpers or false) then
                    table.insert(found, id)
                end
            end
            return found
        end)
end

-- Before a bot has hunted its ground, its errands keep off the maps of mobs it cannot beat alone though they neither
-- keep up with it nor kill it at a blow: they stand in the way in numbers and hem it in (user 11-17: servicing before
-- the ground leaves out a shop whose way is dangerous, servicing during the hunt may still go). Crossing 흉노족2 for a
-- gear shop with no 빨간시약, a 3rd promotion 검황 was hemmed in at 70% and died twice in four minutes (online 015836).
function M.hazards(snap, query)
    if snap.self.ghost then
        return {}
    end
    return memo.get(perils, "hazards" .. (snap.self.class or "") .. (snap.self.level or 0) .. (snap.hypothesis or ""),
        score.signature(snap, ""), score.signature(snap), function()
            local found  = {}
            local rested = score.rested(snap)
            for id, mob in pairs(hunting.mobs) do
                if combat.seeks(mob) and combat.hits(mob) and M.winnable(rested, query, mob, false) == false then
                    table.insert(found, id)
                end
            end
            table.sort(found)
            return found
        end)
end

local shunning = setmetatable({}, { __mode = "k" })

local floors = nil

function M.floor(map)
    if floors == nil then
        floors = {}
        for _, bundle in ipairs(hunting.bundles) do
            for _, floor in ipairs(bundle.floors) do
                floors[floor.map] = true
            end
        end
    end
    return floors[map] == true
end

function M.power(snap)
    local gear = {}
    for _, slot in ipairs(snap.gear or {}) do
        table.insert(gear, table.concat(slot.names or {}, "+"))
    end
    local spells = {}
    for _, spell in ipairs(snap.spells or {}) do
        table.insert(spells, spell.name)
    end
    table.sort(spells)
    return table.concat({ snap.self.level or 0, table.concat(gear, ","), table.concat(spells, ",") }, "|")
end

function M.fled(snap, map)
    local entry = (snap.record.memory.fled or {})[tostring(map)]
    return type(entry) == "table" and entry.power == M.power(snap.actual or snap) and
        (entry.ends == nil or snap.now < entry.ends)
end

function M.company(snap, query)
    local members = {}
    for _, profile in ipairs(snap.party or {}) do
        table.insert(members, score.rested(escort.member(profile), "REFILL"))
    end
    return #members > 0 and escort.crew(members, query) or false
end

function M.shunned(snap, query)
    if snap.self.ghost then
        return {}
    end
    if shunning[snap] == nil then
        local known  = hunting.mobs
        local found  = {}
        local rested = score.rested(snap, "REFILL")
        local crew   = M.company(snap, query)
        for map, seen in pairs(snap.record.memory.perils or {}) do
            local mob    = type(seen) == "table" and (known[seen.mob] or seen.stats) or nil
            local id     = tonumber(map)
            local recent = mob ~= nil and snap.now - seen.at < respawn(seen)
            if mob ~= nil and ((recent and combat.seeks(mob) and M.winnable(rested, query, mob, crew) == false) or
                    (M.deadly(rested, query, mob, crew) and query.native(id, mob.id))) then
                table.insert(found, id)
            end
        end
        for map in pairs(snap.record.memory.fled or {}) do
            if tonumber(map) ~= nil and M.fled(snap, map) then
                table.insert(found, tonumber(map))
            end
        end
        shunning[snap] = found
    end
    return table.move(shunning[snap], 1, #shunning[snap], 1, {})
end

function M.threat(snap, maps)
    local threat = 0
    for _, mob in ipairs(snap.world.mobs) do
        if combat.seeks(mob) then
            threat = math.max(threat, combat.blow(snap, mob))
        end
    end
    local perils = snap.record.memory.perils or {}
    for _, map in ipairs(maps or { snap.world.map }) do
        local seen = perils[tostring(map)] or perils[map]
        if type(seen) == "table" and type(seen.stats) == "table" and combat.seeks(seen.stats) then
            threat = math.max(threat, M.weight(snap, seen) * combat.blow(snap, seen.stats))
        end
    end
    return threat
end

local fatals = setmetatable({}, { __mode = "k" })

function M.fatal(snap, query)
    if fatals[snap] ~= nil then
        return fatals[snap] or nil
    end
    fatals[snap] = M.lethal_mob(snap, query) or false
    return fatals[snap] or nil
end

-- The chance a mob that seeks me kills me while I pass `distance` tiles from it for `walk` ms at the most: one that
-- keeps up with my steps has all of that time, a slower one only what is left of my time in its sight once it has
-- closed on me. The walk planned and the walk under way are told the same way: told by keeping up alone, a walk past
-- 황담비 at the gate of 대각봉1 came out free, while at the gate one blow that kills turned the walk back on sight,
-- five times, and two bots died there (online 123007).
-- A walk that passes the mob stays in its sight across the whole of it, not only for the tiles that would take me
-- straight out of it: counted so, a slower mob three tiles off never reached me in time, and a rogue on its way to
-- buy gear walked on past 황담비 and three 백담비 and died beside them, twice (online 193625).
function M.passing(snap, query, mob, distance, walk)
    local sight = math.max(data.sight.x, data.sight.y)
    if combat.seeks(mob) == false or distance > sight then
        return 0
    end
    local step   = snap.pace.step or data.walk
    local window = walk
    if mob.speed == nil or mob.speed > step then
        local across = 2 * sight * step
        local close  = math.max(0, distance - data.reach) * (mob.speed or math.huge)
        window       = math.min(walk, math.max(0, across - close))
    end
    return M.chance(snap, query, mob, window)
end

function M.lethal_mob(snap, query)
    local crew = escort.gathering(snap, query) or false
    for _, mob in ipairs(snap.world.mobs) do
        local distance = mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) or 0
        local near     = mob.x ~= nil and distance <= 1
        local reaches  = M.deadly(snap, query, mob, crew) and M.passing(snap, query, mob, distance, math.huge) > 0
        if reaches or (near and combat.seeks(mob) and M.winnable(snap, query, mob, crew) == false) then
            return mob
        end
    end
    return nil
end

return M
