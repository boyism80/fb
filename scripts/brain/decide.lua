local online   = require("crew.online")
local activity = require("crew.activity")
local errand   = require("crew.errand")
local trip     = require("crew.trip")
local traffic  = require("crew.traffic")
local post     = require("crew.post")
local body     = require("crew.body")
local chooser  = require("crew.ground")
local peer     = require("crew.peer")
local seek     = require("crew.seek")
local yield    = require("crew.yield")
local peril    = require("crew.peril")
local rain     = require("crew.rain")
local tactics  = require("crew.tactics")
local share    = require("crew.share")
local split    = require("crew.split")
local combat   = require("crew.data.combat")
local hunting  = require("crew.data.hunting")
local lesson   = require("crew.lesson")
local growth   = require("crew.data.growth")
local tutorial = require("crew.data.tutorial")
local outfits  = require("crew.data.market").outfits
local loot     = require("crew.loot")

local M = {}

local wary       = {}
local reaches    = {}
local posted     = {}
local promised   = {}
local advertised = {}
local gleaned    = {}
local bared      = {}
local dreaded    = {}
local spawns     = nil

local function weapon(brain, gear)
    for _, slot in ipairs(gear or {}) do
        if slot.type == "WEAPON" and slot.names[1] ~= nil then
            return brain:item(slot.names[1])
        end
    end
    return nil
end

local function bodies(brain, team)
    local wards = body.wards(team)
    local found = {}
    for index, member in ipairs(team) do
        found[index] = body.of(member, wards, weapon(brain, member.gear), member.gear ~= nil)
    end
    return found
end

local function nigh(mine, other)
    return other.map == mine.map and other.x ~= nil and math.abs(other.x - mine.x) <= combat.sight.x and math.abs(other.y - mine.y) <= combat.sight.y
end

local function exposed(brain, member)
    local made  = body.of(member, body.wards({ member }), weapon(brain, member.gear), member.gear ~= nil)
    made.sip    = 0
    local names = {}
    for name in pairs(made.spells) do
        names[#names + 1] = name
    end
    table.sort(names)
    local key   = string.format("%s|%.0f|%.0f|%.0f|%.0f|%.0f|%.0f|%s", tostring(made.class), made.max_hp, made.max_mp, made.defense, made.swing, made.bite, made.int,
        table.concat(names, ","))
    local found = bared[key]
    if found == nil then
        found      = peril.unbeaten(yield.crew({ made }))
        bared[key] = found
    end
    return found
end

local function barred(member, plan)
    local bare = member.self.bare
    if (member.self.sip or 0) > 0 or type(bare) ~= "table" or next(bare) == nil or plan == nil then
        return false
    end
    if spawns == nil then
        spawns = {}
        for _, found in ipairs(hunting.bundles) do
            for _, floor in ipairs(found.floors) do
                spawns[floor.map] = floor.mobs
            end
        end
    end
    local deadly = {}
    for _, id in ipairs(bare) do
        deadly[id] = true
    end
    for _, floor in ipairs(plan.floors or {}) do
        for _, entry in ipairs(spawns[floor] or {}) do
            if deadly[entry.id] == true then
                return true
            end
        end
    end
    return false
end

local function reach(brain, bot, member, perilous)
    local world = member.world
    local key   = string.format("%s|%s|%s|%s|%s", tostring(world.map), tostring(brain:region(world.map, world.x, world.y)), tostring(member.self.level),
        tostring(member.self.passes == true), table.concat(perilous or {}, ","))
    local found = reaches[key]
    if found == nil then
        found = brain:reach(bot, { perilous = perilous or {}, shunned = {}, passages = member.self.passes == true }, { map = world.map, x = world.x, y = world.y, level = member.self.level })
        reaches[key] = found
    end
    return found or {}
end

local function bundle(name)
    for _, found in ipairs(hunting.bundles) do
        if found.name == name then
            return found
        end
    end
    return nil
end

local function lineup(mine, mates)
    local names = { mine.self.name }
    for _, member in ipairs(mates) do
        names[#names + 1] = member.self.name
    end
    table.sort(names)
    return table.concat(names, "+")
end

local function feared(team, built, index)
    local mine = team[index]
    if mine.self.ghost == true then
        return nil
    end
    local here, alone, key = {}, {}, { mine.self.name, tostring(mine.self.means) }
    for other, member in ipairs(team) do
        if member.self.ghost ~= true then
            local beside = other == index or nigh(mine.world, member.world)
            if beside then
                here[#here + 1] = built[other]
            end
            if other ~= index then
                alone[#alone + 1] = built[other]
            end
            key[#key + 1] = string.format("%s:%.0f:%.0f:%.0f:%.0f:%s", member.self.name or "", built[other].max_hp, built[other].max_mp, built[other].defense, built[other].swing,
                tostring(beside))
        end
    end
    local sign  = table.concat(key, "|")
    local found = dreaded[mine.self.name]
    if found == nil or found.sign ~= sign then
        local crews = { yield.crew(here) }
        for order, body in ipairs(alone) do
            crews[order + 1] = yield.crew({ body })
        end
        found                   = { sign = sign, perilous = peril.barred(crews, combat.walk, mine.self.means == false and yield.crew({ built[index] }) or nil) }
        dreaded[mine.self.name] = found
    end
    return found.perilous
end

local function pick(brain, bot, team, pinned, only)
    local built = bodies(brain, team)
    local crew  = chooser.crew(built)
    for _, member in ipairs(team) do
        yield.teams[member.self.name] = crew
    end
    local function reached(guarded, perils)
        local sets, names = {}, {}
        for index, member in ipairs(team) do
            sets[index]  = reach(brain, bot, member, guarded and perils[index] or nil)
            names[index] = member.self.name
        end
        return setmetatable({}, {
            __index = function(_, map)
                for _, set in ipairs(sets) do
                    if set[map] ~= true then
                        return false
                    end
                end
                return true
            end
        }), names
    end
    crew.open = reached(false)
    if pinned ~= nil then
        local found = bundle(pinned)
        local depth = found ~= nil and chooser.depth(found, crew) or 0
        return found ~= nil and { name = found.name, bundle = found, depth = depth > 0 and depth or #found.floors, rate = 0 } or nil
    end
    local perils, deadly = {}, {}
    for index, member in ipairs(team) do
        if member.self.means == false then
            perils[index] = peril.perilous({ yield.crew({ built[index] }) }, combat.walk)
            for _, id in ipairs(perils[index]) do
                deadly[id] = true
            end
        end
    end
    crew.recovering   = next(perils) ~= nil or (#team == 1 and (team[1].self.sip or 0) <= 0)
    local safe, names = reached(true, perils)
    local taken       = {}
    for map, rate in pairs(brain:demands(bot, names) or {}) do
        if rate > 0 then
            taken[map] = rate
        end
    end
    local barred, risks  = {}, {}
    local members, fears = {}, {}
    for index, member in ipairs(team) do
        if member.self.nation ~= nil then
            members[#members + 1] = member
            fears[#members]       = feared(team, built, index)
        end
    end
    local ways = trip.ways(brain, bot, members, fears)
    for _, found in ipairs(hunting.bundles) do
        local floors, risk = {}, 0
        for index, floor in ipairs(found.floors) do
            floors[index] = floor.map
        end
        for index = 1, crew.recovering and chooser.depth(found, crew) or 0 do
            for _, entry in ipairs(found.floors[index].mobs or {}) do
                risk = deadly[entry.id] and risk + entry.count or risk
            end
        end
        if chooser.opens(ways, online.musters(brain, { floors = floors })) == false then
            barred[found.name] = true
        elseif risk > 0 then
            risks[found.name] = risk
        end
    end
    local guarded = setmetatable({}, {
        __index = function(_, name)
            return (only ~= nil and name ~= only) or barred[name] or (risks[name] ~= nil or nil)
        end
    })
    local commute = trip.commute(brain, bot, crew)
    local found   = chooser.choose(crew, safe, taken, guarded, commute)
    if found ~= nil or crew.recovering == false then
        return found
    end
    local plain = crew.open
    local least = nil
    for _, entry in ipairs(hunting.bundles) do
        local risk = risks[entry.name]
        if risk ~= nil and plain[entry.floors[1].map] == true and chooser.depth(entry, crew) > 0 and (least == nil or risk < least) then
            least = risk
        end
    end
    local loose = setmetatable({}, {
        __index = function(_, name)
            return (only ~= nil and name ~= only) or barred[name] or (risks[name] ~= nil and risks[name] > (least or 0)) or nil
        end
    })
    return least ~= nil and chooser.choose(crew, plain, taken, loose, commute) or nil
end

local function course(brain, found, team)
    local ordered = {}
    for index = 1, found.depth do
        ordered[index] = found.bundle.floors[index].map
    end
    return { name = found.name, floors = online.through(brain, ordered), team = team, toll = found.toll, lap = found.lap, money = found.money, commute = found.commute }
end

local function crewmates(brain, bot, listed, owner)
    local found, others = {}, 0
    for _, name in ipairs(listed) do
        others = name ~= owner and others + 1 or others
    end
    for _, entry in ipairs(others > 0 and brain:roster(bot, listed) or {}) do
        if entry.name ~= owner and type(entry.profile) == "table" and entry.profile.self ~= nil then
            found[#found + 1] = entry.profile
        end
    end
    return found, others
end

local function trades(mine, mates, here)
    local team = {}
    for _, member in ipairs({ mine, table.unpack(mates) }) do
        if member.self.ghost ~= true and member.world ~= nil and member.world.map == here then
            team[#team + 1] = member
        end
    end
    return share.plan(team)
end

trip.dangers = function(brain, bot)
    local owner = bot:name()
    local mine  = post.posted[owner]
    if mine == nil or mine.self.ghost == true then
        return nil
    end
    local seen = brain:observe(bot)
    local team = { mine }
    for _, member in ipairs((crewmates(brain, bot, online.names(seen.group), owner))) do
        if member.self.ghost ~= true then
            team[#team + 1] = member
        end
    end
    local built            = bodies(brain, team)
    local here, alone, key = {}, {}, {}
    for index, member in ipairs(team) do
        local world  = member.world
        local beside = index == 1 or nigh(mine.world, world)
        if beside then
            here[#here + 1] = built[index]
        end
        if index > 1 then
            alone[#alone + 1] = yield.crew({ built[index] })
        end
        key[#key + 1] = string.format("%s:%.0f:%.0f:%.0f:%.0f:%s", member.self.name or "", built[index].max_hp, built[index].max_mp, built[index].defense, built[index].swing,
            tostring(beside))
    end
    local step   = (seen.pace or {}).step or combat.walk
    local sign   = table.concat(key, "|") .. "|" .. step .. "|" .. tostring(mine.self.means)
    local beside = yield.crew(here)
    if wary[owner] == nil or wary[owner].sign ~= sign then
        table.insert(alone, 1, beside)
        local menaces = {}
        for _, id in ipairs(peril.unbeaten(beside)) do
            local mob = hunting.mobs[id]
            if (mob.speed or 0) > 0 then
                menaces[id] = { hit = tactics.soak(((mob.least or mob.damage or 0) + (mob.damage or 0)) / 2 + rain.extra(mob), built[1].defense or 0), period = mob.speed }
            end
        end
        wary[owner] = { sign = sign, perilous = peril.barred(alone, step, mine.self.means == false and yield.crew({ built[1] }) or nil), menaces = menaces }
    end
    return { threats = peril.threats(beside, brain:mobs(bot) or {}, step), perilous = wary[owner].perilous, menaces = wary[owner].menaces, shunned = {},
        passages = mine.self.passes == true, reclaims = mine.self.insured == true }
end

local function glean(brain, bot, seen, spot, keep)
    local owner = bot:name()
    local tried = gleaned[owner]
    if tried == nil or tried.map ~= bot:map() then
        tried          = { map = bot:map(), oids = {} }
        gleaned[owner] = tried
    end
    local bag, here  = brain:inventory(bot), bot:position()
    local best, near = nil, nil
    for _, item in ipairs(brain:items(bot)) do
        local inside = math.max(math.abs(item.x - spot.x), math.abs(item.y - spot.y)) <= spot.range
        if tried.oids[item.oid] == nil and inside and loot.worth(item.names, keep, function(name)
                return loot.room(bag, seen.bag or 0, seen.capacity or 0, name)
            end) then
            local gap = math.abs(item.x - here[1]) + math.abs(item.y - here[2])
            if best == nil or gap < near then
                best, near = item, gap
            end
        end
    end
    if best ~= nil then
        tried.oids[best.oid] = true
    end
    return best
end

local function task(state, reason)
    return { state = state, task = "TRIP", step = 1, reason = reason, kind = ACTION.TASK, revisit = 0 }
end

local function crewing()
    return { state = "HUNT", task = "CREW", step = 1, reason = "crew", kind = ACTION.TASK, revisit = 0 }
end

local function hold(reason, revisit)
    return { state = "PREPARE", reason = reason, kind = ACTION.HOLD, revisit = revisit or online.wait * 4 }
end

local function await(reason, revisit)
    return { state = "PREPARE", reason = reason, kind = ACTION.HOLD, revisit = revisit or online.wait * 4, awaits = true }
end

local function gained(brain, bot, mine, theirs, alone)
    local others = {}
    for index, member in ipairs(theirs.members) do
        others[index] = seek.profile(member)
    end
    local team = { mine }
    for _, member in ipairs(others) do
        team[#team + 1] = member
    end
    local joined = pick(brain, bot, team)
    local before = pick(brain, bot, others)
    local rate   = joined ~= nil and joined.rate or 0
    local gain   = math.min(rate - (before ~= nil and before.rate or 0), rate - (alone ~= nil and alone.rate or 0))
    log("debug",
        string.format("[brain:offer] bot=%s with=%s ground=%s joined=%.0f before=%.0f alone=%.0f crowd=%.2f/%.2f/%.2f grounds=%s/%s/%s", bot:name(), theirs.name,
            tostring(joined ~= nil and joined.name), rate, before ~= nil and before.rate or 0, alone ~= nil and alone.rate or 0, joined ~= nil and joined.crowd or 0,
            before ~= nil and before.crowd or 0, alone ~= nil and alone.crowd or 0, tostring(joined ~= nil and joined.name), tostring(before ~= nil and before.name),
            tostring(alone ~= nil and alone.name)))
    return gain
end

local function seeking(brain, bot, seen, mine, mates, listed, mode)
    local owner = bot:name()
    local crew  = #listed > 0 and listed or { owner }
    if seen.class == "NONE" or seen.grouping ~= true or seen.ghost == true or mine.self.means == false or ((mine.self.sip or 0) <= 0 and next(mine.self.bare or {}) ~= nil) or #listed >= combat.party.size or
        #listed > 1 and online.head(seen.group) ~= owner then
        brain:seek(bot, crew)
        posted[owner] = nil
        brain:forsake(bot)
        return nil
    end
    advertised[owner] = true
    local ours        = {}
    for _, name in ipairs(listed) do
        ours[name] = true
    end
    local pact = brain:pact(bot)
    if pact ~= nil and ours[pact.name] == true then
        brain:settle(bot)
    elseif pact ~= nil and ((pact.held ~= true and pact.age > trip.reply) or trip.failed(owner, "join")) then
        brain:forsake(bot)
    elseif pact ~= nil and pact.held ~= true then
        return mode ~= "afoot" and await("court", online.wait) or nil
    elseif pact ~= nil then
        if mode == "afoot" then
            return nil
        elseif trip.issue(brain, bot, { issue = "join", name = pact.name }) then
            return task("PREPARE", "crew")
        end
        return nil
    end
    local waiting = {}
    for _, name in ipairs(brain:reserved(bot)) do
        if ours[name] ~= true then
            waiting[#waiting + 1] = name
        end
    end
    if #waiting > 0 then
        if trip.failed(owner, "crew") then
            brain:forsake(bot)
        elseif mode == "afoot" then
            return nil
        elseif trip.issue(brain, bot, { issue = "crew", name = waiting[1] }) then
            return task("PREPARE", "crew")
        else
            return nil
        end
    end
    local parted = brain:recall(bot, "left")
    local recent = {}
    if type(parted) == "table" and seen.now - (parted.at or 0) < (parted.waited or 0) * 1000 then
        for _, name in ipairs(parted.names or {}) do
            recent[name] = true
        end
    end
    local members = seek.advert(mine, mates)
    local plan    = online.plans[owner]
    if plan == nil then
        return nil
    end
    local barred = {}
    for name in pairs(recent) do
        barred[#barred + 1] = name
    end
    table.sort(barred)
    local open      = combat.party.size - math.max(1, #listed)
    local servicing = brain:recall(bot, "servicing")
    local key       = string.format("%s|%d|%s|%s|%s", plan.name, open, table.concat(barred, "+"), tostring(servicing ~= nil and servicing.at), table.concat(crew, "+"))
    for _, member in ipairs(members) do
        key = key ..
            string.format("|%s:%d:%d:%d:%d:%d:%.0f:%s:%s:%d", member.name, member.level, member.max_hp, member.max_mp, member.promotion, #member.spells, member.sip,
                tostring(member.weapon), tostring(member.passes),
                member.defense + member.hit + member.dam)
    end
    if posted[owner] ~= nil and posted[owner].key == key then
        return nil
    end
    brain:seek(bot, crew, members, { ground = plan.name, open = open, barred = barred })
    posted[owner] = { key = key }
    if #listed > 1 then
        return nil
    end
    local adverts, since = brain:seekers(bot)
    local found          = seek.candidates(members, adverts, function(entry)
        local shut = entry.since > since or (entry.since == since and entry.name > owner)
        for _, member in ipairs(entry.members) do
            shut = shut or recent[member.name] == true
        end
        for _, name in ipairs(entry.barred or {}) do
            shut = shut or name == owner
        end
        return shut or #entry.names ~= #entry.members or (entry.open or 0) <= 0 or entry.ground == nil or entry.ground == ""
    end)
    local best           = nil
    local alone          = nil
    for rank, entry in ipairs(found) do
        if rank <= combat.party.scan then
            alone      = alone or pick(brain, bot, { mine }) or false
            local gain = gained(brain, bot, mine, entry, alone or nil)
            if gain > 0 and (best == nil or gain > best.gain) then
                best = { name = entry.name, gain = gain, seen = entry.names }
            end
        end
    end
    if best ~= nil and #listed == 1 then
        posted[owner] = nil
        if mode ~= "afoot" and trip.issue(brain, bot, { issue = "part", names = {}, waited = 0 }) then
            return task("PREPARE", "part")
        end
        return nil
    elseif best ~= nil then
        local courted = brain:join(bot, best.name, best.seen)
        log("debug", string.format("[brain:court] bot=%s to=%s of=%d courted=%s", owner, best.name, #found, tostring(courted)))
        if courted then
            posted[owner] = nil
            return mode ~= "afoot" and await("court", online.wait) or nil
        end
    end
    return nil
end

local function answered(brain, bot)
    local owner  = bot:name()
    local seen   = brain:observe(bot)
    local mine   = post.posted[owner]
    local listed = online.names(seen.group)
    if mine == nil or (brain:pact(bot) == nil and #brain:reserved(bot) == 0) then
        return nil
    end
    return seeking(brain, bot, seen, mine, crewmates(brain, bot, listed, owner), listed, "early")
end

local function reckon(brain, bot, mine, mates, listed)
    if brain:recall(bot, "ground") ~= nil then
        return nil
    end
    local function better(a, b)
        if b == nil then
            return a ~= nil
        end
        return a ~= nil and (a.farm > b.farm or (a.farm == b.farm and a.rate > b.rate))
    end
    local team = { mine }
    for _, member in ipairs(seek.advert(mine, mates)) do
        if member.name ~= mine.self.name then
            team[#team + 1] = seek.profile(member)
        end
    end
    local stay  = pick(brain, bot, team)
    local alone = pick(brain, bot, { mine })
    local best  = better(alone, stay) and { name = "-", found = alone } or nil
    local ours  = {}
    for _, name in ipairs(listed) do
        ours[name] = true
    end
    local own = seek.advert(mine, {})
    for _, entry in ipairs(brain:seekers(bot)) do
        if ours[entry.name] ~= true and seek.fits(own, entry.members) then
            local other = { mine }
            for _, member in ipairs(entry.members) do
                other[#other + 1] = seek.profile(member)
            end
            local found = pick(brain, bot, other)
            if better(found, stay) and better(found, best ~= nil and best.found or nil) then
                best = { name = entry.name, found = found }
            end
        end
    end
    log("debug", string.format("[crew:reckon] bot=%s stay=%s rate=%.0f farm=%.6f best=%s ground=%s rate=%.0f farm=%.6f", mine.self.name, tostring(stay ~= nil and stay.name),
        stay ~= nil and stay.rate or 0, stay ~= nil and stay.farm or 0, tostring(best ~= nil and best.name), tostring(best ~= nil and best.found.name),
        best ~= nil and best.found.rate or 0,
        best ~= nil and best.found.farm or 0))
    return best, stay
end

local function trek(brain, bot, seen, from, to, danger)
    if from.map == to.map then
        return math.abs(from.x - to.x) + math.abs(from.y - to.y)
    end
    local origin = { map = from.map, x = from.x, y = from.y, level = from.level }
    local walk   = brain:route(bot, { maps = { to.map } }, trip.detour(danger), origin)
    local known  = {}
    for _, learned in ipairs(from.spells or {}) do
        known[learned.name] = true
    end
    local detour = trip.detour(danger)
    detour.jumps = trip.jumps(known, from.mp or 0, (from.max_mp or 0) - (from.mp or 0), {}, seen.nation, combat.walk, false)
    local found  = #detour.jumps > 0 and brain:leaps(bot, { maps = { to.map } }, detour, origin) or nil
    local best   = walk ~= nil and walk.cost or nil
    for _, option in ipairs(found ~= nil and found.options or {}) do
        if best == nil or option.cost < best then
            best = option.cost
        end
    end
    return best
end

local function stake(brain, bot)
    if brain:recall(bot, "stake") == nil then
        brain:remember(bot, "stake", { items = split.count(brain:inventory(bot)), money = brain:observe(bot).money or 0 })
        if brain:recall(bot, "meet") ~= nil then
            post.share(brain, bot, "meet", nil)
        end
    end
end

local function apportion(brain, bot, seen, mine, mates, others, lead, here)
    local owner = bot:name()
    local began = brain:recall(bot, "split")
    if began == nil then
        return nil
    end
    local function over(why)
        log("debug", string.format("[crew:split] bot=%s ends why=%s", owner, why))
        brain:remember(bot, "stake", nil)
        post.share(brain, bot, "split", nil)
        return nil
    end
    if others == 0 then
        return over("alone")
    end
    local team = { mine }
    local meet = lead == owner and mine.meet or nil
    for _, member in ipairs(mates) do
        team[#team + 1] = member
        if member.self.name == lead then
            meet = member.meet
        end
    end
    if seen.now - began.at > combat.ground + (type(meet) == "table" and meet.steps * trip.pace or 0) then
        return over("late")
    end
    if mine.split == nil then
        return await("split", online.wait)
    end
    local posted = #mates >= others
    for _, member in ipairs(mates) do
        posted = posted and member.split ~= nil and member.spoils ~= nil and member.world ~= nil
    end
    if type(meet) ~= "table" then
        if lead == owner and posted then
            local spots = {}
            for _, member in ipairs(team) do
                spots[#spots + 1] = {
                    name   = member.self.name,
                    map    = member.world.map,
                    x      = member.world.x,
                    y      = member.world.y,
                    level  = member.self.level,
                    mp     = member.self.mp,
                    max_mp = member.self.max_mp,
                    spells = member.spells,
                    barred = trip.floors[member.world.map] == true,
                }
            end
            local danger     = trip.dangers(brain, bot)
            local best, slow = split.meet(spots, function(from, to)
                return trek(brain, bot, seen, from, to, danger)
            end)
            if best == nil then
                return over("apart")
            end
            log("debug", string.format("[crew:split] bot=%s meet=%.0f:%.0f,%.0f at=%s slowest=%.0f", owner, best.map, best.x, best.y, best.name, slow))
            post.share(brain, bot, "meet", { map = best.map, x = best.x, y = best.y, range = #team // 2 + 1, steps = slow, at = seen.now })
        end
        return await("split", online.wait)
    end
    local spot = bot:position()
    if meet.deals == nil then
        if here ~= meet.map or math.abs(spot[1] - meet.x) + math.abs(spot[2] - meet.y) > meet.range then
            if trip.failed(owner, "meet") then
                return over("unreached")
            elseif trip.issue(brain, bot, { issue = "meet", spot = { map = meet.map, x = meet.x, y = meet.y, range = meet.range } }) then
                return task("TRAVEL", "meet")
            end
            return await("split")
        end
        if began.closed ~= true then
            began.closed = true
            brain:remember(bot, "split", began)
            if trip.issue(brain, bot, { issue = "close" }) then
                return task("PREPARE", "close")
            end
        end
        local shares = {}
        for _, member in ipairs(team) do
            local place         = member.world
            posted              = posted and type(member.split) == "table" and member.split.closed == true and place.map == meet.map and
                math.abs(place.x - meet.x) + math.abs(place.y - meet.y) <= meet.range
            shares[#shares + 1] = { name = member.self.name, spoils = member.spoils, cash = member.cash, wants = member.self.wants }
        end
        if lead == owner and posted then
            local worth = nil
            meet.deals, worth = split.plan(shares, split.price)
            for _, share in ipairs(shares) do
                local listed = {}
                for name, count in pairs(share.spoils) do
                    listed[#listed + 1] = string.format("%s x%.0f", name, count)
                end
                table.sort(listed)
                log("debug",
                    string.format("[crew:split] bot=%s share %s cash=%.0f after=%.0f spoils=%s", owner, share.name, share.cash or 0, worth[share.name], table.concat(listed, ", ")))
            end
            for _, deal in ipairs(meet.deals) do
                local listed = {}
                for _, item in ipairs(deal.items) do
                    listed[#listed + 1] = string.format("%s x%.0f", item.name, item.count)
                end
                log("debug", string.format("[crew:split] bot=%s deal %s>%s %s", owner, deal.from, deal.to, table.concat(listed, ", ")))
            end
            log("debug", string.format("[crew:split] bot=%s deals=%d", owner, #meet.deals))
            post.share(brain, bot, "meet", meet)
        end
        return await("split", online.wait)
    end
    local done = {}
    for _, member in ipairs(team) do
        local dealt = member.dealt
        for key in pairs(type(dealt) == "table" and dealt.at == meet.at and dealt.done or {}) do
            done[tonumber(key)] = true
        end
    end
    local giver = share.offer(mates, owner, here, share.taken[owner])
    if giver ~= nil then
        share.taken[owner] = giver.gift.at
        if trip.issue(brain, bot, { issue = "accept", from = giver.self.name }) then
            return task("PREPARE", "accept")
        end
    end
    local deal, index = split.next(meet.deals, done, owner)
    if deal == nil and index == nil then
        return over("done")
    end
    if deal ~= nil and deal.from == owner and seen.dialog ~= true and trip.issue(brain, bot, { issue = "hand", deal = deal, index = index, at = meet.at }) then
        return task("PREPARE", "hand")
    end
    return await("split", online.wait)
end

local worths  = {}
local skilled = {}

local function traits(value)
    if type(value) ~= "table" then
        return tostring(value)
    end
    local parts = {}
    for key, held in pairs(value) do
        parts[#parts + 1] = tostring(key) .. "=" .. traits(held)
    end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

local function grown(mine, level, lessons, spell, outfit)
    local self = {}
    for field, value in pairs(mine.self) do
        self[field] = value
    end
    local gear = mine.gear
    if outfit ~= nil then
        local new, old = outfit.data, outfit.old or {}
        self.defense   = (self.defense or 0) - (new.defense or 0) + (old.defense or 0)
        self.max_hp    = (self.max_hp or 0) + (new.hp or 0) - (old.hp or 0)
        self.max_mp    = (self.max_mp or 0) + (new.mp or 0) - (old.mp or 0)
        self.hit       = (self.hit or 0) + (new.hit or 0) - (old.hit or 0)
        self.dam       = (self.dam or 0) + (new.bonus or 0) - (old.bonus or 0)
        gear           = { { type = outfit.type, names = { outfit.name } } }
        for _, slot in ipairs(mine.gear or {}) do
            if slot.type ~= outfit.type then
                gear[#gear + 1] = slot
            end
        end
    end
    self.class  = lesson.school(self.class, self.name)
    local stats = (growth[self.class] or {})[level]
    if stats ~= nil and (level ~= mine.self.level or self.class ~= mine.self.class) then
        self.level, self.max_hp, self.max_mp = level, stats.hp, stats.mp
        self.str, self.int, self.dex         = stats.str, stats.int, stats.dex
    end
    local spells, held = {}, {}
    for _, learned in ipairs(mine.spells or {}) do
        spells[#spells + 1] = learned
        held[learned.name]  = true
    end
    for _, name in ipairs(lessons) do
        if held[name] == nil then
            spells[#spells + 1] = { name = name, slot = 0 }
            held[name]          = true
        end
    end
    if spell ~= nil and held[spell] == nil then
        spells[#spells + 1] = { name = spell, slot = 0 }
    end
    return { self = self, spells = spells, gear = gear, world = mine.world }
end

local function rated(brain, bot, spell, purse, level, lessons, outfit)
    local mine = post.posted[bot:name()]
    if mine == nil or mine.world == nil then
        return nil
    end
    local seen  = brain:observe(bot)
    local body  = grown(mine, level or mine.self.level, lessons or {}, spell, outfit)
    local sip   = errand.sip(body.self.max_mp or 0, purse, function(name)
        return bot:item_count(name) or 0
    end)
    local with  = bodies(brain, { body })[1]
    with.sip    = sip
    local world = body.world
    local key   = string.format("%s|%s|%s|%s", bot:name(), tostring(world.map), tostring(brain:region(world.map, world.x, world.y)), traits(with))
    local found = worths[key]
    if found == nil then
        brain:yield(bot)
        local near  = reach(brain, bot, body)
        local best  = chooser.choose(chooser.crew({ with }), near, {})
        found       = { rate = best ~= nil and best.rate or 0, money = best ~= nil and best.money or 0, lap = best ~= nil and best.lap or 0, name = best ~= nil and best.name or "-" }
        worths[key] = found
        log("debug",
            string.format("[crew:lesson] bot=%s class=%s spell=%s level=%d sip=%.0f ground=%s rate=%.2f money=%.2f", bot:name(), body.self.class, spell or "-", body.self.level or 0,
                sip, found.name, found.rate, found.money))
    end
    return found
end

local function spared(brain, bot, spell, cost, purse)
    local seen = brain:observe(bot)
    return lesson.spared(lesson.school(seen.class, bot:name()), seen.beast, seen.level or 0, purse, spell, cost, function(with, level, known, money)
        return rated(brain, bot, with, money, level, known)
    end)
end

local function guess(brain, bot, seen, from, spots)
    local known = {}
    for _, learned in ipairs(from.spells or {}) do
        known[learned.name] = true
    end
    local aims  = {}
    local range = math.min(combat.sight.x, combat.sight.y)
    for index, spot in ipairs(spots) do
        aims[index] = { map = spot.map, x = spot.x, y = spot.y, range = range }
    end
    local detour = trip.detour()
    detour.jumps = trip.jumps(known, from.mp or 0, (from.max_mp or 0) - (from.mp or 0), {}, seen.nation, combat.walk, false)
    return brain:estimate(bot, aims, detour, from)
end

local function errands(brain, bot, stops)
    local seen = brain:observe(bot)
    local mine = post.posted[bot:name()]
    if mine == nil or mine.world == nil then
        return nil
    end
    local from = { map = mine.world.map, x = mine.world.x, y = mine.world.y, mp = seen.mp, max_mp = seen.max_mp, spells = mine.spells }
    local home = from
    local sum  = 0
    for _, names in ipairs(stops) do
        local spots = names and brain:npcs(bot, names) or { from }
        local best, index = guess(brain, bot, seen, names and from or home, spots)
        if best == nil then
            return nil
        end
        local at = spots[index]
        sum      = sum + best
        from     = { map = at.map, x = at.x, y = at.y, mp = seen.mp, max_mp = seen.max_mp, spells = mine.spells }
    end
    return sum * trip.pace / 1000
end

local function reachable(brain, bot)
    local mine   = post.posted[bot:name()]
    local danger = trip.dangers(brain, bot)
    if mine == nil or mine.world == nil or danger == nil then
        return {}
    end
    return reach(brain, bot, mine, danger.perilous)
end

local function sells(brain, bot, maps, names)
    for _, spot in ipairs(brain:npcs(bot, names)) do
        if maps[spot.map] ~= nil then
            return true
        end
    end
    return false
end

function lesson.gains(brain, bot, spell, cost, npcs)
    local data = require("crew.data.spells").spells[spell]
    if data == nil or data.damage == nil or (data.role ~= "STRIKE" and data.role ~= "ATTACK" and data.role ~= "AREA") then
        return true
    end
    local seen = brain:observe(bot)
    local art  = nil
    for _, entry in ipairs(tutorial.arts) do
        art = art or (entry.spell == spell and entry or nil)
    end
    local saved = spared(brain, bot, spell, cost, seen.money or 0)
    local spent = art ~= nil and errands(brain, bot, { art.start.npcs, art.seller, art.trial.npcs, false }) or npcs ~= nil and errands(brain, bot, { npcs, false }) or 0
    log("debug",
        string.format("[crew:lesson] bot=%s class=%s spell=%s level=%d saved=%.0fs trip=%.0fs", bot:name(), lesson.school(seen.class, bot:name()), spell, seen.level or 0,
            saved or -1, spent or -1))
    if saved == nil or spent == nil then
        return nil
    end
    return saved - spent
end

local valued = {}

function lesson.value(brain, bot)
    local seen  = brain:observe(bot)
    local stamp = string.format("%d:%d", seen.level or 0, #(seen.spells or {}))
    local kept  = valued[bot:name()]
    if kept == nil or kept.stamp ~= stamp then
        kept               = { stamp = stamp, rates = {} }
        valued[bot:name()] = kept
    end
    return function(name)
        local rate = kept.rates[name]
        local data = rate == nil and brain:item(name) or nil
        if data ~= nil then
            local old = { defense = 0, hp = 0, mp = 0, hit = 0, bonus = 0 }
            for _, slot in ipairs(brain:worn(bot)) do
                local worn = slot.type == data.type and slot.names[1] ~= nil and brain:item(slot.names[1]) or nil
                for stat in pairs(worn ~= nil and old or {}) do
                    old[stat] = old[stat] + (worn[stat] or 0)
                end
            end
            local found      = rated(brain, bot, nil, seen.money or 0, nil, nil, { type = data.type, name = name, data = data, old = old })
            rate             = found ~= nil and found.rate or nil
            kept.rates[name] = rate
        end
        return rate or 0
    end
end

local function outgrown(seen, school, pick, stats, sold, worth)
    local levels = growth[school] or {}
    local found  = nil
    for name, outfit in pairs(sold) do
        local data  = outfit.type == pick.type and stats(name) or nil
        local needs = data ~= nil and data.needs or {}
        if data ~= nil and errand.above(name, pick.name, stats, worth) then
            for level = math.max((seen.level or 0) + 1, needs.level or 0), found or #levels do
                local grown = levels[level] or {}
                local me    = {
                    level = level,
                    class = seen.class,
                    gender = seen.gender,
                    promotion = seen.promotion,
                    str = math.max(seen.str or 0, grown.str or 0),
                    dex = math.max(seen.dex or 0, grown.dex or 0),
                    int = math.max(seen.int or 0, grown.int or 0)
                }
                if errand.fits(needs, me) then
                    found = level
                    break
                end
            end
        end
    end
    return found
end

function lesson.dress(brain, bot, kit)
    local seen  = brain:observe(bot)
    local found = {}
    local function stats(name)
        return brain:item(name)
    end
    local school = lesson.school(seen.class, bot:name())
    local levels = growth[school] or {}
    local plain  = rated(brain, bot, nil, seen.money or 0)
    local trips  = {}
    local open   = {}
    local maps   = reachable(brain, bot)
    local sold   = {}
    local worth  = lesson.value(brain, bot)
    for name, outfit in pairs(outfits) do
        local key = table.concat(outfit.npcs, ",")
        if open[key] == nil then
            open[key] = sells(brain, bot, maps, outfit.npcs)
        end
        sold[name] = open[key] and outfit or nil
    end
    local function fare(npcs)
        local key = table.concat(npcs, ",")
        if trips[key] == nil then
            trips[key] = errands(brain, bot, { npcs, false }) or false
        end
        return trips[key] or nil
    end
    for _, picks in pairs(errand.outfits(kit, sold, seen, stats, worth)) do
        local best = nil
        for _, pick in ipairs(picks) do
            local outfit = { type = pick.type, name = pick.name, data = pick.data, old = kit[pick.type] ~= nil and stats(kit[pick.type]) or nil }
            local with   = plain ~= nil and rated(brain, bot, nil, seen.money or 0, nil, nil, outfit) or nil
            local earn   = plain ~= nil and plain.money > 0 and pick.price / plain.money or nil
            local reach  = outgrown(seen, school, pick, stats, sold, worth)
            local last   = reach or #levels
            local span   = plain ~= nil and plain.rate > 0 and levels[last] ~= nil and levels[seen.level or 0] ~= nil and
                (levels[last].exp - levels[seen.level or 0].exp) / plain.rate or nil
            local better = with ~= nil and earn ~= nil and span ~= nil and with.rate > plain.rate and span * (1 - plain.rate / with.rate) > earn
            local spent  = better and fare(pick.npcs) or nil
            local saved  = spent ~= nil and lesson.spared(school, seen.beast, seen.level or 0, seen.money or 0, pick.name, pick.price, function(changed, level, known, money)
                return rated(brain, bot, nil, money, level, known, changed ~= nil and outfit or nil)
            end, reach) or nil
            log("debug",
                string.format("[crew:gear] bot=%s slot=%s item=%s price=%d saved=%.0fs trip=%.0fs earn=%.0fs", bot:name(), pick.type, pick.name, pick.price, saved or -1, spent or -1,
                    earn or -1))
            local worth = saved ~= nil and spent ~= nil and earn ~= nil and saved - spent - earn or nil
            if worth ~= nil and worth > 0 and (best == nil or worth > best.worth) then
                best = { name = pick.name, type = pick.type, price = pick.price, npcs = pick.npcs, worth = worth }
            end
        end
        if best ~= nil then
            found[#found + 1] = best
        end
    end
    return found
end

function lesson.spares(brain, bot, cost)
    local money = brain:observe(bot).money or 0
    local whole = rated(brain, bot, nil, money)
    local saved = rated(brain, bot, nil, money - cost)
    return whole ~= nil and saved ~= nil and saved.rate >= whole.rate
end

local function decided(brain, bot)
    local owner   = bot:name()
    local courted = answered(brain, bot)
    if courted ~= nil then
        return courted
    end
    online.depart(brain, bot)
    local looked = brain:observe(bot)
    if looked.class ~= "NONE" and looked.grouping ~= true and looked.ghost ~= true and looked.dialog ~= true and trip.failed(owner, "grouping") == false
        and trip.issue(brain, bot, { issue = "grouping" }) then
        return task("PREPARE", "grouping")
    end
    local splitting = brain:recall(bot, "split") ~= nil
    local step      = splitting == false and lesson.due(brain, bot) or nil
    if step ~= nil and brain:observe(bot).dialog ~= true and trip.failed(owner, "lesson") then
        lesson.mark(brain, bot, step, true)
        step = lesson.due(brain, bot)
    end
    activity.learn(owner, step ~= nil and step.kind or false)
    if step ~= nil and brain:observe(bot).dialog ~= true and trip.issue(brain, bot, { issue = "lesson", step = step }) then
        return task("PREPARE", "lesson")
    end
    local unplanned   = online.plans[owner] == nil and brain:recall(bot, "ground") ~= nil
    local ready, held = false, false
    local trading     = false
    if unplanned == false and online.gates[owner] ~= nil and post.posted[owner] ~= nil then
        local mates = crewmates(brain, bot, online.names(brain:observe(bot).group), owner)
        trading     = share.due(trades(post.posted[owner], mates, bot:map()), owner) ~= nil or share.offer(mates, owner, bot:map(), share.taken[owner]) ~= nil
    end
    local voting = promised[owner] ~= nil and promised[owner].settled ~= true and #online.names(brain:observe(bot).group) > 1 and online.head(brain:observe(bot).group) == owner
    if unplanned == false and trading == false and voting == false then
        ready, held = online.ready(brain, bot)
    end
    if ready then
        stake(brain, bot)
        return crewing()
    end
    if held then
        return await("crew", online.pause(owner))
    end
    local seen          = brain:observe(bot)
    local here          = bot:map()
    local spot          = bot:position()
    local listed        = online.names(seen.group)
    local lead          = online.head(seen.group)
    local mates, others = crewmates(brain, bot, listed, owner)
    local death         = brain:death(bot)
    local mine          = post.build(seen, owner, bot:int(), { map = here, x = spot[1], y = spot[2] }, brain:worn(bot), others > 0, {
        corpse    = seen.ghost ~= true and death ~= nil and death.left > 0 and { map = death.map, x = death.x, y = death.y, fell = death.fell } or nil,
        servicing = brain:recall(bot, "servicing"),
        course    = brain:recall(bot, "course"),
        looted    = brain:recall(bot, "looted"),
        shared    = brain:recall(bot, "shared"),
        gift      = brain:recall(bot, "gift"),
        doing     = brain:recall(bot, "doing"),
        proposal  = brain:recall(bot, "proposal"),
        vote      = brain:recall(bot, "vote"),
        flight    = brain:recall(bot, "flight"),
    })
    mine.bottles        = share.bottles(brain:inventory(bot))
    local staked        = brain:recall(bot, "stake")
    mine.split          = brain:recall(bot, "split")
    mine.meet           = brain:recall(bot, "meet")
    mine.dealt          = brain:recall(bot, "dealt")
    if mine.split ~= nil and staked ~= nil then
        local gained      = split.spoils(staked.items, split.count(brain:inventory(bot)))
        local free, bound = split.tradable(gained, function(name)
            return (brain:item(name) or {}).trade ~= false
        end, split.price)
        mine.spoils       = free
        mine.cash         = math.max(0, (seen.money or 0) - staked.money) + bound
    end
    local swing, aimed = body.swing(mine, weapon(brain, mine.gear))
    mine.self.swing    = swing
    mine.self.flank    = body.flank(aimed)
    mine.self.sip      = errand.sip(seen.max_mp or 0, (seen.money or 0) + (tonumber(brain:recall(bot, "bank")) or 0), function(name)
        return bot:item_count(name) or 0
    end)
    mine.self.wants    = lesson.farmed(brain, bot, seen)
    local known        = {}
    for _, learned in ipairs(seen.spells or {}) do
        known[learned.name] = true
    end
    mine.self.means    = errand.means(known, function(name)
        return bot:item_count(name) or 0
    end, seen.mp or 0)
    mine.self.shut     = trip.shut(brain, bot)
    mine.self.insured  = mine.self.shut == false and errand.insured(known, tonumber(brain:recall(bot, "bank")) or 0)
    mine.self.passes   = mine.self.means and mine.self.insured
    local bought       = mine.self.means or (errand.guard(known) > 0 and (seen.money or 0) + (tonumber(brain:recall(bot, "bank")) or 0) >= errand.guard(known))
    mine.self.bare     = exposed(brain, mine)
    mine.self.bite     = errand.bite(seen.max_hp or 0, seen.money or 0, function(name)
        return bot:item_count(name) or 0
    end)
    local prior        = post.posted[owner] or {}
    mine.urge, mine.go = prior.urge, prior.go
    brain:post(bot, mine)
    post.posted[owner] = mine
    if mine.world ~= nil then
        lesson.judge(brain, bot)
    end
    if brain:recall(bot, "trading") ~= nil and seen.ghost ~= true and trip.issue(brain, bot, { issue = "unshare" }) then
        return task("PREPARE", "unshare")
    end
    local moves = brain:directed(owner)
    if type(moves) == "table" and seen.ghost ~= true then
        local failed = trip.failed(owner, "traffic")
        if moves.map ~= here or failed then
            traffic.drop(brain, owner, moves, failed and "step" or "map")
        else
            local follow = traffic.follow(moves, owner, spot[1], spot[2], {
                rooted   = traffic.rooted(mine),
                warp     = function(x, y)
                    return brain:warp_at(here, x, y) == true
                end,
                directed = function(other)
                    return brain:directed(other)
                end,
                where    = function(other)
                    return brain:ally(bot, other)
                end,
                fallen   = function(other)
                    local ally = brain:ally(bot, other)
                    return ally ~= nil and ally.percent == 0
                end,
                mob      = function(x, y)
                    for _, mob in ipairs(brain:mobs(bot) or {}) do
                        if mob.x == x and mob.y == y then
                            return true
                        end
                    end
                    return false
                end,
                stood    = function(x, y)
                    for _, tile in ipairs(brain:occupied(bot) or {}) do
                        if tile.x == x and tile.y == y then
                            return true
                        end
                    end
                    return false
                end,
            })
            if follow.moved == true then
                brain:direct(owner, moves)
            end
            if follow.kind == "cancel" then
                traffic.drop(brain, owner, moves, follow.why)
            elseif follow.kind == "done" then
                log("debug", string.format("[crew:traffic] bot=%s ends %s in %.0fms", owner, tostring(moves.id), seen.now - (moves.made or seen.now)))
                brain:direct(owner, nil)
            elseif follow.kind == "step" and trip.issue(brain, bot, { issue = "traffic", dest = { x = follow.x, y = follow.y, traffic = moves.id } }) then
                return task("TRAVEL", "traffic")
            elseif follow.kind == "wait" then
                trip.issue(brain, bot, nil)
                return hold("traffic", online.wait)
            end
        end
    end
    if death ~= nil and (death.left <= 0 or trip.failed(owner, "reclaim")) then
        brain:bury(bot, "RECOVER")
        death = nil
    end
    local fallen = seen.ghost ~= true and death ~= nil and trip.floors[death.map] ~= true and death or nil
    local wear   = seen.ghost ~= true and errand.lost(brain:worn(bot), brain:inventory(bot), brain:recall(bot, "refused") or {}, seen, function(name)
        return brain:item(name)
    end, lesson.value(brain, bot)) or nil
    local lapped = online.lapped[owner]
    if lapped ~= nil then
        online.lapped[owner], online.plans[owner], online.chosen[owner] = nil, nil, nil
        brain:remember(bot, "leg", nil)
        brain:remember(bot, "servicing", { at = seen.now, leave = true, lapped = true })
        if brain:recall(bot, "course") ~= nil then
            post.share(brain, bot, "course", nil)
        end
        log("debug", string.format("[brain:lap] bot=%s ground=%s", owner, tostring(lapped.name)))
        brain:remember(bot, "dealt", nil)
        brain:remember(bot, "reckon", others > 0 and { at = seen.now } or nil)
        if others > 0 and brain:recall(bot, "stake") ~= nil then
            brain:remember(bot, "split", { at = seen.now })
        else
            brain:remember(bot, "stake", nil)
        end
    end
    if brain:recall(bot, "servicing") == nil and brain:recall(bot, "supplied") == nil and seen.ghost ~= true then
        brain:remember(bot, "servicing", { at = seen.now })
    end
    if trip.lacking(brain, bot) then
        brain:remember(bot, "servicing", { at = seen.now, leave = true })
    end
    if seen.ghost ~= true and wear == nil and fallen == nil then
        local parting = apportion(brain, bot, seen, mine, mates, others, lead, here)
        if parting ~= nil then
            return parting
        end
    end
    if brain:recall(bot, "reckon") ~= nil and brain:recall(bot, "split") == nil and seen.ghost ~= true then
        brain:remember(bot, "reckon", nil)
        local best, stay = nil, nil
        if others > 0 then
            best, stay = reckon(brain, bot, mine, mates, listed)
        end
        local names = {}
        for _, member in ipairs(mates) do
            names[#names + 1] = member.self.name
        end
        if best ~= nil and trip.issue(brain, bot, { issue = "part", names = names, waited = stay ~= nil and stay.lap or 0 }) then
            return task("PREPARE", "part")
        end
    end
    local due, idle = false, false
    if brain:recall(bot, "split") == nil then
        due, idle = trip.due(brain, bot)
    end
    if due then
        return task("PREPARE", "trip")
    end
    if others > 0 and (bought == false or barred(mine, online.plans[owner])) and fallen == nil and wear == nil and seen.ghost ~= true and trip.failed(owner, "part") == false then
        local names = {}
        for _, member in ipairs(mates) do
            names[#names + 1] = member.self.name
        end
        if trip.issue(brain, bot, { issue = "part", names = names, waited = 0 }) then
            return task("PREPARE", "part")
        end
    end
    local servicing = brain:recall(bot, "servicing")
    if idle and brain:recall(bot, "supplied") ~= servicing.at then
        brain:remember(bot, "supplied", servicing.at)
    end
    local plan = online.plans[owner]
    if plan ~= nil and (plan.team < others + 1 or others == 0 and plan.team ~= 1) then
        online.plans[owner], online.chosen[owner] = nil, nil
        plan = nil
    end
    local skills = string.format("%d:%.0f", #(seen.spells or {}), seen.class ~= "NONE" and mine.self.sip or 0)
    if others == 0 and skilled[owner] ~= nil and skilled[owner] ~= skills and brain:recall(bot, "course") ~= nil then
        online.plans[owner], online.chosen[owner] = nil, nil
        brain:remember(bot, "leg", nil)
        post.share(brain, bot, "course", nil)
        plan = nil
    end
    skilled[owner] = skills
    local held = brain:recall(bot, "course")
    if held ~= nil and (held.team < others + 1 or others == 0 and held.team ~= 1) then
        post.share(brain, bot, "course", nil)
    end
    if lead == owner or others == 0 then
        local aimed = plan or brain:recall(bot, "course")
        for _, member in ipairs({ mine, table.unpack(mates) }) do
            if aimed ~= nil and member.self.shut == true and member.world ~= nil and reach(brain, bot, member)[aimed.floors[1]] ~= true then
                log("debug", string.format("[crew:ground] bot=%s drops %s, the passage is shut to %s", owner, tostring(aimed.name), member.self.name))
                online.plans[owner], online.chosen[owner] = nil, nil
                brain:remember(bot, "leg", nil)
                post.share(brain, bot, "course", nil)
                aimed, plan = nil, nil
            end
        end
        local kept = brain:recall(bot, "course")
        if plan == nil and kept ~= nil then
            plan = { name = kept.name, floors = kept.floors, team = others + 1, gate = kept.gate }
        end
        if plan == nil and #mates >= others and seen.ghost ~= true then
            local team = { mine }
            for _, member in ipairs(mates) do
                team[#team + 1] = member
            end
            local promise = others > 0 and promised[owner] ~= nil and promised[owner].name or nil
            local found   = promise ~= nil and pick(brain, bot, team, brain:recall(bot, "ground"), promise) or nil
            found         = found or pick(brain, bot, team, brain:recall(bot, "ground"))
            plan          = found ~= nil and course(brain, found, others + 1) or nil
            if plan ~= nil then
                local from   = { map = here, x = spot[1], y = spot[2], level = seen.level, spells = seen.spells, mp = seen.mp, max_mp = seen.max_mp }
                local danger = trip.dangers(brain, bot)
                for _, gate in ipairs(online.musters(brain, plan)) do
                    local cost = trek(brain, bot, seen, from, { map = gate, x = spot[1], y = spot[2] }, danger)
                    if cost ~= nil and (plan.trek == nil or cost < plan.trek) then
                        plan.gate, plan.trek = gate, cost
                    end
                end
            end
            log("debug",
                string.format("[crew:ground] bot=%s team=%d ground=%s depth=%s rate=%.0f farm=%.6f commute=%.0f lap=%.0f crowd=%.2f", owner, others + 1,
                    tostring(found ~= nil and found.name),
                    tostring(found ~= nil and found.depth), found ~= nil and found.rate or 0, found ~= nil and found.farm or 0, found ~= nil and found.commute or 0,
                    found ~= nil and found.lap or 0,
                    found ~= nil and found.crowd or 0))
            if plan == nil and others > 0 then
                local names = {}
                for _, member in ipairs(mates) do
                    names[#names + 1] = member.self.name
                end
                if trip.issue(brain, bot, { issue = "part", names = names, waited = 0 }) then
                    return task("PREPARE", "part")
                end
            end
        end
        online.plans[owner] = plan
        local promise       = promised[owner]
        if others == 0 then
            promised[owner] = plan ~= nil and { name = plan.name } or nil
            if brain:recall(bot, "proposal") ~= nil then
                post.share(brain, bot, "proposal", nil)
            end
        elseif promise ~= nil and plan ~= nil and seen.ghost ~= true and (promise.settled ~= true or promise.roster ~= lineup(mine, mates)) then
            local team = { mine }
            for _, member in ipairs(mates) do
                team[#team + 1] = member
            end
            promise.roster  = lineup(mine, mates)
            promise.settled = nil
            local asked     = brain:recall(bot, "proposal")
            if asked == nil then
                local free  = pick(brain, bot, team, brain:recall(bot, "ground"))
                local fixed = pick(brain, bot, team, brain:recall(bot, "ground"), promise.name)
                if free ~= nil and free.name ~= promise.name and free.rate > (fixed ~= nil and fixed.rate or 0) then
                    post.share(brain, bot, "proposal", { ground = free.name, at = seen.now })
                else
                    promise.settled = true
                end
            else
                local agreed, refused = 0, false
                for _, member in ipairs(mates) do
                    local vote = type(member.vote) == "table" and member.vote or nil
                    if vote ~= nil and vote.at == asked.at and vote.agree == true then
                        agreed = agreed + 1
                    elseif vote ~= nil and vote.at == asked.at then
                        refused = true
                    end
                end
                if refused or agreed >= others then
                    local moved = refused == false and agreed >= others
                    log("debug", string.format("[crew:propose] bot=%s from=%s to=%s agreed=%d of=%d moved=%s", owner, promise.name, asked.ground, agreed, others, tostring(moved)))
                    if moved then
                        promise.name         = asked.ground
                        online.plans[owner]  = nil
                        online.chosen[owner] = nil
                        post.share(brain, bot, "course", nil)
                    end
                    promise.settled = true
                    post.share(brain, bot, "proposal", nil)
                end
            end
        end
    else
        local asked = nil
        for _, member in ipairs(mates) do
            if member.self.name == lead and type(member.proposal) == "table" then
                asked = member.proposal
            end
        end
        local voted = brain:recall(bot, "vote")
        if asked ~= nil and (voted == nil or voted.at ~= asked.at) then
            local team = { mine }
            for _, member in ipairs(mates) do
                local stripped = {}
                for key, value in pairs(member) do
                    stripped[key] = value
                end
                stripped.self = {}
                for key, value in pairs(member.self) do
                    stripped.self[key] = value
                end
                stripped.self.wants = nil
                team[#team + 1]     = stripped
            end
            local current = online.plans[owner]
            local after   = pick(brain, bot, team, nil, asked.ground)
            local before  = current ~= nil and pick(brain, bot, team, nil, current.name) or nil
            local agree   = after ~= nil and after.farm >= (before ~= nil and before.farm or 0)
            log("debug", string.format("[crew:vote] bot=%s to=%s agree=%s farm=%.6f was=%.6f", owner, asked.ground, tostring(agree), after ~= nil and after.farm or 0,
                before ~= nil and before.farm or 0))
            post.share(brain, bot, "vote", { at = asked.at, agree = agree })
        end
        local posted = nil
        for _, member in ipairs(mates) do
            if member.self.name == lead and type(member.course) == "table" then
                posted = member.course
            end
        end
        plan = posted ~= nil and { name = posted.name, floors = posted.floors, team = others + 1, gate = posted.gate } or nil
        if (plan ~= nil and plan.name) ~= (online.plans[owner] ~= nil and online.plans[owner].name) then
            log("debug", string.format("[crew:follow] bot=%s lead=%s ground=%s", owner, tostring(lead), tostring(plan ~= nil and plan.name)))
        end
        online.plans[owner] = plan
    end
    online.stale[owner] = nil
    online.settle(brain, bot)
    plan         = online.plans[owner]
    local chosen = plan ~= nil and online.chosen[owner] or nil
    local inside = chosen ~= nil and chosen[here] == true
    local gate   = plan ~= nil and inside == false and online.gate(brain, bot, { plan.floors[1] }) or nil
    local spot   = gate ~= nil and online.door(brain, bot, bot:position()[1], bot:position()[2]) or nil
    local node   = activity.outside(owner, {
        dead     = seen.ghost == true,
        dropped  = fallen ~= nil,
        bare     = wear ~= nil,
        ground   = plan ~= nil,
        crew     = others == 0 and plan == nil and "seeking",
        short    = servicing ~= nil and brain:recall(bot, "supplied") ~= servicing.at,
        place    = inside and "floor" or (gate ~= nil and "gate" or "outside"),
        gathered = gate ~= nil and online.gathered(brain, bot),
        door     = spot ~= nil and spot.gap <= spot.range,
        onward   = gate ~= nil,
    }, "decide")
    if seen.ghost == true then
        if online.rejoin(brain, bot, inside and others > 0 and voting == false and chosen or nil) then
            stake(brain, bot)
            trip.issue(brain, bot, nil)
            return crewing()
        end
        if plan == nil and lead ~= owner and peer.leads(mates, lead, here) then
            trip.issue(brain, bot, nil)
            return hold("plan")
        end
        if trip.issue(brain, bot, { issue = "revive" }) then
            return task("DEAD", "revive")
        end
        return hold("dead")
    end
    if seen.dialog ~= true and #brain:prey(bot) == 0 then
        if node == "recover/reclaim" and trip.issue(brain, bot, { issue = "reclaim", fallen = fallen }) then
            return task("PREPARE", "reclaim")
        elseif node == "recover/equip" and trip.issue(brain, bot, { issue = "equip", wear = wear }) then
            return task("PREPARE", "equip")
        end
    end
    local odd = peer.strangers(mine, mates)
    if #odd > 0 and trip.issue(brain, bot, { issue = "part", names = odd, waited = 0 }) then
        return task("PREPARE", "part")
    end
    if plan ~= nil then
        brain:occupy(bot, plan.floors[1], 1 / (others + 1))
    end
    if others == 0 then
        local courting = seeking(brain, bot, seen, mine, mates, listed)
        if courting ~= nil then
            return courting
        end
    end
    if plan == nil then
        online.floors[owner], online.gates[owner] = nil, nil
        trip.issue(brain, bot, nil)
        return hold("plan")
    end
    if inside then
        online.floors[owner], online.gates[owner] = chosen, nil
        if servicing ~= nil then
            brain:remember(bot, "servicing", nil)
        end
        stake(brain, bot)
        trip.issue(brain, bot, nil)
        if voting == false and online.ready(brain, bot) then
            return crewing()
        end
        return await("floor", online.pause(owner))
    end
    online.floors[owner] = chosen
    if gate ~= nil then
        local fresh         = online.gates[owner] == nil
        online.gates[owner] = here
        trip.failed(owner, "accept")
        local deal  = seen.dialog ~= true and online.gathered(brain, bot, true) and share.due(trades(mine, mates, here), owner) or nil
        local giver = share.offer(mates, owner, here, share.taken[owner])
        if giver ~= nil then
            share.taken[owner] = giver.gift.at
            if trip.issue(brain, bot, { issue = "accept", from = giver.self.name }) then
                return task("PREPARE", "accept")
            end
        elseif deal ~= nil and deal.from == owner then
            if trip.failed(owner, "share") == false and trip.issue(brain, bot, { issue = "share", deal = deal }) then
                return task("PREPARE", "share")
            end
            return hold("share")
        elseif deal ~= nil then
            return hold("share")
        end
        local waiting = node == "hunt/ready/wait" or ((node == "hunt/ready/muster" or node == "hunt/ready/service") and spot ~= nil and spot.gap <= spot.range)
        local keep    = waiting and spot ~= nil and online.keep(brain, bot, owner, seen) or nil
        local item    = keep ~= nil and glean(brain, bot, seen, spot, keep) or nil
        if item ~= nil and trip.issue(brain, bot, { issue = "glean", spot = { map = bot:map(), x = item.x, y = item.y, range = 0 }, keep = keep }) then
            return task("PREPARE", "glean")
        end
        if (node == "hunt/ready/muster" or node == "hunt/ready/service") and spot ~= nil and spot.gap > spot.range then
            if trip.failed(owner, "muster") then
                return hold("balked")
            elseif trip.issue(brain, bot, { issue = "muster", spot = spot }) then
                lesson.depart(brain, bot)
                return task("TRAVEL", "muster")
            end
            return hold("idle")
        elseif node == "hunt/ready/wait" or node == "hunt/ready/service" then
            if trip.await(brain, bot, "gathered", "enter") then
                return await("gate")
            end
            return await("gate", online.pause(owner))
        elseif fresh and voting == false and online.ready(brain, bot) then
            return crewing()
        else
            return await("gate", online.pause(owner))
        end
    end
    online.gates[owner] = nil
    if lead == owner then
        local courting = seeking(brain, bot, seen, mine, mates, listed)
        if courting ~= nil then
            return courting
        end
    end
    if trip.failed(owner, "muster") then
        return hold("balked")
    end
    local gates, first = online.entrances(brain, bot)
    local short        = {}
    for _, map in ipairs(gates) do
        short[map] = true
    end
    if first ~= nil and trip.issue(brain, bot, { issue = "muster", first = first, short = short }) then
        lesson.depart(brain, bot)
        return task("TRAVEL", "muster")
    end
    return hold("idle")
end

function M.court(brain, bot)
    local seen   = brain:observe(bot)
    local mine   = post.posted[bot:name()]
    local listed = online.names(seen.group)
    if mine == nil or #listed > 1 then
        return false
    end
    seeking(brain, bot, seen, mine, {}, listed, "afoot")
    local pact = brain:pact(bot)
    local wait = pact ~= nil and pact.held ~= true and math.max(0, trip.reply - pact.age) or nil
    return (pact ~= nil and pact.held == true) or #brain:reserved(bot) > 0, wait
end

function M.decide(brain, bot)
    local owner       = bot:name()
    advertised[owner] = nil
    local decision    = decided(brain, bot)
    local doing       = { state = decision.state, task = decision.task, reason = decision.reason, gate = online.gates[owner] }
    local prior       = brain:recall(bot, "doing") or {}
    if prior.state ~= doing.state or prior.task ~= doing.task or prior.reason ~= doing.reason or prior.gate ~= doing.gate then
        post.share(brain, bot, "doing", doing)
    end
    local listed = online.names(brain:observe(bot).group)
    if advertised[owner] == nil and #listed > 1 then
        brain:seek(bot, listed)
        posted[owner] = nil
        if brain:pact(bot) == nil or brain:pact(bot).held ~= true then
            brain:forsake(bot)
        end
    end
    return decision
end

return M
