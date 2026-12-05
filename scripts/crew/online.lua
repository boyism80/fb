local combat   = require("crew.data.combat")
local errand   = require("crew.errand")
local field    = require("crew.field")
local hands    = require("crew.hands")
local hunting  = require("crew.data.hunting")
local job      = require("crew.data.job")
local lap      = require("crew.lap")
local learning = require("crew.data.learning")
local loot     = require("crew.loot")
local legs     = require("crew.legs")
local magic    = require("crew.data.spells")
local items    = require("crew.data.items")
local state    = require("crew.state")
local tactics  = require("crew.tactics")
local activity = require("crew.activity")

local M = {}

M.lag      = 100
M.tick     = 20
M.wait     = state.new().pace
M.fields   = {}
M.arenas   = {}
M.floors   = {}
M.chosen   = {}
M.plans    = {}
M.felled   = {}
M.books    = {}
M.beside   = {}
M.links    = {}
M.carried  = {}
M.scouts   = {}
M.lapped   = {}
M.passes   = {}
M.kept     = {}
M.gates    = {}
M.cursed   = {}
M.hexes    = {}
M.stuck    = {}
M.fell     = {}
M.cooling  = {}
M.hauls    = {}
M.stale    = {}
M.unraised = {}
M.asked    = {}
M.bare     = {}

local grounds = {}
for _, bundle in ipairs(hunting.bundles) do
    for _, floor in ipairs(bundle.floors) do
        grounds[floor.map] = true
    end
end

local function ground(brain, map, rooted)
    local fields = rooted and M.arenas or M.fields
    local found  = fields[map]
    if found == nil then
        local grid = brain:grid(map)
        if grid == nil then
            return nil
        end
        local shut = {}
        for index = 1, grid.width * grid.height do
            shut[index] = (grid.blocked:byte(index) ~= 0 or grid.warped:byte(index) ~= 0) and "\1" or "\0"
        end
        local hunted, exits = {}, {}
        for _, floors in pairs(M.chosen) do
            for floor in pairs(floors) do
                hunted[floor] = true
            end
        end
        for _, warp in ipairs(rooted and {} or grid.warps or {}) do
            table.insert(exits, { x = warp.x, y = warp.y, safe = hunted[warp.dest] ~= true and grounds[warp.dest] ~= true, dest = warp.dest })
        end
        found       = field.new({ width = grid.width, height = grid.height, blocked = table.concat(shut), collisions = grid.collisions, exits = exits })
        fields[map] = found
    end
    return found
end

local function names(text)
    local found, first = {}, true
    for line in string.gmatch(text or "", "[^\n]+") do
        local name = first == false and string.match(line, "^%s+%*?%s*(%S+)%s*$") or nil
        if name ~= nil then
            table.insert(found, name)
        end
        first = false
    end
    return found
end

M.names = names

local function head(text)
    local lead = nil
    for line in string.gmatch(text or "", "[^\n]+") do
        if string.find(line, "*", 1, true) ~= nil then
            lead = string.match(line, "^%s+%*?%s*(%S+)%s*$") or lead
        end
    end
    return lead
end

M.head = head

local function adopt(name, plan)
    local floors = {}
    for _, map in ipairs(plan.floors) do
        floors[map] = true
    end
    M.plans[name], M.chosen[name] = plan, floors
end

local potions = {}
for name, item in pairs(items) do
    if type(item) == "table" and (item.mp or 0) > 0 and (item.hp or 0) <= 0 then
        table.insert(potions, name)
    end
end

local function drinks(bot, member)
    member.stock = {}
    for _, name in ipairs(potions) do
        local count = bot:item_count(name)
        if count ~= nil and count > 0 then
            member.stock[name] = count
        end
    end
end

local function wear(member, now, buffs, left, base)
    member.buffs = {}
    local timed  = {}
    for _, name in ipairs(buffs or {}) do
        timed[name] = (left or {})[name] or 3600000
    end
    for name, ms in pairs(left or {}) do
        timed[name] = ms
    end
    local worn = {}
    for _, name in ipairs(buffs or {}) do
        worn[name] = true
    end
    for name, ms in pairs(timed) do
        local spell = magic.spells[name]
        if member.spells[name] ~= nil and spell ~= nil and spell.delay ~= nil then
            if worn[name] and spell.buff_time ~= nil then
                member.buffs[name] = base + ms
                member.ready[name] = base + ms + (spell.delay - spell.buff_time) * 1000
            else
                member.ready[name] = math.max(member.ready[name] or 0, base + ms)
            end
        elseif base + ms > now then
            member.buffs[name] = base + ms
        end
    end
end

local function drift(member, ally, now, patience, me)
    local claim   = member.claim
    local adrift  = member.adrift or {}
    member.adrift = adrift
    if claim == nil or math.abs(claim.x - ally.x) + math.abs(claim.y - ally.y) <= 2 then
        adrift[me.name] = nil
        return
    end
    local since = adrift[me.name]
    if since == nil or since.x ~= ally.x or since.y ~= ally.y then
        adrift[me.name] = { at = now, x = ally.x, y = ally.y, told = false }
        return
    end
    if now - since.at >= patience and since.told == false then
        since.told = true
        log("debug", string.format("[crew] drift name=%s by=%s at=%.0f,%.0f seen=%.0f,%.0f claims=%.0f,%.0f claimed=%.0fms ago", member.name,
            me.name, me.x, me.y, ally.x, ally.y, claim.x, claim.y, now - (claim.at or now)))
    end
end

local function mate(crew, entry, now)
    local profile                = entry.profile
    local member                 = state.member(crew, entry.name)
    local own                    = profile.self
    member.max_hp, member.max_mp = own.max_hp or 0, own.max_mp or 0
    member.hp, member.mp         = own.hp or 0, own.mp or 0
    member.phydef                = own.phydef or 0
    member.dead                  = own.ghost == true
    member.stock                 = member.stock or {}
    local world                  = profile.world or {}
    member.x, member.y           = world.x or member.x, world.y or member.y
    member.claim                 = world.x ~= nil and { x = world.x, y = world.y, at = profile.now } or nil
    member.spells                = {}
    for _, learned in ipairs(profile.spells or {}) do
        member.spells[learned.name] = learned.slot
    end
    member.short  = profile.short == true
    member.looted = profile.looted or 0
    member.roomy  = type(profile.bag) ~= "table" or (profile.bag.capacity or 0) > (profile.bag.used or 0)
    member.told   = profile.leaving
    wear(member, now, profile.buffs, profile.buff_left, profile.now or now)
end

local function links(brain)
    return function(map)
        local found = M.links[map]
        if found == nil then
            found      = {}
            local grid = brain:grid(map)
            for _, warp in ipairs(grid ~= nil and grid.warps or {}) do
                found[#found + 1] = warp.dest
            end
            M.links[map] = found
        end
        return found
    end
end

M.reach = links

local ranks = {}
for _, bundle in ipairs(hunting.bundles) do
    for _, floor in ipairs(bundle.floors) do
        ranks[floor.map] = math.max(ranks[floor.map] or 0, floor.rank or 0)
    end
end

function M.rank(map)
    return ranks[map]
end

function M.through(brain, floors)
    local key   = table.concat(floors, ",")
    local found = M.passes[key]
    if found == nil then
        found = lap.through(links(brain), floors, function(map)
            return ranks[map]
        end)
        M.passes[key] = found
    end
    return found
end

local function course(brain, bot, crew, map)
    local plan                                    = M.plans[bot:name()]
    local gate                                    = M.gates[bot:name()]
    crew.onward, crew.route, crew.plan, crew.gate = nil, nil, nil, nil
    crew.passing, crew.beyond                     = nil, nil
    crew.last                                     = plan ~= nil and M.owns(brain, bot) == false
    local haul                                    = M.hauls[bot:name()]
    if haul ~= nil and M.owns(brain, bot) == false and (haul.set[map] == true or haul.gate == map) then
        local inside = { [haul.gate] = true, [haul.stop] = true }
        local maps   = {}
        for _, floor in ipairs(haul.floors) do
            inside[floor]   = true
            maps[#maps + 1] = floor
        end
        maps[#maps + 1] = haul.stop
        crew.plan, crew.passing, crew.beyond, crew.last = { name = "haul", floors = haul.floors }, true, haul.stop, false
        if haul.gate == map then
            local first = haul.floors[1]
            crew.gate   = true
            crew.onward = { map = first, target = first }
            crew.route  = function(target)
                return target == first and first or nil
            end
            return inside
        end
        local reach = links(brain)
        crew.route  = function(target)
            return lap.hop(reach, maps, map, target)
        end
        local hop   = crew.route(haul.stop)
        crew.onward = hop ~= nil and { map = hop, target = haul.stop } or nil
        return inside
    end
    if plan == nil or M.owns(brain, bot) then
        return {}
    end
    local inside = {}
    for _, floor in ipairs(plan.floors) do
        inside[floor] = true
    end
    if gate == map and inside[map] == nil then
        local first                     = plan.floors[1]
        crew.plan, crew.gate, crew.last = plan, true, false
        crew.onward                     = { map = first, target = first }
        crew.route                      = function(target)
            return target == first and first or nil
        end
        return inside
    end
    if gate ~= nil then
        inside[gate] = true
    end
    if plan.open == true then
        crew.last = false
        return inside
    end
    if #plan.floors < 2 then
        return inside
    end
    local reach  = links(brain)
    crew.plan    = plan
    crew.route   = function(target)
        return lap.hop(reach, plan.floors, map, target)
    end
    local target = lap.onward(plan, map, brain:recall(bot, "leg"), crew.route)
    local hop    = target ~= nil and crew.route(target) or nil
    crew.onward  = hop ~= nil and { map = hop, target = target } or nil
    crew.last    = target == nil
    return inside
end

local function muster(brain, bot, crew, me, seen, map, now)
    me.spells = {}
    for _, learned in ipairs(seen.spells or {}) do
        me.spells[learned.name] = learned.slot
    end
    drinks(bot, me)
    local carried = M.carried[me.name] or {}
    M.carried[me.name] = carried
    for item in pairs(me.stock) do
        carried[item] = true
    end
    me.short         = errand.short(carried, me.stock, seen.money or 0)
    local stuck      = M.stuck[me.name] or {}
    M.stuck[me.name] = stuck
    local taken      = brain:recall(bot, "looted")
    me.looted        = type(taken) == "number" and taken or 0
    local lying      = brain:items(bot)
    local death      = brain:death(bot)
    local fallen     = death ~= nil and death.map == map and death or nil
    if fallen ~= nil and me.dead then
        M.fell[me.name] = { map = map, x = me.x, y = me.y, age = fallen.age }
    end
    local fell = M.fell[me.name]
    if fallen ~= nil and fell ~= nil and fell.map == map then
        fallen.x, fallen.y = fell.x, fell.y
    end
    if fallen ~= nil and me.dead == false then
        local left = fallen.left > 0 and (me.x ~= fallen.x or me.y ~= fallen.y)
        for _, item in ipairs(lying) do
            left = left or (fallen.left > 0 and item.x == fallen.x and item.y == fallen.y and stuck[item.oid] == nil)
        end
        if left == false then
            brain:bury(bot, "RECOVER")
            fallen = nil
        end
    end
    if me.dead or fallen ~= nil then
        M.bare[me.name] = true
    end
    me.wear = nil
    if M.bare[me.name] == true and me.dead == false then
        me.wear = errand.lost(brain:worn(bot), brain:inventory(bot), brain:recall(bot, "refused") or {}, seen.level or 0, function(name)
            return brain:item(name)
        end)
        if me.wear == nil and fallen == nil then
            M.bare[me.name] = nil
        end
    end
    me.piles = {}
    if #lying > 0 then
        local kept = M.kept[me.name]
        if kept == nil or kept.class ~= seen.class or kept.level ~= seen.level or kept.spells ~= #(seen.spells or {}) then
            local known = {}
            for _, learned in ipairs(seen.spells or {}) do
                known[learned.name] = true
            end
            kept = {
                class = seen.class,
                level = seen.level,
                spells = #(seen.spells or {}),
                keep = errand.keep(learning[seen.class], known, seen.level or 0, seen.class == "NONE" and job.offering or nil)
            }
            M.kept[me.name] = kept
        end
        local bag, rooms = brain:inventory(bot), {}
        me.piles         = loot.piles(lying, kept.keep, function(item)
            local left = rooms[item]
            if left == nil then
                left        = loot.room(bag, seen.bag or 0, seen.capacity or 0, item)
                rooms[item] = left
            end
            return left
        end, stuck, fallen)
    end
    local scout = M.scouts[me.name]
    if scout == nil or scout.map ~= map then
        scout             = { map = map, since = now, scouted = {} }
        M.scouts[me.name] = scout
    end
    crew.scouted, crew.entered = scout.scouted, scout.since
    local present              = { [me.name] = true }
    local beside               = M.beside[me.name] or {}
    M.beside[me.name]          = beside
    local listed               = names(seen.group)
    local absent               = 0
    local changed              = crew.orders[me.name] == nil
    local inside               = course(brain, bot, crew, map)
    local caller               = me.name
    for _, other in ipairs(listed) do
        caller = other < caller and other or caller
    end
    crew.called = nil
    local open  = M.plans[me.name]
    local lead  = open ~= nil and open.open == true and head(seen.group) or nil
    if lead == me.name then
        M.settle(brain, bot)
    end
    for _, entry in ipairs(brain:roster(bot, listed)) do
        local profile = entry.profile
        if entry.name == lead and entry.name ~= me.name and type(profile) == "table" and lap.course(open, nil, profile.course, false, false) ~= nil then
            adopt(me.name, profile.course)
        end
        if entry.name == caller and crew.gate == true and crew.passing ~= true and type(profile) == "table" and type(profile.haul) == "table" then
            crew.called = true
        end
        if entry.name ~= me.name and entry.map == map and type(profile) == "table" and type(profile.self) == "table" then
            changed = changed or crew.members[entry.name] == nil
            mate(crew, entry, now)
            crew.members[entry.name].away      = nil
            crew.members[entry.name].elsewhere = nil
            crew.members[entry.name].out       = nil
            if entry.name == crew.lead then
                crew.signal = profile.firing == true
            end
            for oid, record in pairs(crew.dealt) do
                record[entry.name] = nil
                if next(record) == nil then
                    crew.dealt[oid] = nil
                end
            end
            for key, amount in pairs(type(profile.dealt) == "table" and profile.dealt or {}) do
                local oid = tonumber(key)
                if oid ~= nil and crew.mobs[oid] ~= nil and type(amount) == "number" then
                    crew.dealt[oid]             = crew.dealt[oid] or {}
                    crew.dealt[oid][entry.name] = amount
                end
            end
            for key, spells in pairs(type(profile.hexes) == "table" and profile.hexes or {}) do
                local oid = tonumber(key)
                for _, ends in pairs(type(spells) == "table" and spells or {}) do
                    if oid ~= nil and ends > (M.cursed[oid] or 0) then
                        M.cursed[oid] = ends
                    end
                end
            end
            present[entry.name] = true
            beside[entry.name]  = now
        elseif entry.name ~= me.name and inside[entry.map] == true and type(profile) == "table" and type(profile.self) == "table" and
            profile.self.ghost ~= true and (profile.task == "CREW" or entry.map == crew.beyond) then
            changed = changed or crew.members[entry.name] == nil
            mate(crew, entry, now)
            crew.members[entry.name].claim     = nil
            crew.members[entry.name].elsewhere = entry.map
            present[entry.name]                = true
            beside[entry.name]                 = now
        elseif entry.name ~= me.name and type(profile) == "table" and type(profile.self) == "table" and profile.self.ghost == true then
            changed = changed or crew.members[entry.name] == nil
            mate(crew, entry, now)
            crew.members[entry.name].claim = nil
            crew.members[entry.name].away  = true
            present[entry.name]            = true
        end
    end
    for _, listed_name in ipairs(listed) do
        local known = crew.members[listed_name]
        if present[listed_name] ~= nil then
            present[listed_name] = true
        elseif known ~= nil and (known.out == true or crew.leaving ~= nil) then
            known.out, known.elsewhere, known.claim = true, 0, nil
            present[listed_name]                    = true
        elseif now - (beside[listed_name] or -math.huge) < crew.pace * crew.horizon then
            present[listed_name] = true
        else
            absent = absent + 1
        end
    end
    crew.absent = absent
    for name, member in pairs(crew.members) do
        if present[name] ~= true and member.away ~= true and member.dead == true then
            log("debug", string.format("[crew] bot=%s away=%s", me.name, name))
            member.away, member.claim = true, nil
        end
    end
    if changed then
        crew.orders   = {}
        crew.assigned = false
    end
end

function M.look(brain, bot, crew)
    local t0         = clock()
    local seen       = brain:observe(bot)
    local t1         = clock()
    local map        = bot:map()
    local here       = bot:position()
    local now        = seen.now
    crew.now         = now
    local me         = state.member(crew, bot:name())
    me.x, me.y       = here[1], here[2]
    me.hp, me.max_hp = seen.hp, seen.max_hp
    me.mp, me.max_mp = seen.mp, seen.max_mp
    me.dead          = seen.ghost == true
    me.phydef        = seen.phydef or 0
    me.oid           = bot:oid()
    if now - (crew.mustered or 0) >= crew.pace * 2 then
        crew.mustered = now
        muster(brain, bot, crew, me, seen, map, now)
    end
    wear(me, now, seen.buffs, seen.buff_left, now)
    local cooling      = M.cooling[me.name] or {}
    M.cooling[me.name] = cooling
    for spell, at in pairs(cooling) do
        if at > (me.ready[spell] or 0) then
            me.ready[spell] = at
        end
    end
    for spell, at in pairs(me.ready) do
        cooling[spell] = at > now and at or nil
    end
    local t2 = clock()
    for name, member in pairs(crew.members) do
        local ally = name ~= me.name and brain:ally(bot, name) or nil
        if ally ~= nil then
            member.x, member.y, member.oid = ally.x, ally.y, ally.oid
            if ally.percent ~= member.percent then
                member.percent = ally.percent
                member.hp      = member.max_hp * ally.percent // 100
            end
            drift(member, ally, now, crew.pace * crew.horizon // 2, me)
        end
    end
    local t3    = clock()
    local found = {}
    for _, sight in ipairs(brain:prey(bot)) do
        local oid   = sight.oid
        local mob   = crew.mobs[oid]
        local speed = sight.speed or 1000
        if mob == nil then
            mob = { oid = oid, period = speed, acted = sight.acted or (now - speed) }
        end
        crew.mobs[oid] = tactics.reached(crew, sight.x, sight.y) and mob or nil
        if sight.acted ~= nil and sight.acted ~= mob.acted then
            local gap = sight.acted - mob.acted
            if gap > 0 and gap < 2 * speed then
                mob.period = gap
            end
            mob.acted = sight.acted
        end
        mob.x, mob.y = sight.x, sight.y
        mob.max_hp   = sight.hp or 0
        mob.hp       = math.floor(mob.max_hp * (sight.ratio or 1))
        mob.damage   = sight.damage or 0
        mob.cursed   = (M.cursed[oid] or 0) > now
        found[oid]   = crew.mobs[oid] ~= nil or nil
    end
    for oid, mob in pairs(crew.mobs) do
        if found[oid] == nil then
            local near = math.abs(mob.x - me.x) < combat.sight.x and math.abs(mob.y - me.y) < combat.sight.y
            if near then
                M.felled[me.name] = (M.felled[me.name] or 0) + 1
            end
            if field.sees(crew.field, me.x, me.y, mob.x, mob.y) or tactics.sought(crew, oid) == false then
                crew.mobs[oid]  = nil
                crew.dealt[oid] = nil
                M.cursed[oid]   = nil
                if M.hexes[me.name] ~= nil then
                    M.hexes[me.name][tostring(oid)] = nil
                end
            end
        end
    end
    local t4 = clock()
    state.occupy(crew)
    local width = crew.field.width
    for _, other in ipairs(brain:occupied(bot)) do
        local key = other.y * width + other.x
        if crew.taken[key] == nil then
            crew.taken[key] = other
        end
    end
    local t5      = clock()
    local parts   = crew.parts or { observe = 0, muster = 0, ally = 0, mobs = 0, taken = 0 }
    crew.parts    = parts
    parts.observe = parts.observe + (t1 - t0)
    parts.muster  = parts.muster + (t2 - t1)
    parts.ally    = parts.ally + (t3 - t2)
    parts.mobs    = parts.mobs + (t4 - t3)
    parts.taken   = parts.taken + (t5 - t4)
    return me, seen
end

function M.crewed(crew)
    local rising = crew.rising or {}
    local lead   = crew.lead ~= nil and crew.members[crew.lead] or nil
    if lead == nil or (lead.dead == true and rising[crew.lead] == nil) then
        return false
    end
    for _, name in ipairs(crew.healers or {}) do
        if crew.members[name] ~= nil and (crew.members[name].dead ~= true or rising[name] ~= nil) then
            return true
        end
    end
    return false
end

local function fresh(brain, map, rooted)
    local floor = ground(brain, map, rooted)
    if floor == nil then
        return nil
    end
    local crew  = state.new(floor)
    crew.margin = M.lag
    return crew
end

local idled = {}
local rests = {}
local seens = {}
local notes = {}

local function stamp(crew)
    local total = 0
    for _, member in pairs(crew.members) do
        total = total + member.x * 73856093 + member.y * 19349663 + member.hp * 3 + member.mp + (member.dead and 1 or 0)
    end
    return total
end

function M.pause(name)
    return rests[name] ~= nil and 0 or M.wait
end

local function idle(name, crewing, why)
    if crewing == "always" and idled[name] ~= why then
        idled[name] = why
        log("debug", string.format("[crew] %s idle=%s", name, why))
    end
    return false
end

function M.owns(brain, bot)
    local name = bot:name()
    return brain:recall(bot, "crewing") == "always" and (M.plans[name] == nil or (M.chosen[name] or {})[bot:map()] == true)
end

local function parting(crew, name, now)
    local scout = M.scouts[name]
    if crew.leaving == nil or scout == nil then
        return nil
    end
    scout.decided = scout.decided or now
    return { why = crew.leaving, at = scout.decided }
end

local function ledger(brain, bot, me, action, now)
    local book = M.books[me.name]
    if book == nil or now - book.checked >= 2000 then
        local asked = brain:recall(bot, "ledger")
        local since = type(asked) == "table" and asked.since or nil
        if book == nil or book.since ~= since then
            book = { since = since, strikes = 0, uses = {} }
        end
        book.checked     = now
        M.books[me.name] = book
    end
    if book.since == nil then
        return
    end
    local name  = action.kind == "swing" and "SWING" or action.spell or action.item
    local spell = magic.spells[action.spell or ""]
    if name ~= nil then
        book.uses[name] = (book.uses[name] or 0) + 1
    end
    if spell ~= nil and spell.role == "STRIKE" then
        book.strikes = book.strikes + 1
    end
    if book.published == nil or now - book.published >= 2000 then
        book.published = now
        brain:remember(bot, "ledger", { since = book.since, kills = M.felled[me.name] or 0, strikes = book.strikes, strike_hp = 0, cast = 0, damage = 0, uses = book.uses })
    end
end

local function announce(brain, bot, crew, me, seen, now)
    local buffs = {}
    for _, name in ipairs(seen.buffs or {}) do
        buffs[#buffs + 1] = name
    end
    local dealt = {}
    for oid, record in pairs(crew.dealt) do
        dealt[tostring(oid)] = record[me.name]
    end
    brain:post(bot, {
        self = { hp = me.hp, max_hp = me.max_hp, mp = me.mp, max_mp = me.max_mp, phydef = me.phydef, ghost = me.dead },
        spells = seen.spells,
        buffs = buffs,
        buff_left = seen.buff_left,
        world = { map = bot:map(), x = me.x, y = me.y },
        now = now,
        task = "CREW",
        short = me.short,
        hexes = M.hexes[me.name],
        dealt = dealt,
        firing = crew.lead == me.name and crew.blast ~= nil and crew.blast.fire == true,
        leaving = parting(crew, me.name, now)
    })
end

local function claimed(name, map, crewing)
    if crewing == "always" then
        return true
    end
    local floors = M.floors[name]
    local haul   = M.hauls[name]
    return crewing ~= "never" and M.lapped[name] == nil and
        ((floors ~= nil and floors[map] == true) or M.gates[name] == map or (haul ~= nil and (haul.set[map] == true or haul.gate == map)))
end

function M.entrances(brain, bot)
    local plan = M.plans[bot:name()]
    if plan == nil then
        return {}, nil
    end
    local reach       = links(brain)
    local found, seen = {}, {}
    for _, map in ipairs(reach(plan.floors[1])) do
        if seen[map] == nil and lap.gate(plan, map, reach(map), nil) then
            seen[map]         = true
            found[#found + 1] = map
        end
    end
    return found, plan.floors[1]
end

function M.gathered(brain, bot)
    local plan = M.plans[bot:name()]
    local map  = bot:map()
    local here = {}
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        here[floor] = true
    end
    here[map] = true
    for _, entry in ipairs(brain:roster(bot, names(brain:observe(bot).group))) do
        if entry.name ~= bot:name() and type(entry.profile) == "table" and here[entry.map] ~= true then
            return false
        end
    end
    return true
end

function M.settle(brain, bot)
    local name   = bot:name()
    local mine   = M.plans[name]
    local text   = brain:observe(bot).group
    local listed = names(text)
    local kept   = brain:recall(bot, "course")
    local lead   = head(text)
    local others = 0
    for _, other in ipairs(listed) do
        others = other ~= name and others + 1 or others
    end
    if others == 0 then
        if kept ~= nil then
            require("crew.haul").share(brain, bot, "course", nil)
        end
    else
        local posted, known = nil, 0
        for _, entry in ipairs(brain:roster(bot, listed)) do
            if entry.name ~= name and type(entry.profile) == "table" then
                known = known + 1
                if entry.name == lead then
                    posted = entry.profile.course
                end
            end
        end
        local plan, keep = lap.course(mine, kept, posted, lead == name, known >= others and mine ~= nil and mine.team == others + 1)
        if lead == name and keep ~= kept then
            require("crew.haul").share(brain, bot, "course", keep)
            log("debug", string.format("[crew:course] bot=%s ground=%s floors=%s", name, tostring(keep ~= nil and keep.name), keep ~= nil and table.concat(keep.floors, ",") or "-"))
        end
        if plan ~= nil then
            adopt(name, plan)
        elseif mine ~= nil then
            mine.open = true
            if lead == name and known >= others and M.asked[name] ~= others then
                M.asked[name] = others
                M.stale[name] = true
            end
        end
    end
end

function M.gate(brain, bot, heading)
    local plan = M.plans[bot:name()]
    local map  = bot:map()
    return plan ~= nil and lap.gate(plan, map, links(brain)(map), heading) and map or nil
end

local function mourn(brain, bot, me, now)
    local last = require("crew.post").posted[me.name]
    if last == nil or M.owns(brain, bot) then
        return
    end
    last.self.hp, last.self.ghost = 0, true
    last.now                      = now
    brain:post(bot, last)
end

function M.yield(crew, me)
    if me.dead then
        return (crew.rising or {})[me.name] == nil and "DEAD" or nil
    end
    local order = crew.orders[me.name]
    if order == nil then
        return "ALONE"
    end
    if M.crewed(crew) == false then
        return (order.retreat ~= true or field.leave(crew.field) == nil) and "ALONE" or nil
    end
    if (crew.absent or 0) > 0 or crew.called == true or (crew.gate == true and crew.advance ~= true and crew.strayed ~= true) then
        return "APART"
    end
    if me.short == true and field.leave(crew.field) == nil then
        return "SUPPLY"
    end
    return nil
end

function M.ready(brain, bot)
    local name    = bot:name()
    local map     = bot:map()
    local crewing = brain:recall(bot, "crewing")
    if M.plans[name] ~= nil and M.plans[name].open == true then
        M.settle(brain, bot)
    end
    if crewing == "always" and M.owns(brain, bot) == false then
        crewing = nil
    end
    if claimed(name, map, crewing) == false then
        return false, false
    end
    local owns = crewing == "always"
    local crew = fresh(brain, map, owns)
    if crew == nil then
        idle(name, crewing, "field")
        return false, owns
    end
    local me, seen = M.look(brain, bot, crew)
    if owns then
        announce(brain, bot, crew, me, seen, crew.now)
    end
    if rests[name] ~= nil then
        if next(crew.mobs) == nil and rests[name] == stamp(crew) then
            return false, true
        end
        rests[name] = nil
    end
    tactics.review(crew)
    local why = M.yield(crew, me)
    if owns then
        if why == "DEAD" or why == "ALONE" then
            idle(name, crewing, why == "DEAD" and "dead" or
                string.format("crew lead=%s healers=%d order=%s", tostring(crew.lead), #(crew.healers or {}), tostring(crew.orders[name] ~= nil)))
            return false, true
        end
    elseif why ~= nil then
        if why == "DEAD" then
            mourn(brain, bot, me, crew.now)
        end
        M.floors[name] = nil
        local count = 0
        for _ in pairs(crew.members) do
            count = count + 1
        end
        log("debug", string.format("[crew] bot=%s yield=%s map=%.0f members=%.0f lead=%s healers=%.0f order=%s", name, why, map, count, tostring(crew.lead),
            #(crew.healers or {}), tostring(crew.orders[name] ~= nil)))
        return false, false
    end
    seens[name] = { me = me, seen = seen, now = crew.now }
    return true, false
end

local function held(brain, bot)
    local total = 0
    for _, item in ipairs(brain:inventory(bot)) do
        total = total + item.count
    end
    return total
end

local function act(brain, bot, crew, me, action)
    if action.face ~= nil then
        brain:face(bot, me.x + field.DX[action.face], me.y + field.DY[action.face])
        me.facing = action.face
    end
    if action.kind == "swing" then
        brain:swing(bot)
    elseif action.kind == "drink" then
        brain:use(bot, action.item)
    elseif action.kind == "pick" then
        local pile   = action.pile
        local money  = bot:money()
        local before = held(brain, bot)
        for _ = 1, #pile.oids do
            if brain:active(bot) == false or brain:loot(bot) == false then
                break
            end
        end
        local taken = bot:money() ~= money or held(brain, bot) ~= before
        if taken then
            me.looted = (me.looted or 0) + #pile.oids
            brain:remember(bot, "looted", me.looted)
        end
        for _, oid in ipairs(pile.oids) do
            M.stuck[me.name][oid] = taken == false and true or nil
        end
        for at, other in ipairs(me.piles or {}) do
            if other == pile then
                table.remove(me.piles, at)
                break
            end
        end
        crew.orders[me.name].pile = nil
        log("debug", string.format("[crew:loot] bot=%s at=%.0f,%.0f items=%.0f taken=%s looted=%.0f own=%s", me.name, pile.x, pile.y, #pile.oids, tostring(taken), me.looted or 0,
            tostring(pile.own)))
    elseif action.kind == "wear" then
        local worn = errand.wear(brain, bot, action.item)
        log("debug", string.format("[crew:wear] bot=%s item=%s worn=%s", me.name, action.item, tostring(worn)))
    elseif action.kind == "cast" then
        local slot = me.spells[action.spell]
        if slot == nil then
            return
        end
        if action.target ~= nil then
            local target = crew.members[action.target]
            if target ~= nil and target.oid ~= nil then
                brain:cast(bot, slot, target.oid, target.x, target.y)
            end
        elseif action.prey ~= nil then
            local prey = crew.mobs[action.prey]
            if prey ~= nil then
                local spell = magic.spells[action.spell]
                local ends  = crew.now + (spell.buff_time or 0) * 1000
                local mine  = M.hexes[me.name] or {}
                local key   = tostring(prey.oid)
                brain:cast(bot, slot, prey.oid, prey.x, prey.y)
                if spell.role == "DEBUFF" then
                    M.cursed[prey.oid]      = ends
                    mine[key]               = mine[key] or {}
                    mine[key][action.spell] = ends
                    M.hexes[me.name]        = mine
                end
            end
        else
            brain:cast(bot, slot)
        end
    end
end

local function publish(brain, bot, crew, me, seen, now)
    if M.owns(brain, bot) then
        announce(brain, bot, crew, me, seen, now)
        return
    end
    local last = require("crew.post").posted[me.name]
    if last == nil then
        return
    end
    last.self.hp, last.self.mp = me.hp, me.mp
    last.self.ghost            = me.dead
    last.world                 = { map = bot:map(), x = me.x, y = me.y }
    last.now                   = now
    local buffs, left          = {}, {}
    for name, ends in pairs(me.buffs) do
        if ends > now then
            table.insert(buffs, name)
            left[name] = ends - now
        end
    end
    table.sort(buffs)
    last.buffs, last.buff_left = buffs, left
    last.task                  = "CREW"
    last.short                 = me.short
    last.looted                = me.looted
    last.firing                = crew.lead == me.name and crew.blast ~= nil and crew.blast.fire == true
    last.leaving               = parting(crew, me.name, now)
    brain:post(bot, last)
end

local function recount(tally)
    local parts = {}
    for label, count in pairs(tally) do
        parts[#parts + 1] = string.format("%s*%d", label, count)
    end
    table.sort(parts)
    return table.concat(parts, " ")
end

local function economy(crew)
    local parts = {}
    for _, name in ipairs(crew.healers or {}) do
        local healer, plan = crew.members[name], crew.orders[name]
        parts[#parts + 1]  = string.format("%.0f/%.0f/%.0f+%.0f", healer.hp / 1000, healer.mp / 1000, plan.charge ~= nil and plan.charge.cost / 1000 or -1,
            (plan.reserve or -1) / 1000)
    end
    return table.concat(parts, ";")
end

local function sketch(crew, me)
    local near = {}
    for _, mob in pairs(crew.mobs) do
        if math.abs(mob.x - me.x) + math.abs(mob.y - me.y) <= 2 then
            near[#near + 1] = string.format("%.0f,%.0f:%.0f", mob.x, mob.y, (mob.hp or 0) / 1000)
        end
    end
    return table.concat(near, " ")
end

function M.run(brain, bot)
    local name = bot:name()
    local map  = bot:map()
    local crew = fresh(brain, map, M.owns(brain, bot))
    if crew == nil then
        return false, "NO_FIELD"
    end
    local legs_free, hands_free, posted = 0, 0, 0
    local noted, spent, wakes           = notes[name] or 0, 0, 0
    local quiet                         = nil
    local steps, acts                   = 0, 0
    local began                         = nil
    local cost                          = { look = 0, review = 0, legs = 0, hands = 0 }
    local traced                        = brain:recall(bot, "crewing") ~= nil or brain:recall(bot, "traced") == true
    local tally                         = {}
    local owns                          = M.owns(brain, bot)
    local parting                       = nil
    local function leave(reason)
        if reason == "REST" then
            rests[name] = stamp(crew)
            return true, reason
        end
        local count = 0
        for _ in pairs(crew.members) do
            count = count + 1
        end
        log("debug", string.format("[crew] bot=%s leave=%s span=%.0f steps=%.0f acts=%.0f members=%.0f lead=%s healers=%.0f", name, reason,
            crew.now - (began or crew.now), steps, acts, count, tostring(crew.lead), #(crew.healers or {})))
        if crew.now - (began or crew.now) < crew.pace then
            bot:sleep(crew.pace)
        end
        return true, reason
    end
    while true do
        if brain:active(bot) == false then
            return leave("INTERRUPTED")
        end
        if bot:map() ~= map then
            M.scouts[name] = nil
            if crew.gate ~= true then
                M.gates[name] = nil
            end
            if parting ~= nil and parting.leaving == "lap" then
                M.lapped[name] = { name = M.plans[name].name, maps = M.plans[name].floors }
                if brain:recall(bot, "course") ~= nil then
                    require("crew.haul").share(brain, bot, "course", nil)
                end
            elseif parting ~= nil and parting.leaving ~= nil then
                brain:remember(bot, "servicing", { at = parting.at, leave = true })
            elseif parting ~= nil and parting.leg ~= nil then
                brain:remember(bot, "leg", parting.leg)
            end
            return leave("MOVED")
        end
        local start = clock()
        local held = seens[name]
        seens[name] = nil
        local me, seen
        if held ~= nil and held.now == crew.now then
            me, seen = held.me, held.seen
        else
            me, seen = M.look(brain, bot, crew)
        end
        if M.stale[name] == true then
            return leave("COURSE")
        end
        local now    = crew.now
        local still  = next(crew.mobs) == nil
        began        = began or now
        local looked = clock()
        cost.look    = cost.look + (looked - start)
        tactics.review(crew)
        activity.floor(name, crew, me, still and (crew.onward ~= nil or tactics.swept(crew)))
        if me.dead then
            if me.mourned ~= true then
                me.mourned = true
                mourn(brain, bot, me, now)
            end
            if crew.rising[name] == nil then
                M.unraised[name] = map
                return leave("DEAD")
            end
        else
            me.mourned = nil
        end
        local reviewed = clock()
        cost.review    = cost.review + (reviewed - looked)
        local why      = M.yield(crew, me)
        if why == "ALONE" or (why ~= nil and owns == false) then
            if owns == false then
                M.floors[name] = nil
            end
            return leave(why)
        end
        local order = crew.orders[name]
        if me.dead then
            legs_free = now + crew.pace
        elseif now >= legs_free then
            local direction, wake = legs.run(crew, me, order)
            legs_free             = math.min(now + crew.pace, wake or math.huge)
            still                 = still and direction == nil and (wake or math.huge) == math.huge
            if direction ~= nil and legs.exits(crew, me, order, direction) then
                local leaving = order.retreat ~= true and crew.leaving or nil
                local bound   = order.retreat ~= true and leaving == nil and crew.bound or nil
                parting       = {
                    leaving = leaving,
                    at = now,
                    leg = bound ~= nil and crew.gate ~= true and crew.passing ~= true and
                        lap.leg(crew.plan, map, brain:recall(bot, "leg"), bound.target or bound.map, now) or nil
                }
                brain:step(bot, direction - 1)
                legs_free = now + crew.pace
                steps     = steps + 1
                log("debug",
                    string.format("[crew] bot=%s %s=out map=%.0f to=%.0f at=%.0f,%.0f hp=%.0f brace=%.0f waited=%.0f", name,
                        bound ~= nil and (crew.gate == true and "enter" or "advance") or leaving or "retreat", map, bound ~= nil and bound.map or 0, me.x, me.y, me.hp,
                        crew.brace or 0, now - (crew.mustered or now)))
            elseif direction ~= nil then
                local tx, ty, key = field.walk(crew.field, me.x, me.y, direction)
                if tx ~= nil and crew.taken[key] == nil then
                    brain:step(bot, direction - 1)
                    legs_free             = now + crew.pace
                    me.x, me.y, me.facing = tx, ty, direction
                    state.occupy(crew)
                    steps = steps + 1
                end
            end
        else
            still = false
        end
        local walked = clock()
        cost.legs    = cost.legs + (walked - reviewed)
        if now >= hands_free then
            local action = hands.run(crew, me, order)
            still        = still and action == nil and me.dead == false
            if action ~= nil then
                hands_free = now + (action.kind == "swing" and crew.swing or crew.beat)
                act(brain, bot, crew, me, action)
                ledger(brain, bot, me, action, now)
                acts         = acts + 1
                local label  = string.format("%s>%s", action.spell or action.item or action.kind, tostring(action.target or action.prey or action.oid or action.count or ""))
                tally[label] = (tally[label] or 0) + 1
            else
                hands_free = now + crew.pace
            end
        else
            still = false
        end
        cost.hands = cost.hands + (clock() - walked)
        if traced and now - noted >= crew.pace * crew.horizon then
            noted              = now
            notes[name]        = now
            local count, spots = 0, {}
            for _, mob in pairs(crew.mobs) do
                count             = count + 1
                spots[#spots + 1] = string.format("%.0f,%.0f", mob.x, mob.y)
            end
            table.sort(spots)
            log("debug",
                string.format(
                    "[crew:tick] bot=%s kind=%s t=%.0f hp=%.0f%% mp=%.0f%% at=%.0f,%.0f mobs=%.0f beside=%.0f steps=%.0f acts=%.0f wakes=%.0f cpu=%.2fms/s look=%.2f review=%.2f legs=%.2f hands=%.2f lead=%.0f,%.0f prey=%s seen=%s parts=%s plan=%s did=%s",
                    name,
                    string.format("%s/%s/%s", order.role, table.concat(order.modes or {}, "+"),
                        order.pile ~= nil and string.format("%d,%d", order.pile.x, order.pile.y) or tostring(order.piled)), now - began, me.hp * 100 / math.max(me.max_hp, 1),
                    me.mp * 100 / math.max(me.max_mp, 1), me.x, me.y, count, me.pressed or 0,
                    steps, acts, wakes, spent / math.max(now - began, 1), cost.look / math.max(now - began, 1), cost.review / math.max(now - began, 1),
                    cost.legs / math.max(now - began, 1), cost.hands / math.max(now - began, 1), crew.members[crew.lead].x, crew.members[crew.lead].y, sketch(crew, me),
                    table.concat(spots, " "),
                    string.format("observe:%.2f muster:%.2f ally:%.2f mobs:%.2f taken:%.2f", crew.parts.observe / math.max(now - began, 1),
                        crew.parts.muster / math.max(now - began, 1),
                        crew.parts.ally / math.max(now - began, 1), crew.parts.mobs / math.max(now - began, 1), crew.parts.taken / math.max(now - began, 1)),
                    string.format("goal:%s burst:%s pourer:%s felled:%d econ:%s corner:%s chase:%s",
                        crew.goal ~= nil and string.format("%d,%d", crew.goal.x, crew.goal.y) or "-",
                        tostring(crew.burst == name), tostring(crew.pourer == name), M.felled[name] or 0, economy(crew), tostring(me.cornered),
                        me.chase ~= nil and string.format("%d,%d", me.chase.x, me.chase.y) or "-"),
                    recount(tally)))
            tally = {}
        end
        if now - posted >= crew.pace * 2 or still then
            posted = now
            publish(brain, bot, crew, me, seen, now)
        end
        if still then
            return leave("REST")
        end
        spent      = spent + (clock() - start)
        wakes      = wakes + 1
        local wake = math.min(legs_free, hands_free) - now
        bot:sleep(math.floor(math.max(wake, M.tick)))
    end
end

return M
