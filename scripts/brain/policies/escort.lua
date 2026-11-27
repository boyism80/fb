local combat   = require("brain.data.combat")
local magic    = require("brain.data.spells")
local fight    = require("brain.policies.combat")
local recovery = require("brain.policies.recovery")
local score    = require("brain.policies.score")
local survival = require("brain.policies.survival")

local M = {}

local presents = setmetatable({}, { __mode = "k" })

function M.member(profile)
    return {
        self      = profile.self,
        spells    = profile.spells or {},
        kept      = profile.kept,
        gear      = profile.gear or {},
        buffs     = profile.buffs or {},
        buff_left = profile.buff_left,
        bag       = profile.bag or { items = {}, used = 0, capacity = 0 },
        pace      = profile.pace or {},
        world     = { map = profile.world.map, x = profile.world.x, y = profile.world.y, mobs = {}, items = {} },
        reached   = profile.reached,
        record    = { failures = {}, memory = { fled = profile.fled, dry = profile.dry, ground = profile.ground } },
        now       = profile.now,
        plan      = profile.plan,
        rally     = profile.rally,
        vanguard  = profile.vanguard,
        battle    = profile.battle,
        prey      = profile.prey,
        stay      = profile.stay,
        heading   = profile.heading,
        pinned    = profile.pinned,
        blocker   = profile.blocker,
        walled    = profile.walled,
        peril     = profile.peril,
        dealt     = profile.dealt,
        rescue    = profile.rescue,
        going     = profile.going,
        leg       = profile.leg,
        errand    = profile.errand,
        servicing = profile.servicing,
        arrives   = profile.arrives,
        task      = profile.task,
        fleeing   = profile.fleeing,
        fallen    = profile.fallen,
        raising   = profile.raising,
        joined    = profile.joined,
        leashed   = profile.leashed,
        gathering = profile.gathering,
        looted    = profile.looted or 0,
        healed    = profile.healed,
        landing   = profile.landing,
        spare     = profile.spare,
        need      = profile.need,
    }
end

-- How much a member heals for each hp of strikes it gives up to do so: the crewmate higher on it heals at less cost to
-- the crew's kills, so what it mends is left to it (aid.heals).
function M.efficacy(strong)
    return strong.hps.others / math.max(strong.dps.single, 1e-9)
end

-- The share of the hp the crew lacks that is a healer's to restore: what the crewmates who heal at less cost to their
-- strikes than it does (efficacy) keep up with of the blows on all of them is theirs, and it is owed only the rest. With
-- them keeping up with every blow, the hp its heals give back are theirs to give anyway, and so is what its mana is
-- worth in heals (value.fuel): only the death a heal may spare meanwhile stays its own (aid.heals). Counted for every
-- healer present, a mage healed its warrior 69 times beside its poet and struck 14 (online 20261115-181437,
-- 흑해골굴); left out of its mana, the same mage struck 4 times and stood waiting for its warrior a third of the time,
-- every strike outweighed by heals its poet was making (online 20261115-185734). Counted for any healer whatever its
-- cost, two poets would each leave the warrior to the other; counted for one cast of theirs, a mage beside its poet
-- still owned 85% of a warrior's half bar (brain unit test). Healers alike in it share the work (user 11-16: two poets
-- heal together, a mage beside a poet strikes, a mage alone does both). The better healers' heals go along, as the hp
-- a crewmate already lacks is weighed by how long they take to fill it (aid.heals). What is mine never falls below the
-- part of my own strength that is healing, rested as score.healer weighs it: ranked by an efficacy that moves with
-- the mana each has left, five poets alike owned nothing but for the one fullest of mana, and with a crewmate under 90%
-- of its bar the others cast 지진 or 혼마술 460 of 462 times with nothing of their heals their own (online
-- 20261122-061613; user 11-22: a poet heals however many poets the crew has, as it has nothing better to do).
local owes = setmetatable({}, { __mode = "k" })

local function owing(snap, query, healer, crew)
    local known = owes[snap]
    if known == nil then
        known      = {}
        owes[snap] = known
    end
    local name = healer.self.name
    if known[name] == nil then
        local mine  = M.efficacy(score.capability(healer, query))
        local kept  = 0
        local taken = fight.pressure(snap, healer, 1000)
        for _, member in ipairs(crew) do
            if member.self.ghost == false and member.world.map == healer.world.map and member.world.x ~= nil and
                healer.world.x ~= nil and math.abs(member.world.x - healer.world.x) <= combat.sight.x and
                math.abs(member.world.y - healer.world.y) <= combat.sight.y then
                local strong = score.capability(member, query)
                if M.efficacy(strong) > mine then
                    kept = kept + strong.hps.others
                end
                taken = taken + fight.pressure(snap, member, 1000)
            end
        end
        local rested = score.capability(score.rested(healer), query)
        local own    = rested.hps.others / math.max(rested.hps.others + rested.dps.single, 1e-9)
        local share  = kept <= 0 and 1 or math.max(own, 1 - kept / math.max(taken, 1e-9))
        known[name]  = { share = share, demand = share * taken, kept = kept }
    end
    return known[name]
end

function M.owed(snap, query, healer, crew)
    local found = owing(snap, query, healer, crew)
    return found.share, found.kept
end

-- The hp a second my crew in sight loses that is mine to heal (owed).
function M.demand(snap, query, healer, crew)
    return owing(snap, query, healer, crew).demand
end

-- The crew heals me by all it keeps up, its heals on a cooldown at their pace among them, beside me now as in a plan:
-- 공력증강 refills the mana, so a heal on a cooldown comes back each time it is ready (user 11-20). Counted by its heals
-- with no cooldown beside me alone, a 검황 and its poets on 흉노족 weighed a fight the plan held safe as lost and
-- fled their first fight on every seed (offline profiles wrpp and wppp, run 20261119-172855).
-- What it keeps up is counted at the bar its 공력증강 keeps (score.rested), and what it holds this moment is its stock
-- (ready): a heal made of the mana it is cast with is as large as the bar then. Counted at the bar of the moment, two
-- 진선 at 22,500 and 1,500 mana kept up 181,875 hp a second for their 검성, against 281,063 from their full bars, a
-- fight with the 흉노 about it at 186,000 a second came out 19 minutes long and lost, and it fled at 46% of its hp a
-- cast before both had charged (offline profile w4pp seed 9, 307.1s, run 20261125-154947).
function M.crew(members, query)
    local keys  = {}
    local heals = {}
    local names = {}
    local heal  = 0
    local stock = 0
    local bonus = 0
    for index, member in ipairs(members) do
        -- A member rested for a plan is kept by the mode it was rested in: kept by its build alone, a rogue
        -- refilled and the same rogue dry shared one plan, so whichever was asked first answered both and its
        -- mana came out worth nothing (brain unit probe, rogue50 beside poet65: 10354.5 either way).
        table.insert(keys, score.signature(member, member.mode or ""))
        table.insert(names, member.self.name)
        local hps    = score.capability(member, query).hps
        heals[index] = score.capability(score.rested(member), query).hps.others
        heal         = heal + heals[index]
        stock        = stock + hps.stock
        bonus        = math.max(bonus, combat.group.bonus[member.self.class] or 0)
    end
    local assist = {}
    for _, member in ipairs(members) do
        for _, learned in ipairs(member.spells or {}) do
            local data = magic.spells[learned.name]
            if data ~= nil and data.role == "DEBUFF" and type(data.mp or 0) == "number" and
                (data.mp or 0) <= (member.self.mp or 0) then
                assist[learned.name] = true
            end
        end
    end
    local wards = {}
    for _, member in ipairs(members) do
        for _, learned in ipairs(member.spells or {}) do
            local data = magic.spells[learned.name]
            if data ~= nil and data.role == "BUFF" and data.self == false and data.others == true and data.boost ~= nil then
                table.insert(wards, learned.name)
            end
        end
    end
    table.sort(wards)
    return {
        members = members,
        names   = names,
        wards   = wards,
        assist  = assist,
        size    = #members + 1,
        heals   = heals,
        heal    = heal,
        stock   = stock,
        support = heal,
        bonus   = #members > 0 and bonus or 0,
        key     = "|crew:" .. table.concat(keys, ";"),
    }
end

local fields = setmetatable({}, { __mode = "k" })

function M.reach()
    return math.min(combat.sight.x, combat.sight.y)
end

function M.leg()
    return math.min(combat.sight.x, combat.sight.y) - combat.adjacent
end

function M.steps(snap, query, member, tiles)
    local known = fields[snap]
    if known == nil then
        known        = {}
        fields[snap] = known
    end
    local world = member.world
    local own   = known[member.self.name or ""]
    if own == nil or own.map ~= world.map or own.x ~= world.x or own.y ~= world.y then
        own                           = { map = world.map, x = world.x, y = world.y, tiles = {} }
        known[member.self.name or ""] = own
    end
    local goals = {}
    local keys  = {}
    for _, tile in ipairs(tiles) do
        local key = tile.x .. "," .. tile.y
        if own.tiles[key] == nil and keys[key] == nil then
            table.insert(goals, { x = tile.x, y = tile.y, range = 0 })
            keys[key] = #goals
        end
    end
    if #goals > 0 then
        local found = query ~= nil and query.steps ~= nil and query.steps(world.map, world.x, world.y, goals) or nil
        for key, index in pairs(keys) do
            local goal     = goals[index]
            local value    = found == nil and math.abs(goal.x - world.x) + math.abs(goal.y - world.y) or found[index]
            own.tiles[key] = type(value) == "number" and value or false
        end
    end
    local result = {}
    for index, tile in ipairs(tiles) do
        result[index] = own.tiles[tile.x .. "," .. tile.y]
    end
    return result
end

-- Together means in sight and no farther to walk than the corner of sight is on open ground: a crewmate in
-- sight across a wall that takes a long walk round cannot come to a fight in time. Walking reach itself would
-- drop crewmates in plain sight on open ground; how near is better is the gap cost's to weigh (spacing).
local function near(snap, query, member)
    local world = member.world
    if member.self == nil or member.self.ghost or world.map ~= snap.world.map or world.x == nil then
        return false
    end
    local staying = member.heading == nil
    for _, map in ipairs(member.heading or {}) do
        staying = staying or map == snap.world.map
    end
    if staying == false then
        return false
    end
    if math.abs(world.x - snap.world.x) > combat.sight.x or math.abs(world.y - snap.world.y) > combat.sight.y then
        return false
    end
    local steps = M.steps(snap, query, member, { { x = snap.world.x, y = snap.world.y } })[1]
    return type(steps) == "number" and steps <= combat.sight.x + combat.sight.y
end

-- A tile is with the crew when it is in each crewmate's sight, and when I walk to it also no farther for the
-- crewmate to walk than the corner of sight is on open ground, as a crewmate is (near). Counted by sight alone,
-- skeletons across a wall five tiles from a poet were with the crew, and its warrior walked about 40 steps round
-- the wall for one while the poet that followed was caught on the way and fought alone (offline profile pair
-- rooted striker seed 1, 33-45s, run 13:15). A tile I strike from where I stand needs no walk. My own walk to it
-- with a crew on the map is held to the same, as the vanguard walks from its crew no farther than walking reach
-- (decide): held to my crewmates' walks alone, a warrior beside its poet walked 40 steps round a wall to a mantis
-- near the poet, 35 tiles from it (offline WA63+PO65 seed 1, 795-806s, run 19:45).
function M.tethered(snap, query, x, y, walks)
    local crew = {}
    for _, profile in ipairs(snap.party or {}) do
        local world = profile.world
        if world ~= nil and profile.self ~= nil and profile.self.ghost == false and world.map == snap.world.map and
            world.x ~= nil then
            if math.abs(world.x - x) > combat.sight.x or math.abs(world.y - y) > combat.sight.y then
                return false
            end
            table.insert(crew, profile)
        end
    end
    if #crew == 0 or walks() == false then
        return true
    end
    local reach = combat.sight.x + combat.sight.y
    for _, profile in ipairs(crew) do
        local steps = M.steps(snap, query, M.member(profile), { { x = x, y = y } })[1]
        if type(steps) ~= "number" or steps > reach then
            return false
        end
    end
    local steps = M.steps(snap, query, snap, { { x = x, y = y } })[1]
    return type(steps) == "number" and steps <= reach
end

function M.center(snap)
    local x, y, count = 0, 0, 0
    for _, profile in ipairs(snap.party or {}) do
        local world = profile.world
        if world ~= nil and profile.self ~= nil and profile.self.ghost == false and world.map == snap.world.map and
            world.x ~= nil then
            x     = x + world.x
            y     = y + world.y
            count = count + 1
        end
    end
    return count > 0 and { x = (x / count + 0.5) // 1 | 0, y = (y / count + 0.5) // 1 | 0 } or nil
end

function M.ready(crew, window)
    return crew ~= nil and math.min(crew.heal * math.max(0, window - (crew.delay or 0)) / 1000, crew.stock) or 0
end

-- The hp a second the crewmates beside me heal me by. A crewmate's own view posts it (party.profile), as my view
-- of it has no crew of its own: counted from there, a poet weighed its warrior's hp as if no heal ever reached it.
function M.healing(snap, query)
    if snap.party == nil then
        return snap.healed or 0
    end
    local crew = M.present(snap, query)
    return crew ~= nil and crew.heal or 0
end

-- What of those heals is left once the blows on me are covered, those beside me and those of the mobs closing in
-- (survival.contact): the hp a second they bring me back while I fight. Left with the blows beside me alone, a 검황
-- that had just stepped off the 흉노 crowding it looked to its poets as if no blow reached it, and they cast 지진
-- while it sank to a third of its bar (offline profile wppp seed 0, run 20261119-161838).
function M.spare(snap, query)
    if snap.party == nil then
        return snap.spare or 0
    end
    local closing = survival.contact(snap, {}, 1000).pressure * 1000
    return math.max(0, M.healing(snap, query) - fight.pressure(snap, snap, 1000) - closing)
end

function M.present(snap, query)
    if presents[snap] == nil then
        local found = {}
        for _, profile in ipairs(snap.party or {}) do
            local member = M.member(profile)
            if near(snap, query, member) then
                table.insert(found, member)
            end
        end
        presents[snap] = #found > 0 and M.crew(found, query) or false
    end
    return presents[snap] or nil
end

-- The mana a poet keeps back past what its own strike and charge need, for what may come before a 공력증강 lands: the
-- heals that keep alive the crewmates whose blows outweigh their hp meanwhile, and a 금강불체 where the hp the charge
-- costs leaves me under the blows (user 11-18: charged only from an empty bar, a failed roll left the crew no heal and
-- the guard no mana, and poets died of their own charges, online 16:18 and 04:59). With nothing at stake it is
-- nothing, and the charge is cast as before.
local spared = setmetatable({}, { __mode = "k" })
local NEUTRAL = { defense = 0, ward = 0, resists = {}, size = "SMALL" }

function M.margin(snap, query)
    if spared[snap] ~= nil then
        return spared[snap]
    end
    local charge = fight.buffs(snap).charge
    local extra  = 0
    if charge ~= nil and charge.chance > 0 then
        local window  = fight.cast(snap) / charge.chance
        local options = fight.options(snap, NEUTRAL)
        local heals   = {}
        for _, choice in ipairs(options.heal) do
            if choice.others then
                table.insert(heals, choice)
            end
        end
        for _, choice in ipairs(options.group) do
            table.insert(heals, choice)
        end
        local top = snap.self.max_mp or 0
        for _, member in ipairs((M.present(snap, query) or { members = {} }).members) do
            local short = member.self.ghost == false and fight.pressure(snap, member, window) - (member.self.hp or 0) or
                0
            if short > 0 then
                local pool = math.huge
                for _, choice in ipairs(heals) do
                    local data = magic.spells[choice.name]
                    if data ~= nil and type(data.hp) == "function" and top > 0 then
                        local full = data.hp({ mp = top, hp = snap.self.hp, crew = 1 })
                        pool       = full > 0 and math.min(pool, short * top / full) or pool
                    elseif choice.hp > 0 and choice.mp > 0 then
                        pool = math.min(pool, math.ceil(short / choice.hp) * choice.mp)
                    end
                end
                extra = extra + (pool < math.huge and pool or 0)
            end
        end
        local guard = fight.buffs(snap).emergency
        if guard ~= nil and guard.chance > 0 and recovery.exposed(snap, query) then
            extra = extra + math.min(top, guard.mp / guard.chance)
        end
    end
    spared[snap] = extra
    return extra
end

function M.complete(snap, query)
    local crew = M.present(snap, query)
    return #(snap.party or {}) > 0 and crew ~= nil and #crew.members == #snap.party
end

local function arriving(snap, member)
    local coming = false
    for _, map in ipairs(member.heading or {}) do
        coming = coming or map == snap.world.map
    end
    if coming == false or member.arrives == nil or member.self == nil or member.self.ghost then
        return false
    end
    return member.task == "FIELD" and
        member.arrives + 2 * combat.adjacent * (member.pace.step or combat.walk) >= snap.now
end

function M.coming(snap, query)
    for _, profile in ipairs(snap.party or {}) do
        local member = M.member(profile)
        if near(snap, query, member) == false and arriving(snap, member) == false then
            return false
        end
    end
    return #(snap.party or {}) > 0
end

-- The crewmates beside me, or else those on their way to me, whose heals start once they are here (delay): counted
-- only once beside me, a 검황 a second ahead of its two poets on a new floor weighed every blow as a fight to the
-- death alone and cast 동귀어진 from its full bar (offline profile wmpp seed 2, 192.79s, run 20261119-190721; user
-- 11-20: the vanguard keeps alive until its crew comes).
local backings = setmetatable({}, { __mode = "k" })

function M.backing(snap, query)
    if backings[snap] == nil then
        local found  = M.present(snap, query)
        local coming = {}
        local delay  = 0
        for _, profile in ipairs(found == nil and snap.party or {}) do
            local member = M.member(profile)
            if arriving(snap, member) then
                table.insert(coming, member)
                delay = math.max(delay, member.arrives - snap.now)
            end
        end
        if found == nil and #coming > 0 then
            found = setmetatable({ delay = delay }, { __index = M.crew(coming, query) })
        end
        backings[snap] = found or false
    end
    return backings[snap] or nil
end

local gaps = {}

local function nearby(snap, query, member)
    local world = member.world
    if member.task == "ESCAPE" or member.self.ghost or world.map == nil or world.map == snap.world.map or world.x == nil then
        return false
    end
    -- The member's route is limited by its level, so the level is part of the key.
    local key = table.concat({ world.map, world.x // combat.sight.x, world.y // combat.sight.y, snap.world.map,
        member.self.level or 0 }, "|")
    if gaps[key] == nil then
        local route = query.path({ maps = { snap.world.map } }, {}, {},
            { map = world.map, x = world.x, y = world.y, level = member.self.level })
        gaps[key]   = route ~= nil and route.cost or math.huge
    end
    return gaps[key] <= 2 * combat.sight.x
end

local gathered = setmetatable({}, { __mode = "k" })

function M.gathering(snap, query)
    if gathered[snap] ~= nil then
        return gathered[snap] or nil
    end
    local found = {}
    for _, profile in ipairs(snap.party or {}) do
        local member = M.member(profile)
        if near(snap, query, member) or arriving(snap, member) or nearby(snap, query, member) then
            table.insert(found, member)
        end
    end
    gathered[snap] = #found > 0 and M.crew(found, query) or false
    return gathered[snap] or nil
end

-- Each member's mana goes by the time it fights and the share of its heals it casts, kept by its name: told only
-- by whoever led the plan, a rogue beside its poet weighed its mana potions by the poet's 24.77 a second (brain unit
-- probe, rogue50 beside poet65).
local function arrange(snap, query, mob, crew, density, own, share, ahead)
    local support = share * crew.heal
    local aid     = (support + own) / 1000
    local speed   = 0
    local drains  = {}
    for index, member in ipairs(crew.members) do
        local helper = fight.outcome(member, query, mob, density, aid)
        local busy   = crew.heals[index] > 0 and share or 0
        local mend   = recovery.heal(member)
        local heals  = busy > 0 and mend ~= nil and mend.hp > 0 and
            crew.heals[index] / 1000 * busy * mend.mp / mend.hp or 0
        local fights = 0
        if helper.time < math.huge then
            speed  = speed + (1 - busy) / helper.time
            fights = helper.time > 0 and (1 - busy) * helper.drained / helper.time or 0
        end
        drains[member.self.name] = fights + heals
    end
    return {
        density = density,
        aid = aid,
        speed = speed,
        support = support,
        share = share,
        assist = crew.assist,
        drains = drains,
        ahead = ahead
    }
end

local function clamp(value)
    return math.max(0, math.min(1, value))
end

function M.context(snap, query, mob, crew, density, own, ahead)
    own = own or 0
    if crew == nil then
        return { density = density, aid = own > 0 and own / 1000 or nil, ahead = ahead }
    end
    if crew.heal <= 0 then
        return arrange(snap, query, mob, crew, density, own, 0, ahead)
    end
    -- The share of my crew's heals for the fight ahead of the blow I strike now is weighed with those closing in on me,
    -- by the death it leaves me at the hunt's time a death costs (ahead.stake), and by the wait for the hp the next
    -- fight needs once it is over (ahead.ready, ahead.regen), as the blow itself is (battle): weighed on my mob alone
    -- and by the time it takes as long as I live, a rogue at 791 hp walking to a 전갈장 got a tenth of its poet's
    -- heals, a second 전갈장 closing in left it 328 hp and a death in sixteen, and it gave up the walk; left without
    -- that wait, a rogue's 투명 got a fiftieth of them, ended its fight at 1,023 hp and came out below a swing that
    -- got them all (brain unit probes, 11-19).
    local function fought(context)
        local found = survival.fight(snap, query, mob, context)
        return ahead ~= nil and survival.joined(snap, query, mob, context, found) or found
    end
    local function cost(found)
        local short = math.max(0, (ahead.ready or 0) - math.max(found.ending, 0))
        return found.time + (found.p_die > 0 and found.p_die * ahead.stake or 0) +
            ((ahead.regen or 0) > 0 and short / ahead.regen * 1000 or 0)
    end
    local shares = { 1 }
    local idle   = arrange(snap, query, mob, crew, density, own, 0, ahead)
    local alone  = fought(idle)
    if alone.time < math.huge and alone.time > 0 then
        table.insert(shares, clamp((alone.taken - alone.healed) / alone.time * 1000 / crew.heal))
    end
    local opener = fight.opener(snap, mob)
    if opener ~= nil and opener.hp > 0 then
        table.insert(shares, clamp((opener.hp * 1000 / fight.cast(snap) - own) / crew.heal))
    end
    -- A share weighed once is not weighed again, and no share at all is the fight worked out alone above. The
    -- fight of the share chosen goes back with it: every caller fought that one a third time.
    local best   = nil
    local result = nil
    for index, share in ipairs(shares) do
        local weighed = false
        for earlier = 1, index - 1 do
            weighed = weighed or shares[earlier] == share
        end
        if weighed == false then
            local context = share == 0 and idle or arrange(snap, query, mob, crew, density, own, share, ahead)
            local found   = share == 0 and alone or fought(context)
            local better  = result == nil
            if ahead ~= nil then
                better = better or cost(found) < cost(result)
            else
                better = better or (found.ending > 0 and (result.ending <= 0 or found.time < result.time)) or
                    (found.ending <= 0 and result.ending <= 0 and found.ending > result.ending)
            end
            if better then
                best   = context
                result = found
            end
        end
    end
    return best, result
end

return M
