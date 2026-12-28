local combat   = require("crew.data.combat")
local danger   = require("crew.danger")
local errand   = require("crew.errand")
local field    = require("crew.field")
local hands    = require("crew.hands")
local hunting  = require("crew.data.hunting")
local job      = require("crew.data.job")
local lap      = require("crew.lap")
local lesson   = require("crew.lesson")
local loot     = require("crew.loot")
local legs     = require("crew.legs")
local magic    = require("crew.data.spells")
local items    = require("crew.data.items")
local teleport = require("crew.data.teleport")
local rain     = require("crew.rain")
local state    = require("crew.state")
local tactics  = require("crew.tactics")
local traffic  = require("crew.traffic")
local activity = require("crew.activity")
local ail      = require("crew.ail")

local M = {}

M.lag      = 100
M.tick     = 20
M.wait     = state.new().pace
M.fields   = {}
M.jammed   = {}
M.crossed  = {}
M.arenas   = {}
M.floors   = {}
M.chosen   = {}
M.plans    = {}
M.felled   = {}
M.hauled   = {}
M.slain    = {}
M.books    = {}
M.beside   = {}
M.links    = {}
M.carried  = {}
M.sighted  = {}
M.scouts   = {}
M.lapped   = {}
M.parted   = {}
M.passes   = {}
M.kept     = {}
M.gates    = {}
M.heeded   = {}
M.stuck    = {}
M.cooling  = {}
M.delays   = {}
M.weapons  = {}
M.last     = {}
M.stale    = {}
M.unraised = {}
M.asked    = {}
M.bare     = {}
M.watched  = {}
M.audit    = false

local grounds = {}
for _, bundle in ipairs(hunting.bundles) do
    for _, floor in ipairs(bundle.floors) do
        grounds[floor.map] = true
    end
end

local function links(brain)
    return function(map)
        local found = M.links[map]
        if found == nil then
            found        = brain:links(map)
            M.links[map] = found
        end
        return found
    end
end

M.reach = links

local function ground(brain, map, rooted)
    local fields = rooted and M.arenas or M.fields
    local found  = fields[map]
    if found == nil then
        local grid = brain:grid(map)
        if grid == nil then
            return nil
        end
        local hunted, exits = {}, {}
        for _, floors in pairs(M.chosen) do
            for floor in pairs(floors) do
                hunted[floor] = true
            end
        end
        for _, warp in ipairs(rooted and {} or grid.warps or {}) do
            table.insert(exits, {
                x    = warp.x,
                y    = warp.y,
                far  = lap.far(links(brain), warp.dest, function(dest)
                    return hunted[dest] ~= true and grounds[dest] ~= true
                end),
                dest = warp.dest,
                land = warp.dest == map and warp.ax ~= nil and { x = warp.ax, y = warp.ay } or nil
            })
        end
        found       = field.new({
            width = grid.width,
            height = grid.height,
            blocked = grid.blocked,
            warped = grid.warped,
            collisions = grid.collisions,
            exits = exits,
            hunting = grid
                .hunting
        })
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
    M.touch(name)
end

local potions = {}
for name, item in pairs(items) do
    if type(item) == "table" and (item.mp or 0) > 0 and (item.hp or 0) <= 0 then
        table.insert(potions, name)
    end
end

local foods = {}
for name, item in pairs(items) do
    if type(item) == "table" and (item.hp or 0) > 0 and (item.mp or 0) <= 0 then
        table.insert(foods, name)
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
    member.larder = {}
    local held    = (M.kept[member.name] or {}).keep or {}
    for _, name in ipairs(foods) do
        local count = (bot:item_count(name) or 0) - (held[name] or 0)
        if count > 0 then
            member.larder[name] = count
        end
    end
    member.scrolls = {}
    for _, item in ipairs(teleport.items) do
        local count = item.returns == true and bot:item_count(item.name) or nil
        if count ~= nil and count > 0 then
            member.scrolls[item.name] = count
        end
    end
end

function M.buried(death, map)
    if death == nil or (death.left or 0) <= 0 or death.map ~= map then
        return nil
    end
    for _, name in ipairs(potions) do
        if ((death.items or {})[name] or 0) > 0 then
            return { x = death.x, y = death.y }
        end
    end
    return nil
end

local function escape(member)
    member.reserve, member.passage = nil, 0
    local spell = nil
    for _, entry in ipairs(teleport.spells) do
        if spell == nil and entry.returns == true and member.spells[entry.name] ~= nil then
            spell = entry
        end
    end
    if spell == nil or next(member.scrolls) ~= nil then
        return
    end
    local charged = false
    for name in pairs(member.spells) do
        charged = charged or (magic.spells[name] ~= nil and magic.spells[name].role == "CHARGE")
    end
    if charged and next(member.stock) ~= nil then
        return
    end
    local best = nil
    for name in pairs(member.stock) do
        if best == nil or items[name].mp > items[best].mp then
            best = name
        end
    end
    local need = best ~= nil and math.ceil((spell.mp or 0) / items[best].mp) or math.huge
    if charged == false and best ~= nil and member.stock[best] >= need then
        member.stock[best] = member.stock[best] > need and member.stock[best] - need or nil
        member.reserve     = best
        return
    end
    member.passage = spell.mp or 0
end

local function wear(member, now, buffs, left, base)
    member.buffs = {}
    for _, name in ipairs(buffs or {}) do
        local ends  = base + ((left or {})[name] or 3600000)
        local spell = magic.spells[name]
        if member.spells[name] ~= nil and spell ~= nil and type(spell.delay) == "number" and spell.buff_time ~= nil then
            member.buffs[name] = ends
            member.ready[name] = ends + (spell.delay - spell.buff_time) * 1000
        elseif ends > now then
            member.buffs[name] = ends
        end
    end
    for spell, ends in pairs(member.pending or {}) do
        if member.buffs[spell] ~= nil or ends <= now then
            member.pending[spell] = nil
        else
            member.buffs[spell] = ends
        end
    end
end

local function waits(me, now)
    local result = {}
    for spell, at in pairs(me.ready) do
        if at > now then
            result[spell] = at - now
        end
    end
    return result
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

local function mate(crew, entry, now, map)
    local profile                = entry.profile
    local member                 = state.member(crew, entry.name)
    local own                    = profile.self
    member.max_hp, member.max_mp = own.max_hp or 0, own.max_mp or 0
    member.hp, member.mp         = own.hp or 0, own.mp or 0
    member.posted                = profile.now
    member.defense               = own.defense or 0
    member.bare                  = type(own.bare) == "table" and own.bare or nil
    if (member.swing == nil and own.swing ~= nil) or member.armor ~= own.armor then
        crew.assigned = false
    end
    member.armor       = own.armor
    member.swing       = own.swing or member.swing
    member.flank       = own.flank or member.flank
    member.dead        = own.ghost == true
    member.idle        = type(profile.doing) == "table" and profile.doing.task ~= "CREW"
    member.stock       = member.stock or {}
    local world        = profile.world or {}
    member.x, member.y = world.x or member.x, world.y or member.y
    member.claim       = world.x ~= nil and { x = world.x, y = world.y, at = profile.now } or nil
    member.spells      = {}
    for _, learned in ipairs(profile.spells or {}) do
        member.spells[learned.name] = learned.slot
    end
    member.short   = profile.short == true
    member.dry     = profile.dry == true
    member.buried  = type(profile.buried) == "table" and profile.buried or nil
    member.scrolls = type(profile.scrolls) == "table" and profile.scrolls or member.scrolls
    member.reserve = type(profile.reserve) == "string" and profile.reserve or nil
    member.stash   = type(profile.stash) == "number" and profile.stash or 0
    member.pouring = profile.pouring == true
    member.looted  = profile.looted or 0
    member.roomy   = type(profile.bag) ~= "table" or (profile.bag.capacity or 0) > (profile.bag.used or 0)
    member.told    = profile.leaving
    member.corpse  = type(profile.corpse) == "table" and profile.corpse.map == map and profile.corpse or nil
    member.lost    = type(profile.corpse) == "table" and profile.corpse or nil
    member.want    = type(profile.want) == "number" and profile.want or nil
    wear(member, now, profile.buffs, profile.buff_left, profile.now or now)
    for spell, left in pairs(type(profile.waits) == "table" and profile.waits or {}) do
        member.ready[spell] = (profile.now or now) + left
    end
    local eased = type(profile.eased) == "table" and profile.eased or nil
    if eased ~= nil and crew.members[eased.name] ~= nil then
        ail.ease(crew, eased.name, eased.ill, eased.ends)
    end
end

local ranks   = {}
local grounds = {}
local bundles = {}
for _, bundle in ipairs(hunting.bundles) do
    bundles[bundle.name] = bundle
    grounds[bundle.name] = {}
    for _, floor in ipairs(bundle.floors) do
        grounds[bundle.name][floor.map] = true
    end
end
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
        local function rank(map)
            return ranks[map]
        end
        found = lap.approach(links(brain), floors, rank)
        for _, map in ipairs(lap.through(links(brain), floors, rank)) do
            found[#found + 1] = map
        end
        M.passes[key] = found
    end
    return found
end

local function course(brain, bot, crew, map)
    local plan                                    = M.plans[bot:name()]
    local gate                                    = M.gates[bot:name()]
    crew.onward, crew.route, crew.plan, crew.gate = nil, nil, nil, nil
    crew.joined                                   = nil
    crew.pass                                     = false
    crew.map                                      = map
    crew.trek                                     = plan ~= nil and plan.trek ~= nil and plan.trek * crew.pace or nil
    crew.afar                                     = crew.trek or (plan ~= nil and plan.afar ~= nil and plan.afar * crew.pace) or nil
    crew.last                                     = plan ~= nil and M.owns(brain, bot) == false
    if plan == nil or M.owns(brain, bot) then
        return {}
    end
    local inside = {}
    for _, floor in ipairs(plan.floors) do
        inside[floor] = true
    end
    local reach = links(brain)
    crew.pass   = lap.passing(plan.floors, grounds[plan.name] or {})[map] == true
    crew.joined = function(from, to)
        return from == to or inside[from] ~= true or from == gate or lap.hop(reach, plan.floors, from, to) ~= nil
    end
    if gate == map and inside[map] == nil then
        local first                     = plan.floors[1]
        crew.plan, crew.gate, crew.last = plan, true, false
        crew.onward                     = { map = first, target = first }
        crew.route                      = function(target)
            return (target == first or lap.hop(reach, plan.floors, first, target) ~= nil) and first or nil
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
    crew.plan    = plan
    crew.route   = function(target)
        return lap.hop(reach, plan.floors, map, target)
    end
    local target = nil
    local death  = brain:death(bot)
    crew.graves  = {}
    if death ~= nil and (death.left or 0) > 0 and death.map ~= map and inside[death.map] == true then
        target                 = death.map
        crew.graves[death.map] = true
    end
    for _, member in pairs(crew.members) do
        local lost = member.lost
        if member.dead ~= true and lost ~= nil and lost.map ~= map and inside[lost.map] == true then
            target                = target or lost.map
            crew.graves[lost.map] = true
        end
    end
    target      = target or lap.onward(plan, map, brain:recall(bot, "leg"), crew.route)
    local hop   = target ~= nil and crew.route(target) or nil
    crew.onward = hop ~= nil and { map = hop, target = target } or nil
    crew.last   = target == nil
    return inside
end

function M.keep(brain, bot, name, seen)
    seen       = seen or brain:observe(bot)
    local kept = M.kept[name]
    if kept == nil or kept.class ~= seen.class or kept.level ~= seen.level or kept.spells ~= #(seen.spells or {}) then
        local known = {}
        for _, learned in ipairs(seen.spells or {}) do
            known[learned.name] = true
        end
        kept = {
            class = seen.class,
            level = seen.level,
            spells = #(seen.spells or {}),
            keep = errand.keep(lesson.lessons(lesson.school(seen.class, name), seen.beast), known, seen.level or 0, seen.class == "NONE" and job.offering or nil)
        }
        M.kept[name] = kept
    end
    return kept.keep
end

local topics = { "spells", "items", "equipment", "money", "level", "state", "death", "map", "ground", "group", "memory" }

function M.touch(name)
    local watched = M.watched[name]
    if watched ~= nil then
        watched.dirty.memory = true
    end
end

local function fingerprint(value)
    if type(value) ~= "table" then
        return tostring(value)
    end
    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(a, b)
        return tostring(a) < tostring(b)
    end)
    local parts = {}
    for _, key in ipairs(keys) do
        parts[#parts + 1] = tostring(key) .. "=" .. fingerprint(value[key])
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function audit(brain, bot, watched, me, seen)
    local death = brain:death(bot)
    if death ~= nil then
        death = { map = death.map, x = death.x, y = death.y, fell = death.fell }
    end
    local lying = brain:items(bot)
    table.sort(lying, function(a, b)
        return a.oid < b.oid
    end)
    local plan    = M.plans[me.name] or {}
    local sources = {
        { "spells", "spells", fingerprint(seen.spells) },
        { "items", "items", fingerprint(brain:inventory(bot)) },
        { "equipment", "equipment", fingerprint(brain:worn(bot)) },
        { "money", "money", tostring(seen.money) },
        { "level", "level", tostring(seen.level) .. tostring(seen.class) },
        { "state", "state", tostring(seen.ghost) },
        { "death", "death", fingerprint(death) },
        { "ground", "ground", fingerprint(lying) },
        { "memory", "looted", fingerprint(brain:recall(bot, "looted")) },
        { "memory", "refused", fingerprint(brain:recall(bot, "refused")) },
        { "memory", "lesson", fingerprint(brain:recall(bot, "lesson")) },
        { "memory", "grows", fingerprint(brain:recall(bot, "grows")) },
        { "memory", "stuck", fingerprint(M.stuck[me.name] or {}) },
        { "memory", "hauled", fingerprint(M.hauled[me.name] or {}) },
        { "memory", "plan", fingerprint({ plan.name, plan.open }) },
        { "memory", "slain", fingerprint(M.slain[me.name] or {}) },
    }
    local prints  = watched.prints or {}
    for _, source in ipairs(sources) do
        local topic, key, value = source[1], source[2], source[3]
        if prints[key] ~= nil and prints[key] ~= value and watched.dirty[topic] ~= true then
            log("debug", string.format("[crew:audit] bot=%s miss=%s", me.name, key))
        end
        prints[key] = value
    end
    watched.prints  = prints
    local lagging   = watched.lagging or {}
    watched.lagging = {}
    for _, entry in ipairs(brain:roster(bot, names(seen.group))) do
        local cached = watched.profiles[entry.name]
        if cached ~= nil and (cached.map ~= entry.map or fingerprint(cached.profile) ~= fingerprint(entry.profile)) then
            local posted = type(entry.profile) == "table" and entry.profile.now or nil
            if lagging[entry.name] ~= nil and lagging[entry.name] == posted then
                log("debug", string.format("[crew:audit] bot=%s miss=mate:%s", me.name, entry.name))
            end
            watched.lagging[entry.name] = posted
        end
    end
end

local function muster(brain, bot, crew, me, seen, map, now)
    local watched = crew.watched
    if watched == nil then
        bot:unsubscribe()
        watched = { dirty = { all = true }, mates = {}, profiles = {}, expiry = math.huge }
        for _, topic in ipairs(topics) do
            bot:subscribe({ topic = topic })
        end
        bot:subscribe({ topic = "pact", name = me.name })
        crew.watched       = watched
        M.watched[me.name] = watched
    end
    local dirty = watched.dirty
    for _, change in ipairs(bot:changes()) do
        local cached = watched.profiles[change.name]
        if change.topic == "mate" and cached ~= nil then
            cached.profile = change.value
        elseif change.topic == "seat" and cached ~= nil then
            cached.map = change.value
        else
            dirty[change.topic] = true
        end
    end
    local listed  = names(seen.group)
    local grouped = {}
    local unheard = {}
    for _, listed_name in ipairs(listed) do
        grouped[listed_name] = true
        if listed_name ~= me.name and watched.mates[listed_name] == nil then
            watched.mates[listed_name]    = { bot:subscribe({ topic = "mate", name = listed_name }), bot:subscribe({ topic = "seat", name = listed_name }) }
            watched.profiles[listed_name] = {}
            unheard[#unheard + 1]         = listed_name
        end
    end
    for mate_name, ids in pairs(watched.mates) do
        if grouped[mate_name] == nil then
            bot:unsubscribe(ids[1])
            bot:unsubscribe(ids[2])
            watched.mates[mate_name], watched.profiles[mate_name] = nil, nil
        end
    end
    for _, entry in ipairs(#unheard > 0 and brain:roster(bot, unheard) or {}) do
        local cached = watched.profiles[entry.name]
        if cached ~= nil then
            cached.map, cached.profile = entry.map, entry.profile
        end
    end
    if M.audit == true then
        audit(brain, bot, watched, me, seen)
    end
    local all     = dirty.all == true
    local memory  = all or dirty.memory == true
    local stocked = memory or dirty.spells == true or dirty.items == true or dirty.money == true or dirty.level == true
    if stocked then
        me.spells = {}
        for _, learned in ipairs(seen.spells or {}) do
            me.spells[learned.name] = learned.slot
        end
        drinks(bot, me)
        escape(me)
        me.dry = next(me.stock) == nil
        local carried = M.carried[me.name] or {}
        M.carried[me.name] = carried
        for item in pairs(me.stock) do
            carried[item] = true
        end
        me.short = errand.short(carried, me.stock, seen.money or 0)
    end
    local stuck      = M.stuck[me.name] or {}
    M.stuck[me.name] = stuck
    if memory then
        local taken = brain:recall(bot, "looted")
        me.looted   = type(taken) == "number" and taken or 0
    end
    if all or dirty.ground == true then
        watched.lying = brain:items(bot)
    end
    local lying  = watched.lying
    local moved  = watched.fallen ~= nil and (me.x ~= watched.x or me.y ~= watched.y)
    local buried = memory or dirty.death == true or dirty.map == true or dirty.ground == true or dirty.state == true or moved or now >= watched.expiry
    if buried then
        local death  = brain:death(bot)
        local fallen = death ~= nil and death.map == map and death or nil
        if death ~= nil and death.fell ~= watched.fell then
            stuck            = {}
            M.stuck[me.name] = stuck
            me.barred        = nil
            watched.fell     = death.fell
        end
        if fallen ~= nil and me.dead == false then
            local left = fallen.left > 0 and (me.x ~= fallen.x or me.y ~= fallen.y)
            for _, item in ipairs(lying) do
                left = left or (fallen.left > 0 and item.x == fallen.x and item.y == fallen.y and stuck[item.oid] == nil)
            end
            if left == false then
                pcall(function()
                    local here = {}
                    for _, item in ipairs(lying) do
                        if math.abs(item.x - fallen.x) + math.abs(item.y - fallen.y) <= 1 then
                            here[#here + 1] = string.format("%s@%.0f,%.0f", tostring(item.oid), item.x, item.y)
                        end
                    end
                    log("debug",
                        string.format("[crew:bury] bot=%s death=%.0f,%.0f map=%s at=%.0f,%.0f left=%.0f lying=%.0f near=%s", me.name, fallen.x, fallen.y, tostring(fallen.map), me.x,
                            me.y,
                            fallen.left, #lying, table.concat(here, " ")))
                end)
                brain:bury(bot, "RECOVER")
                death  = brain:death(bot)
                fallen = death ~= nil and death.map == map and death or nil
            end
        end
        watched.death, watched.fallen = death, fallen
        watched.x, watched.y          = me.x, me.y
        watched.expiry                = death ~= nil and (death.left or 0) > 0 and now + death.left * 1000 or math.huge
    end
    local death  = watched.death
    local fallen = watched.fallen
    if me.dead or fallen ~= nil then
        M.bare[me.name] = true
    end
    if buried or memory or dirty.equipment == true or dirty.items == true or dirty.level == true then
        me.wear = nil
        if M.bare[me.name] == true and me.dead == false then
            me.wear = errand.lost(brain:worn(bot), brain:inventory(bot), brain:recall(bot, "refused") or {}, seen, function(name)
                return brain:item(name)
            end, lesson.value(brain, bot))
            pcall(function()
                local worn = {}
                for _, slot in ipairs(brain:worn(bot)) do
                    local data = slot.names[1] ~= nil and (brain:item(slot.names[1]) or {}) or {}
                    worn[#worn + 1] = string.format("%s:%s(n%.0f,def%s,hp%s)", slot.type, tostring(slot.names[1]), #slot.names, tostring(data.defense), tostring(data.hp))
                end
                local gear = {}
                for _, item in ipairs(brain:inventory(bot)) do
                    local data = brain:item(item.name) or {}
                    if data.defense ~= nil or data.hp ~= nil then
                        gear[#gear + 1] = string.format("%s:%s(def%s,hp%s,ref%s)", item.type, item.name, tostring(data.defense), tostring(data.hp),
                            tostring((brain:recall(bot, "refused") or {})[item.name]))
                    end
                end
                local key = table.concat(worn, " ") .. "|" .. table.concat(gear, " ") .. "|" .. tostring(me.wear) .. tostring(fallen ~= nil)
                if M.bared ~= nil and M.bared[me.name] == key then
                    return
                end
                M.bared = M.bared or {}
                M.bared[me.name] = key
                local record = brain:death(bot)
                log("debug", string.format("[crew:bare] bot=%s wear=%s fallen=%s death=%s map=%s level=%.0f worn=%s gear=%s", me.name, tostring(me.wear), tostring(fallen ~= nil),
                    record ~= nil and string.format("%s@%s,%s/left%.0f", tostring(record.map), tostring(record.x), tostring(record.y), record.left or -1) or "nil", tostring(map),
                    seen.level or 0,
                    table.concat(worn, " "), table.concat(gear, " ")))
            end)
            if me.wear == nil and fallen == nil then
                M.bare[me.name] = nil
            end
        end
    end
    if all or dirty.equipment == true then
        M.weapons[me.name] = nil
        for _, slot in ipairs(brain:worn(bot)) do
            if slot.type == "WEAPON" then
                M.weapons[me.name] = slot.names[1]
            end
        end
    end
    if stocked or dirty.state == true then
        me.study = lesson.ready(brain, bot, seen)
    end
    if stocked or dirty.pact == true or dirty.equipment == true or dirty.group == true or dirty.state == true or dirty.map == true or now >= (watched.courting or math.huge) then
        local joining, wait = require("brain.decide").court(brain, bot)
        me.joining          = joining or nil
        watched.courting    = wait ~= nil and now + wait or nil
    end
    if stocked or buried or dirty.ground == true then
        local found = {}
        me.stuffed  = nil
        me.haul     = nil
        if #lying > 0 then
            local keep             = M.keep(brain, bot, me.name, seen)
            local bag, rooms       = brain:inventory(bot), {}
            found                  = loot.piles(lying, keep, function(item)
                local left = rooms[item]
                if left == nil then
                    left        = loot.room(bag, seen.bag or 0, seen.capacity or 0, item)
                    rooms[item] = left
                end
                return left
            end, stuck, fallen, loot.slot(bundles[(M.plans[me.name] or {}).name], (seen.capacity or 0) - (seen.bag or 0)), function(item)
                return loot.fresh(bag, item)
            end)
            M.hauled[me.name]      = M.hauled[me.name] or {}
            local full, held, lost = loot.stuffed(lying, keep, function(item)
                return rooms[item] or loot.room(bag, seen.bag or 0, seen.capacity or 0, item)
            end, function(item)
                return bot:item_count(item) or 0
            end, M.hauled[me.name], function(item)
                return require("crew.trip").kept(brain, bot, seen)[item] or 0
            end)
            me.stuffed             = full
            me.haul                = full ~= nil and held * require("crew.data.market").buyers[full].price + lost or nil
        end
        watched.found = found
        if watched.prints ~= nil then
            watched.prints.hauled = fingerprint(M.hauled[me.name] or {})
        end
    end
    watched.dirty           = {}
    local found             = watched.found
    local mates             = names(seen.group)
    mates[#mates + 1]       = me.name
    local shared, own, laid = {}, nil, {}
    for _, pile in ipairs(found) do
        if pile.own == true then
            own = pile
        else
            shared[#shared + 1] = pile
        end
    end
    for _, item in ipairs(lying) do
        laid[#laid + 1] = { x = item.x, y = item.y }
    end
    me.piles = brain:hoard(bot, mates, now, combat.ground,
        { name = me.name, x = me.x, y = me.y, reach_x = combat.sight.x, reach_y = combat.sight.y, found = shared, tiles = laid }) or {}
    if own ~= nil then
        table.insert(me.piles, own)
    end
    me.lost = nil
    if death ~= nil and me.dead == false and (death.left or 0) > 0 then
        me.lost = { map = death.map, x = death.x, y = death.y, fell = death.fell }
    end
    me.buried = M.buried(death, map)
    me.corpse = me.lost ~= nil and me.lost.map == map and me.lost or nil
    if fallen ~= nil and me.corpse ~= nil then
        local seen_own = false
        for _, pile in ipairs(me.piles) do
            seen_own = seen_own or (pile.x == fallen.x and pile.y == fallen.y)
        end
        if seen_own == false then
            table.insert(me.piles, { oid = -(fallen.y * crew.field.width + fallen.x + 1), x = fallen.x, y = fallen.y, oids = {}, price = 0, own = true, since = now })
        end
    end
    local sighted, lying = M.sighted[me.name] or {}, {}
    crew.since           = crew.since or now
    for _, pile in ipairs(me.piles) do
        if sighted[pile.oid] == nil then
            crew.dropped = crew.dropped + (pile.worth or 0)
        end
        lying[pile.oid] = sighted[pile.oid] or now
        pile.since      = pile.since or lying[pile.oid]
    end
    M.sighted[me.name] = lying
    local scout = M.scouts[me.name]
    if scout == nil or scout.map ~= map then
        scout             = { map = map, since = now, scouted = {} }
        M.scouts[me.name] = scout
    end
    crew.scouted, crew.entered = scout.scouted, scout.since
    local present              = { [me.name] = true }
    local beside               = M.beside[me.name] or {}
    M.beside[me.name]          = beside
    local absent               = 0
    local missing              = {}
    local changed              = crew.orders[me.name] == nil
    local inside               = course(brain, bot, crew, map)
    me.patience = nil
    if death ~= nil and me.dead == true and death.fell ~= nil then
        me.patience = math.min(death.fell * 1000 + (crew.afar or math.huge), now + (death.left or 0) * 1000)
    end
    crew.self                  = me.name
    crew.chief                 = head(seen.group)
    crew.heard                 = {}
    crew.ordered               = nil
    local dictated             = nil
    local open                 = M.plans[me.name]
    local lead                 = open ~= nil and open.open == true and crew.chief or nil
    if lead == me.name then
        M.settle(brain, bot)
    end
    local roster = {}
    for _, listed_name in ipairs(listed) do
        local cached = watched.profiles[listed_name]
        if cached ~= nil and cached.profile ~= nil and cached.map ~= nil then
            roster[#roster + 1] = { name = listed_name, map = cached.map, profile = cached.profile }
        end
    end
    local heeded = M.heeded[me.name] or {}
    M.heeded[me.name] = heeded
    local gone = {}
    for _, entry in ipairs(roster) do
        local profile = entry.profile
        if entry.name ~= me.name and type(profile) == "table" then
            local flight = profile.flight or 0
            if heeded[entry.name] ~= nil and flight > heeded[entry.name] then
                crew.fled = crew.fled or { by = entry.name, why = "heard", at = now }
            end
            heeded[entry.name] = flight
        end
        if entry.name == lead and entry.name ~= me.name and type(profile) == "table" and lap.course(open, nil, profile.course, false, false) ~= nil then
            adopt(me.name, profile.course)
        end
        if entry.name ~= me.name and type(profile) == "table" and profile.gone == entry.map and (profile.self or {}).ghost ~= true then
            gone[entry.name] = true
        elseif entry.name ~= me.name and entry.map == map and type(profile) == "table" and type(profile.self) == "table" and (crew.gate ~= true or M.holding(profile, map)) then
            changed = changed or crew.members[entry.name] == nil
            mate(crew, entry, now, map)
            crew.members[entry.name].away      = nil
            crew.members[entry.name].elsewhere = nil
            crew.members[entry.name].out       = nil
            crew.heard[entry.name]             = { urge = profile.urge == true, blast = profile.blast, spared = profile.spared, fled = profile.fled == true }
            crew.members[entry.name].boxed     = profile.boxed == true
            if entry.name == crew.chief then
                dictated     = type(profile.lead) == "string" and profile.lead or nil
                crew.ordered = profile.go == true
                local hop    = profile.onward ~= nil and crew.route ~= nil and crew.route(profile.onward) or nil
                crew.onward  = hop ~= nil and { map = hop, target = profile.onward } or crew.onward
            end
            present[entry.name] = true
            beside[entry.name]  = now
        elseif entry.name ~= me.name and inside[entry.map] == true and type(profile) == "table" and type(profile.self) == "table" and
            profile.self.ghost ~= true and (profile.task == nil or profile.task == "CREW") then
            changed = changed or crew.members[entry.name] == nil
            mate(crew, entry, now, map)
            crew.members[entry.name].claim     = nil
            crew.members[entry.name].elsewhere = entry.map
            present[entry.name]                = true
            beside[entry.name]                 = now
        elseif entry.name ~= me.name and type(profile) == "table" and type(profile.self) == "table" and
            (profile.self.ghost == true or (type(profile.corpse) == "table" and profile.corpse.map == map)) then
            changed = changed or crew.members[entry.name] == nil
            mate(crew, entry, now, map)
            local lying                        = profile.self.ghost == true and entry.map ~= map and inside[entry.map] == true
            crew.members[entry.name].claim     = nil
            crew.members[entry.name].dead      = true
            crew.members[entry.name].away      = lying == false or nil
            crew.members[entry.name].elsewhere = lying and entry.map or nil
            present[entry.name]                = true
        end
    end
    for _, listed_name in ipairs(listed) do
        local known = crew.members[listed_name]
        if present[listed_name] ~= nil then
            present[listed_name] = true
        elseif known ~= nil and (known.out == true or crew.leaving ~= nil or gone[listed_name] == true) then
            known.out, known.elsewhere, known.claim = true, 0, nil
            present[listed_name]                    = true
        elseif crew.gate ~= true and now - (beside[listed_name] or -math.huge) < crew.pace * crew.horizon then
            present[listed_name] = true
        else
            absent = absent + 1
            missing[#missing + 1] = listed_name
        end
    end
    crew.absent  = absent
    crew.missing = missing
    local gate   = open ~= nil and open.gate or nil
    if absent > 0 and crew.gate ~= true and inside[map] == true and gate ~= nil and crew.rising ~= nil and M.rescues(crew) == false then
        local posted = {}
        for _, entry in ipairs(roster) do
            posted[entry.name] = entry
        end
        for _, name in ipairs(missing) do
            local entry = posted[name]
            if entry == nil or (type(entry.profile) == "table" and inside[entry.map] ~= true and M.holding(entry.profile, gate) == false) then
                crew.fled = crew.fled or { by = name, why = "missing", at = now }
            end
        end
    end
    for name, member in pairs(crew.members) do
        member.parted = name ~= me.name and grouped[name] == nil or nil
        if present[name] ~= true and member.away ~= true and member.dead == true then
            log("debug", string.format("[crew] bot=%s away=%s", me.name, name))
            member.away, member.claim = true, nil
        end
    end
    if dictated ~= crew.dictated then
        crew.dictated = dictated
        crew.assigned = false
    end
    if changed then
        crew.orders   = {}
        crew.assigned = false
    end
end

function M.look(brain, bot, crew)
    local t0   = clock()
    local seen = brain:observe(bot)
    local t1   = clock()
    local map  = bot:map()
    local here = bot:position()
    local now  = seen.now
    crew.now   = now
    local me   = state.member(crew, bot:name())
    me.x, me.y = here[1], here[2]
    me.facing  = seen.facing + 1
    pcall(function()
        local stride = (M.strides or {})[me.name]
        if stride ~= nil and stride.tx ~= nil and (me.x ~= stride.tx or me.y ~= stride.ty) then
            local holder = "none"
            for _, mob in ipairs(brain:mobs(bot) or {}) do
                if mob.x == stride.tx and mob.y == stride.ty then
                    holder = "mob"
                end
            end
            for name, member in pairs(crew.members) do
                if name ~= me.name and member.x == stride.tx and member.y == stride.ty then
                    holder = "mate"
                end
            end
            if holder == "none" then
                for _, other in ipairs(brain:occupied(bot) or {}) do
                    if other.x == stride.tx and other.y == stride.ty then
                        holder = "body"
                    end
                end
            end
            local was = crew.taken[stride.ty * crew.field.width + stride.tx]
            log("debug",
                string.format("[crew:moveback] bot=%s from=%.0f,%.0f to=%.0f,%.0f now=%.0f,%.0f after=%.0f hp=%.0f ghost=%s holder=%s was=%s buffs=%s", me.name, stride.fx, stride
                    .fy,
                    stride.tx, stride.ty, me.x, me.y, seen.now - stride.at, seen.hp, tostring(seen.ghost), holder,
                    was == nil and "free" or tostring(was.name or (was.oid ~= nil and "mob") or "body"), table.concat(seen.buffs or {}, ",")))
            M.strides[me.name] = nil
        elseif stride ~= nil and seen.now - stride.at > 1000 then
            M.strides[me.name] = nil
        end
    end)
    me.hp, me.max_hp = seen.hp, seen.max_hp
    me.stash         = math.min(me.passage or 0, seen.mp)
    me.mp, me.max_mp = seen.mp - me.stash, seen.max_mp
    me.int           = seen.int or 0
    me.dead          = seen.ghost == true
    me.defense       = seen.defense or 0
    local told       = (require("crew.post").posted[me.name] or {}).self or {}
    local swing      = told.swing
    if (me.swing == nil and swing ~= nil) or me.armor ~= told.armor then
        crew.assigned = false
    end
    me.armor = told.armor
    me.swing = swing or me.swing
    me.flank = told.flank or me.flank
    me.bare  = type(told.bare) == "table" and told.bare or nil
    me.oid   = bot:oid()
    muster(brain, bot, crew, me, seen, map, now)
    me.weapon = M.weapons[me.name]
    wear(me, now, seen.buffs, seen.buff_left, now)
    for spell, ago in pairs(seen.cast_ago or {}) do
        local delay = (M.delays[me.name] or {})[spell]
        if delay ~= nil and now - ago + delay * 1000 > (me.ready[spell] or 0) then
            me.ready[spell] = now - ago + delay * 1000
        end
    end
    local last, delayed = M.last[me.name], seen.delayed
    if delayed ~= nil and last ~= nil and (magic.spells[last.spell] or {}).delay ~= nil and now - delayed.ago >= last.at then
        me.ready[last.spell] = math.max(me.ready[last.spell] or 0, now - delayed.ago + delayed.left)
    end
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
                member.glimpse = member.percent ~= nil and { hp = member.max_hp * ally.percent // 100, posted = member.posted } or nil
                member.percent = ally.percent
            end
            if member.glimpse ~= nil and member.glimpse.posted == member.posted then
                member.hp = member.glimpse.hp
            end
            drift(member, ally, now, crew.pace * crew.horizon // 2, me)
        end
    end
    local t3                   = clock()
    local found                = {}
    local mates                = names(seen.group)
    mates[#mates + 1]          = me.name
    local herd, unseen, fallen = brain:herd(bot, mates, now, now - crew.beat * 2)
    local who                  = {}
    for name, member in pairs(crew.members) do
        if member.oid ~= nil then
            who[member.oid] = name
        end
    end
    for oid, sight in pairs(herd or {}) do
        local mob                                   = crew.mobs[oid] or { oid = oid }
        crew.mobs[oid]                              = tactics.reached(crew, sight.x, sight.y) and tactics.dared(crew, sight, map) and mob or nil
        mob.acted                                   = sight.acted
        mob.period                                  = sight.period
        mob.lag                                     = sight.lag
        mob.chants                                  = sight.chants
        mob.x, mob.y                                = sight.x, sight.y
        mob.face                                    = sight.face
        mob.id                                      = sight.id
        mob.max_hp                                  = sight.max_hp
        mob.hp                                      = sight.hp
        mob.damage                                  = rain.blow(hunting.mobs[sight.id] or sight, 1, sight.damage)
        mob.defense                                 = sight.defense or 0
        mob.resists                                 = sight.resists
        mob.spell_resists                           = sight.spell_resists
        local answer                                = last ~= nil and (last.oid == nil and seen.ineffective_ago or last.oid == oid and seen.refused_ago) or nil
        local refused                               = answer ~= nil and now - answer or nil
        mob.cursed, mob.marks, mob.casts, mob.dealt = false, {}, {}, {}
        for name, hex in pairs(sight.hexes) do
            local spell  = magic.spells[name] or {}
            local effect = sight.effects[spell.effect or -1]
            local span   = (spell.buff_time or 0) * 1000
            local ends   = hex.ends
            if hex.laid ~= true then
                if effect ~= nil and effect >= hex.at then
                    for other, rival in pairs(sight.hexes) do
                        local known = magic.spells[other] or {}
                        if known.effect == spell.effect and tactics.kin(name, other) and rival.at <= effect then
                            span = math.min(span, (known.buff_time or 0) * 1000)
                        end
                    end
                    ends = effect + span
                elseif refused ~= nil and last.spell == name and refused >= last.at and hex.at <= last.at then
                    local brief = span
                    for other, known in pairs(magic.spells) do
                        if known.role == "DEBUFF" and tactics.kin(name, other) then
                            brief = math.min(brief, (known.buff_time or 0) * 1000)
                        end
                    end
                    ends = (effect or now) + brief
                end
                if ends ~= nil then
                    brain:laid(bot, oid, name, ends)
                else
                    mob.casts[name] = { at = hex.at }
                end
            end
            local shed = ends ~= nil and tactics.sheds(mob, name, math.max(hex.at, effect or hex.at), sight.effects) or nil
            if shed ~= nil then
                ends = shed
                brain:laid(bot, oid, name, ends)
            end
            if ends ~= nil then
                mob.marks[name] = ends
                mob.cursed      = mob.cursed or (spell.stats ~= nil and shed == nil)
            end
        end
        for by, amount in pairs(sight.dealt) do
            if who[by] ~= nil then
                mob.dealt[who[by]] = amount
            end
        end
        found[oid] = crew.mobs[oid] ~= nil or nil
    end
    for _, loss in ipairs(fallen or {}) do
        if tactics.raze(crew, loss) then
            local mob         = crew.mobs[loss.oid]
            M.felled[me.name] = (M.felled[me.name] or 0) + 1
            if mob ~= nil and ((mob.dealt or {})[me.name] or 0) > 0 then
                local kinds      = M.slain[me.name] or {}
                kinds[loss.id]   = (kinds[loss.id] or 0) + 1
                M.slain[me.name] = kinds
                M.touch(me.name)
            end
        end
    end
    for oid, mob in pairs(crew.mobs) do
        if found[oid] == nil then
            if (unseen or {})[oid] == nil then
                crew.mobs[oid] = nil
            elseif field.sees(crew.field, me.x, me.y, mob.x, mob.y) or tactics.sought(crew, oid) == false then
                crew.lost[oid] = tactics.hunted(crew, mob) and now or nil
                crew.mobs[oid] = nil
            end
        end
    end
    for oid in pairs(crew.lost) do
        if crew.mobs[oid] ~= nil or (unseen or {})[oid] == nil then
            crew.lost[oid] = nil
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
    return true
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
local rested = {}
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

function M.tally(book, falls)
    local kept  = book.fell or falls
    local added = falls >= kept and falls - kept or falls
    book.fell   = falls
    book.deaths = (book.deaths or 0) + added
    return added
end

local function ledger(brain, bot, me, action, now)
    local book = M.books[me.name]
    if book == nil or now - book.checked >= 2000 then
        local asked = brain:recall(bot, "ledger")
        local since = type(asked) == "table" and asked.since or nil
        if book == nil or book.since ~= since then
            book = { since = since, strikes = 0, uses = {}, hits = {}, fell = book ~= nil and book.fell or 0 }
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
    if spell ~= nil and action.count ~= nil then
        local hits              = book.hits[action.spell] or {}
        hits[#hits + 1]         = action.count
        book.hits[action.spell] = hits
        book.published          = nil
    end
    if M.tally(book, brain:falls(bot)) > 0 or book.published == nil or now - book.published >= 2000 then
        book.published = now
        brain:remember(bot, "ledger",
            {
                since = book.since,
                kills = M.felled[me.name] or 0,
                strikes = book.strikes,
                deaths = book.deaths,
                strike_hp = 0,
                cast = 0,
                damage = 0,
                uses = book.uses,
                hits = book
                    .hits
            })
    end
end

function M.swaying(order)
    return order.pile ~= nil and "loot" or "other"
end

function M.swayed(brain, bot, causes)
    local asked = brain:recall(bot, "ledger")
    local since = type(asked) == "table" and asked.since or nil
    if since == nil then
        return
    end
    local kept = brain:recall(bot, "sways")
    local same = type(kept) == "table" and kept.since == since
    local sums = { since = since }
    for _, cause in ipairs({ "loot", "other" }) do
        sums[cause] = (same and kept[cause] or 0) + (causes[cause] or 0)
    end
    brain:remember(bot, "sways", sums)
end

local function pledge(crew, me)
    local blast = crew.blaster == me.name and crew.blast or nil
    if blast == nil then
        return nil
    end
    local errands = {}
    for name, task in pairs(blast.tasks or {}) do
        errands[name] = task.post
    end
    return { spell = blast.spell, since = blast.since, fire = blast.fire == true, errands = errands }
end

local function withheld(crew, me)
    local spells = nil
    for spell in pairs(me.dead ~= true and crew.spared or {}) do
        spells        = spells or {}
        spells[spell] = true
    end
    return spells
end

local function announce(brain, bot, crew, me, seen, now)
    local buffs = {}
    for _, name in ipairs(seen.buffs or {}) do
        buffs[#buffs + 1] = name
    end
    brain:post(bot, {
        self = {
            name = me.name,
            level = seen.level,
            class = seen.class,
            promotion = seen.promotion,
            hp = me.hp,
            max_hp = me.max_hp,
            mp = me.mp,
            max_mp = me.max_mp,
            defense = me.defense,
            ghost = me.dead
        },
        spells = seen.spells,
        buffs = buffs,
        buff_left = seen.buff_left,
        world = { map = bot:map(), x = me.x, y = me.y },
        now = now,
        task = "CREW",
        course = brain:recall(bot, "course"),
        doing = brain:recall(bot, "doing"),
        short = me.short,
        dry = me.dry,
        buried = me.buried,
        scrolls = me.scrolls,
        reserve = me.reserve,
        stash = me.stash,
        pouring = me.pouring == true,
        corpse = me.lost,
        want = me.want,
        eased = me.eased,
        going = me.going ~= nil and { map = bot:map(), x = me.going.x, y = me.going.y } or nil,
        boxed = me.boxed == true,
        waits = waits(me, now),
        blast = pledge(crew, me),
        spared = withheld(crew, me),
        urge = crew.lead == me.name and crew.urge == true,
        go = crew.go == true,
        onward = crew.onward ~= nil and crew.onward.target or nil,
        fled = crew.fled ~= nil,
        flight = brain:recall(bot, "flight"),
        leaving = parting(crew, me.name, now)
    })
end

local function claimed(name, map, crewing)
    if crewing == "always" then
        return true
    end
    local floors = M.floors[name]
    return crewing ~= "never" and M.lapped[name] == nil and
        ((floors ~= nil and floors[map] == true) or M.gates[name] == map)
end

local function wild(brain, map)
    local grid = brain:grid(map)
    return grid ~= nil and grid.hunting == true and next(grid.spawns or {}) ~= nil
end

function M.musters(brain, plan)
    local reach              = links(brain)
    local found, wilds, seen = {}, {}, {}
    for _, map in ipairs(reach(plan.floors[1])) do
        if seen[map] == nil and lap.gate(plan, map, reach(map), nil, false) then
            seen[map]       = true
            local kept      = wild(brain, map) and wilds or found
            kept[#kept + 1] = map
        end
    end
    return #found > 0 and found or wilds
end

function M.entrances(brain, bot)
    local plan = M.plans[bot:name()]
    if plan == nil then
        return {}, nil
    end
    local found = M.musters(brain, plan)
    return found, plan.gate or found[1] or plan.floors[1]
end

function M.door(brain, bot, x, y)
    local plan   = M.plans[bot:name()]
    local grid   = plan ~= nil and brain:grid(bot:map()) or nil
    local listed = names(brain:observe(bot).group)
    local best   = nil
    for _, warp in ipairs(grid ~= nil and grid.warps or {}) do
        local apart = math.abs(warp.x - x) + math.abs(warp.y - y)
        if warp.dest == plan.floors[1] and (best == nil or apart < best.gap) then
            best = { map = bot:map(), x = warp.x, y = warp.y, range = 2 * math.max(#listed, 1), gap = apart }
        end
    end
    return best
end

function M.gathered(brain, bot, handing)
    local plan = M.plans[bot:name()]
    local here = {}
    for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
        here[floor] = true
    end
    local at   = bot:position()
    local mine = M.door(brain, bot, at[1], at[2])
    if mine ~= nil and mine.gap > mine.range then
        return false
    end
    for _, entry in ipairs(brain:roster(bot, names(brain:observe(bot).group))) do
        if entry.name ~= bot:name() and type(entry.profile) == "table" and here[entry.map] ~= true and M.holding(entry.profile, bot:map(), handing) == false then
            return false
        end
    end
    return true
end

function M.holding(profile, gate, handing)
    local doing = type(profile.doing) == "table" and profile.doing or {}
    return doing.gate == gate and (doing.reason == "gate" or doing.task == "CREW" or (handing == true and doing.reason == "share"))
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
    do
        local posted, known = nil, 0
        for _, entry in ipairs(brain:roster(bot, listed)) do
            if entry.name ~= name and type(entry.profile) == "table" then
                known = known + 1
                if entry.name == lead then
                    posted = entry.profile.course
                end
            end
        end
        local plan, keep = lap.course(mine, kept, posted, lead == name or others == 0, known >= others and mine ~= nil and mine.team == others + 1)
        if (lead == name or others == 0) and keep ~= kept then
            require("crew.post").share(brain, bot, "course", keep)
            log("debug", string.format("[crew:course] bot=%s ground=%s floors=%s", name, tostring(keep ~= nil and keep.name), keep ~= nil and table.concat(keep.floors, ",") or "-"))
        end
        if plan ~= nil then
            adopt(name, plan)
        elseif mine ~= nil then
            mine.open = true
            M.touch(name)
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
    if plan == nil or lap.gate(plan, map, links(brain)(map), heading, false) == false then
        return nil
    end
    for _, gate in ipairs(wild(brain, map) and M.musters(brain, plan) or { map }) do
        if gate == map then
            return map
        end
    end
    return nil
end

local function holders(crew)
    local said = {}
    for name, member in pairs(crew.members) do
        local raise = (crew.orders[name] or {}).raise
        if raise ~= nil then
            said[#said + 1] = string.format("%s:mp%.0f/%.0f:dead=%s:away=%s:dry=%s", name, member.mp or 0, raise.mp, tostring(member.dead == true), tostring(member.away == true),
                tostring(member.dry))
        end
    end
    return table.concat(said, ";")
end

local function flight(crew, me, order, now)
    local soon, pressed, awake = math.huge, 0, 0
    for _, mob in pairs(crew.mobs) do
        if field.beside(mob, me) then
            pressed = pressed + 1
            if (mob.still or 0) <= now then
                awake = awake + 1
                soon  = math.min(soon, math.max(mob.acted + mob.period, now) - now)
            end
        end
    end
    local function left(spell)
        return spell == nil and "none" or string.format("%.0f", math.max((me.ready[spell.spell] or 0) - now, 0))
    end
    return string.format(
        "[crew:flee] bot=%s by=%s why=%s raisable=%s hp=%.0f blow=%.0f peril=%.0f mp=%.0f pressed=%.0f awake=%.0f next=%.0f guard=%s stun=%s snare=%s heal=%s cornered=%s relief=%.0f recall=%s holders=%s",
        me.name, tostring(crew.fled.by), tostring(crew.fled.why), tostring(crew.raisable), me.hp, order.blow or 0, me.peril or -1, me.mp, pressed, awake,
        soon == math.huge and -1 or soon, left(order.guard), left(order.stun), left(order.snare), order.steady ~= nil and string.format("%.0f", order.steady.mp) or "none",
        tostring(tactics.cornered(crew, me)), #tactics.relief(crew, me), tostring(order.recall ~= nil), holders(crew))
end

local function declare(brain, bot, crew, me, now)
    local last = require("crew.post").posted[me.name]
    local urge = crew.lead == me.name and crew.urge == true
    local go   = crew.go == true
    local fled = crew.fled ~= nil
    local pour = me.pouring == true
    if last == nil or M.owns(brain, bot) or
        ((last.self.ghost == true) == me.dead and last.urge == urge and last.go == go and (last.fled == true) == fled and (last.pouring == true) == pour) then
        return
    end
    local here                    = bot:position()
    last.self.hp, last.self.ghost = me.dead and 0 or me.hp, me.dead
    last.world                    = { map = bot:map(), x = here[1], y = here[2] }
    last.urge, last.go, last.fled = urge, go, fled
    last.flight                   = brain:recall(bot, "flight")
    last.lead                     = crew.lead
    last.pouring                  = pour
    last.corpse                   = me.lost
    last.buried                   = me.buried
    last.now                      = now
    brain:post(bot, last)
end

function M.rescues(crew)
    local missing = {}
    for _, name in ipairs(crew.missing or {}) do
        missing[name] = true
    end
    for fallen, raiser in pairs(crew.rising or {}) do
        if fallen == raiser and missing[raiser] ~= true then
            return true
        end
    end
    for name, member in pairs(next(crew.rising or {}) ~= nil and crew.members or {}) do
        if missing[name] ~= true and state.present(member) and tactics.recovers(member, crew.orders[name]) then
            return true
        end
    end
    return false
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
        return (order.retreat ~= true or tactics.bound(crew)) and "ALONE" or nil
    end
    local fighting = crew.prey ~= nil and next(crew.prey) ~= nil
    if crew.fled ~= nil then
        return nil
    end
    local pressed = false
    for _, member in pairs(crew.gate ~= true and crew.members or {}) do
        pressed = pressed or (state.present(member) and (member.verge ~= nil or (member.fend or {}).act ~= nil))
    end
    if ((crew.absent or 0) > 0 and M.rescues(crew) == false and pressed == false) or (crew.gate == true and crew.advance ~= true and fighting == false) then
        return "APART"
    end
    if me.short == true and tactics.bound(crew) then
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
        pcall(function()
            log("debug", string.format("[crew:woke] bot=%s span=%.0f", name, crew.now - (rested[name] or crew.now)))
        end)
    end
    tactics.review(crew)
    pcall(function()
        M.leads = M.leads or {}
        if M.leads[name] ~= crew.lead then
            M.leads[name] = crew.lead
            local list    = {}
            for who, bent in pairs(crew.bents or {}) do
                local member    = crew.members[who]
                list[#list + 1] = string.format("%s:%.0f/%.0f/hp%.0f/sw%s/ar%s/df%.0f", who, bent.front, bent.stand, member.max_hp, tostring(member.swing), tostring(member.armor),
                    member.defense or 0)
            end
            table.sort(list)
            log("debug", string.format("[crew:lead] bot=%s lead=%s %s", name, tostring(crew.lead), table.concat(list, " ")))
        end
    end)
    local why = M.yield(crew, me)
    if owns then
        if why == "DEAD" or why == "ALONE" then
            idle(name, crewing, why == "DEAD" and "dead" or
                string.format("crew lead=%s healers=%d order=%s", tostring(crew.lead), #(crew.menders or {}), tostring(crew.orders[name] ~= nil)))
            return false, true
        end
    elseif why ~= nil then
        local parted = crew.gate == true and parting(crew, name, crew.now) or nil
        local held   = brain:recall(bot, "servicing")
        if parted ~= nil and parted.why ~= "lap" and (held == nil or held.at < parted.at) then
            brain:remember(bot, "servicing", { at = parted.at, leave = true })
        end
        declare(brain, bot, crew, me, crew.now)
        M.floors[name] = nil
        local count = 0
        for _ in pairs(crew.members) do
            count = count + 1
        end
        local _, pact = pcall(brain.pact, brain, bot)
        pact = type(pact) == "table" and pact or nil
        log("debug",
            string.format("[crew] bot=%s yield=%s map=%.0f members=%.0f lead=%s healers=%.0f order=%s missing=%s joining=%s pact=%s leaving=%s advance=%s bound=%s onward=%s", name,
                why, map, count,
                tostring(crew.lead), #(crew.menders or {}), tostring(crew.orders[name] ~= nil), table.concat(crew.missing or {}, "+"), tostring(me.joining),
                pact ~= nil and string.format("%s:%s:%.0f", tostring(pact.name), tostring(pact.held), pact.age or -1) or "-", tostring(crew.leaving),
                tostring(crew.advance), tostring(tactics.bound(crew)), crew.onward ~= nil and tostring(crew.onward.map) or "-"))
        return false, false
    end
    seens[name] = { me = me, seen = seen, now = crew.now }
    return true, false
end

function M.rejoin(brain, bot, floors)
    local name     = bot:name()
    M.floors[name] = floors
    M.gates[name]  = nil
    if floors ~= nil and M.ready(brain, bot) == true then
        return true
    end
    M.floors[name] = nil
    return false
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
    if action.kind == "pick" then
        local pile   = action.pile
        local money  = bot:money()
        local before = held(brain, bot)
        local heard  = true
        if pile.own == true then
            for _ = 1, #pile.oids do
                local got = false
                heard     = false
                if brain:active(bot) then
                    got, heard = brain:loot(bot)
                end
                if got == false then
                    break
                end
            end
        else
            errand.glean(brain, bot, pile.x, pile.y, M.keep(brain, bot, me.name))
        end
        local taken = bot:money() ~= money or held(brain, bot) ~= before
        if taken then
            me.looted = (me.looted or 0) + #pile.oids
            brain:remember(bot, "looted", me.looted)
            brain:picked(bot, pile.oid)
        end
        for _, oid in ipairs(pile.oids) do
            M.stuck[me.name][oid] = taken == false and heard ~= false or nil
        end
        M.touch(me.name)
        for at, other in ipairs(me.piles or {}) do
            if other == pile then
                table.remove(me.piles, at)
                break
            end
        end
        crew.orders[me.name].pile = nil
        log("debug",
            string.format("[crew:loot] bot=%s at=%.0f,%.0f items=%.0f taken=%s looted=%.0f own=%s age=%.0f mobs=%s", me.name, pile.x, pile.y, #pile.oids, tostring(taken),
                me.looted or 0,
                tostring(pile.own), crew.now - ((M.sighted[me.name] or {})[pile.oid] or crew.now), tostring(next(crew.mobs) ~= nil)))
    elseif action.kind == "swing" then
        pcall(function()
            local plan = crew.orders[me.name]
            if plan ~= nil and me.hp <= (plan.blow or 0) then
                log("debug",
                    string.format("[crew:act] bot=%s swing at=%.0f,%.0f hp=%.0f blow=%.0f modes=%s", me.name, me.x, me.y, me.hp, plan.blow or 0, table.concat(plan.modes or {}, "+")))
            end
        end)
        brain:swing(bot)
    elseif action.kind == "drink" then
        pcall(function()
            log("debug", string.format("[crew:act] bot=%s drink=%s hp=%.0f mp=%.0f stock=%.0f", me.name, tostring(action.item), me.hp, me.mp, (me.stock or {})[action.item] or 0))
        end)
        brain:use(bot, action.item)
    elseif action.kind == "wear" then
        local worn = errand.wear(brain, bot, action.item)
        log("debug", string.format("[crew:wear] bot=%s item=%s worn=%s", me.name, action.item, tostring(worn)))
    elseif action.kind == "cast" then
        pcall(function()
            local struck, seen = 0, 0
            local prey, hexed  = crew.mobs[action.prey], 0
            for _, mob in pairs(crew.mobs) do
                hexed = hexed + (mob.cursed == true and 1 or 0)
            end
            for _, nuke in ipairs((crew.orders[me.name] or {}).nukes or {}) do
                if nuke.spell == action.spell then
                    for _ in pairs(crew.mobs) do
                        seen = seen + 1
                    end
                    struck = hands.hits(crew, me, { shape = nuke.shape, box = nuke.box, limit = nuke.limit, damage = 1 }, crew.mobs[action.prey])
                end
            end
            for _, blast in ipairs((crew.orders[me.name] or {}).blasts or {}) do
                if blast.spell == action.spell then
                    seen = 0
                    for _ in pairs(crew.mobs) do
                        seen = seen + 1
                    end
                    struck = hands.hits(crew, me, { shape = "box", box = blast.reach, damage = 1 })
                end
            end
            log("debug",
                string.format("[crew:act] bot=%s cast=%s to=%s hp=%.0f mp=%.0f maxhp=%.0f maxmp=%.0f at=%.0f,%.0f struck=%.0f seen=%.0f prey=%s cursed=%s preyhp=%.0f hexed=%.0f",
                    me.name, tostring(action.spell), tostring(action.target), me.hp, me.mp, me.max_hp, me.max_mp, me.x, me.y, struck, seen, tostring(action.prey),
                    tostring(prey ~= nil and prey.cursed == true), prey ~= nil and prey.hp or -1, hexed))
            local order = crew.orders[me.name]
            local lead  = order ~= nil and order.lead ~= nil and crew.members[order.lead] or nil
            if order ~= nil and order.steady ~= nil and lead ~= nil and lead ~= me then
                log("debug",
                    string.format("[crew:tendview] bot=%s cast=%s lead=%s hp=%.0f/%.0f percent=%s slack=%s verge=%s peril=%s pressed=%s dead=%s", me.name, tostring(action.spell),
                        lead.name,
                        lead.hp, lead.max_hp, tostring(lead.percent), tostring(lead.slack), tostring(lead.verge), tostring(lead.peril), tostring(lead.pressed), tostring(lead.dead)))
            end
        end)
        local slot = me.spells[action.spell]
        if slot == nil then
            return
        end
        local cast      = magic.spells[action.spell]
        M.last[me.name] = { spell = action.spell, at = crew.now, oid = action.prey }
        if cast ~= nil and cast.delay ~= nil then
            local delays         = M.delays[me.name] or {}
            M.delays[me.name]    = delays
            delays[action.spell] = type(cast.delay) == "function" and cast.delay(select(2, tactics.flock(crew, me))) or cast.delay
        end
        if action.target ~= nil then
            local target = crew.members[action.target]
            if target ~= nil and target.oid ~= nil then
                brain:cast(bot, slot, target.oid, target.x, target.y)
            end
        elseif action.prey ~= nil then
            local prey = crew.mobs[action.prey]
            if prey ~= nil then
                brain:cast(bot, slot, prey.oid, prey.x, prey.y)
            end
        else
            local spell = magic.spells[action.spell]
            local prey  = action.oid ~= nil and crew.mobs[action.oid] or nil
            brain:cast(bot, slot)
            if prey ~= nil and spell ~= nil and spell.mark ~= nil then
                prey.marks               = prey.marks or {}
                prey.marks[action.spell] = crew.now + spell.mark.time * 1000
                brain:laid(bot, prey.oid, action.spell, prey.marks[action.spell])
            end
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
    last.corpse                = me.lost
    last.buried                = me.buried
    last.want                  = me.want
    last.eased                 = me.eased
    last.urge                  = crew.lead == me.name and crew.urge == true
    last.go                    = crew.go == true
    last.lead                  = crew.lead
    last.onward                = crew.onward ~= nil and crew.onward.target or nil
    last.fled                  = crew.fled ~= nil
    last.flight                = brain:recall(bot, "flight")
    last.pouring               = me.pouring == true
    last.looted                = me.looted
    last.blast                 = pledge(crew, me)
    last.spared                = withheld(crew, me)
    last.leaving               = parting(crew, me.name, now)
    last.gone                  = nil
    last.waits                 = waits(me, now)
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
    for _, name in ipairs(crew.menders or {}) do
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

function M.witness(crew, me, began, act, tx, ty)
    local now         = crew.now
    local view        = danger.view(crew, me.name)
    local mobs, mates = {}, {}
    for oid, mob in pairs(crew.mobs) do
        if math.abs(mob.x - me.x) + math.abs(mob.y - me.y) <= 4 then
            local aims      = mob.aims == nil and "?" or mob.aims == false and "-" or mob.aims
            mobs[#mobs + 1] = string.format("%s@%.0f,%.0f/to:%s/%.0f+%.0f/%.0f", tostring(oid), mob.x, mob.y, aims,
                now - (mob.acted or now), mob.period or 0, (mob.hp or 0) / 1000)
        end
    end
    for other, member in pairs(crew.members) do
        if other ~= me.name and member.x ~= nil then
            mates[#mates + 1] = string.format("%s@%.0f,%.0f%s", other, member.x, member.y, member.dead == true and "/dead" or "")
        end
    end
    table.sort(mobs)
    table.sort(mates)
    return string.format("t=%.0f sees=%s at=%.0f,%.0f due=%.0f to=%s hp=%.0f mobs=%s mates=%s", now - began, act, me.x, me.y, danger.at(view, me.x, me.y) - now,
        tx ~= nil and string.format("%.0f,%.0f/due%.0f", tx, ty, danger.at(view, tx, ty) - now) or "-", me.hp or -1, table.concat(mobs, " "), table.concat(mates, " "))
end

function M.depart(brain, bot)
    local name   = bot:name()
    local parted = M.parted[name]
    if parted == nil or parted.map == bot:map() then
        return
    end
    M.parted[name] = nil
    if parted.leaving == "lap" then
        if parted.plan ~= nil then
            M.lapped[name] = { name = parted.plan.name, maps = parted.plan.floors }
        end
        if brain:recall(bot, "course") ~= nil then
            require("crew.post").share(brain, bot, "course", nil)
        end
    elseif parted.leaving ~= nil or parted.recalled == true then
        if parted.stuffed ~= nil then
            M.hauled[name]                 = M.hauled[name] or {}
            M.hauled[name][parted.stuffed] = bot:item_count(parted.stuffed) or 0
            M.touch(name)
        end
        if parted.study ~= nil then
            lesson.left(brain, bot, parted.study)
        end
        brain:remember(bot, "servicing", { at = parted.at, leave = true })
    elseif parted.leg ~= nil then
        brain:remember(bot, "leg", parted.leg)
    end
end

function M.run(brain, bot)
    local name = bot:name()
    local map  = bot:map()
    local crew = fresh(brain, map, M.owns(brain, bot))
    if crew == nil then
        return false, "NO_FIELD"
    end
    M.parted[name]                      = nil
    local legs_free, hands_free, posted = 0, 0, 0
    local crossed                       = -math.huge
    local told, heard                   = nil, nil
    local noted, spent, wakes           = notes[name] or 0, 0, 0
    local quiet                         = nil
    local steps, acts, brawls           = 0, 0, 0
    local began                         = nil
    local cost                          = { look = 0, review = 0, legs = 0, hands = 0 }
    local traced                        = brain:recall(bot, "crewing") ~= nil or brain:recall(bot, "traced") == true
    local tally                         = {}
    local owns                          = M.owns(brain, bot)
    local fall, last                    = {}, nil
    local paced, sway, causes           = {}, 0, {}
    local scenes                        = {}
    local fled                          = nil
    local tasked                        = nil
    local schooled                      = {}
    local bounded                       = false
    local stayed                        = nil
    local function witness(crew, me, act, tx, ty)
        if traced and next(crew.mobs) ~= nil then
            local ok, text  = pcall(M.witness, crew, me, began, act, tx, ty)
            fall[#fall + 1] = { at = crew.now, text = ok and text or "witness=" .. tostring(text) }
        end
    end
    local function leave(reason)
        bot:unsubscribe()
        M.watched[name] = nil
        if reason == "REST" then
            rests[name] = stamp(crew)
            return true, reason
        end
        local last, parted = require("crew.post").posted[name], M.parted[name]
        if reason == "INTERRUPTED" and last ~= nil and parted ~= nil and (parted.recalled == true or parted.leaving ~= nil) then
            last.gone = map
            brain:post(bot, last)
        end
        local count = 0
        for _ in pairs(crew.members) do
            count = count + 1
        end
        if crew.toll ~= nil then
            brain:remember(bot, "worth", crew.toll)
        end
        log("debug", string.format("[crew] bot=%s leave=%s span=%.0f steps=%.0f acts=%.0f brawls=%.0f members=%.0f lead=%s healers=%.0f", name, reason,
            crew.now - (began or crew.now), steps, acts, brawls, count, tostring(crew.lead), #(crew.menders or {})))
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
            M.depart(brain, bot)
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
        local doing = me.task ~= nil and me.task.oid or nil
        if doing ~= tasked then
            local plan = crew.orders[name]
            log("debug", string.format("[crew:task] bot=%s from=%s to=%s at=%.0f,%.0f modes=%s", name, tostring(tasked), tostring(doing), me.x, me.y,
                table.concat(plan ~= nil and plan.modes or {}, "+")))
            tasked = doing
        end
        activity.floor(name, crew, me, still and (crew.onward ~= nil or tactics.swept(crew)))
        declare(brain, bot, crew, me, now)
        local lead = crew.lead ~= nil and crew.members[crew.lead] or nil
        if last == nil or me.hp ~= last.hp or me.mp ~= last.mp or me.dead ~= last.dead then
            local adjacent = 0
            for _, mob in pairs(crew.mobs) do
                adjacent = adjacent + ((math.abs(mob.x - me.x) + math.abs(mob.y - me.y) == 1) and 1 or 0)
            end
            fall[#fall + 1] = {
                at = now,
                text = string.format("t=%.0f hp=%.0f(%+.0f) mp=%.0f(%+.0f) at=%.0f,%.0f beside=%.0f pressed=%.0f slack=%s verge=%.0f peril=%.0f blow=%.0f lead=%.0f/%s",
                    now - began, me.hp, me.hp - (last ~= nil and last.hp or me.hp), me.mp, me.mp - (last ~= nil and last.mp or me.mp), me.x, me.y, adjacent, me.pressed or 0,
                    tostring(me.slack), me.verge or -1, me.peril or -1, (crew.orders[name] or {}).blow or 0, lead ~= nil and lead.hp or -1, tostring(lead ~= nil and lead.slack))
            }
            witness(crew, me, me.dead == true and "dead" or "change")
            pcall(function()
                if last ~= nil and me.hp < last.hp and me.dead ~= true and last.dead ~= true then
                    local beside = {}
                    for _, mob in pairs(crew.mobs) do
                        if math.abs(mob.x - me.x) + math.abs(mob.y - me.y) == 1 then
                            beside[#beside + 1] = string.format("%s@%.0f,%.0f/d%.0f/acted%.0f/to:%s", tostring(mob.oid), mob.x, mob.y, mob.damage or 0,
                                now - (mob.acted or now), mob.aims == nil and "?" or mob.aims == false and "-" or mob.aims)
                        end
                    end
                    log("debug", string.format("[crew:hit] bot=%s t=%.0f drop=%.0f blow=%.0f hp=%.0f facing=%s at=%.0f,%.0f beside=%s", name, now - began, last.hp - me.hp,
                        (crew.orders[name] or {}).blow or 0, me.hp, tostring(seen.facing), me.x, me.y, table.concat(beside, " ")))
                end
            end)
            if me.dead and (last == nil or last.dead ~= true) then
                for _, entry in ipairs(fall) do
                    log("debug", string.format("[crew:fall] bot=%s %s", name, entry.text))
                end
            end
            last = { hp = me.hp, mp = me.mp, dead = me.dead }
        end
        while #fall > 0 and now - fall[1].at > crew.pace * crew.horizon * 2 do
            table.remove(fall, 1)
        end
        if me.dead and crew.rising[name] == nil then
            pcall(function()
                log("debug", string.format("[crew:unraised] bot=%s raisable=%s mp=%.0f holders=%s", name, tostring(crew.raisable), me.mp, holders(crew)))
            end)
            M.unraised[name] = map
            return leave("DEAD")
        end
        local reviewed = clock()
        cost.review    = cost.review + (reviewed - looked)
        local why      = M.yield(crew, me)
        local wants    = me.short == true and "supply" or me.stuffed ~= nil and tactics.hauls(crew, me) and "stuffed" or me.study ~= nil and "lesson" or nil
        if stayed ~= me.stuffed and me.stuffed ~= nil and tactics.hauls(crew, me) == false then
            stayed = me.stuffed
            log("debug", string.format("[crew:haul] bot=%s map=%.0f item=%s haul=%.0f toll=%.5f trek=%.0f stays=true", name, map, tostring(me.stuffed), me.haul or 0,
                crew.toll or 0, crew.trek or 0))
        end
        if bounded == false and wants ~= nil and tactics.bound(crew) then
            bounded       = true
            local without = {}
            for other, member in pairs(crew.members) do
                if tactics.recall(member) == nil then
                    without[#without + 1] = other
                end
            end
            table.sort(without)
            log("debug", string.format("[crew:bound] bot=%s map=%.0f at=%.0f,%.0f wants=%s exits=%.0f walkable=%s norecall=%s", name, map, me.x, me.y, wants,
                #crew.field.exits, tostring(field.leave(crew.field) ~= nil), table.concat(without, "+")))
        end
        if why == "ALONE" or (why ~= nil and owns == false) then
            if owns == false then
                M.floors[name] = nil
            end
            return leave(why)
        end
        local level, kills = seen.level or 0, M.felled[name] or 0
        if seen.class == "NONE" and (schooled.level ~= level or schooled.kills ~= kills) then
            local beset = false
            for _, mob in pairs(crew.mobs) do
                beset = beset or math.abs(mob.x - me.x) + math.abs(mob.y - me.y) <= 1
            end
            if beset == false then
                schooled.level, schooled.kills = level, kills
                if lesson.due(brain, bot) ~= nil then
                    return leave("LESSON")
                end
            end
        end
        local order  = crew.orders[name]
        local follow = nil
        fled         = crew.fled ~= nil and fled or nil
        if crew.fled ~= nil and fled == nil then
            fled = true
            if crew.fled.why ~= "heard" then
                brain:remember(bot, "flight", (brain:recall(bot, "flight") or 0) + 1)
                publish(brain, bot, crew, me, seen, now)
            end
            pcall(function()
                log("debug", flight(crew, me, order, now))
            end)
        end
        local moves = brain:directed(name)
        if type(moves) == "table" then
            local rooted = false
            for spell, till in pairs(me.buffs or {}) do
                local found = magic.spells[spell]
                rooted      = rooted or (found ~= nil and found.trigger == "COVER" and till > now)
            end
            if moves.map ~= map or me.peril == 0 then
                traffic.drop(brain, name, moves, moves.map ~= map and "map" or "peril")
            else
                follow = traffic.follow(moves, name, me.x, me.y, {
                    rooted   = rooted,
                    warp     = function(x, y)
                        return brain:warp_at(map, x, y) == true
                    end,
                    directed = function(other)
                        return brain:directed(other)
                    end,
                    where    = function(other)
                        local member = crew.members[other]
                        if member ~= nil and member.elsewhere == nil then
                            return member
                        end
                        return brain:ally(bot, other)
                    end,
                    fallen   = function(other)
                        local member = crew.members[other]
                        return member ~= nil and member.dead == true
                    end,
                    mob      = function(x, y)
                        for _, mob in pairs(crew.mobs) do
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
                    brain:direct(name, moves)
                end
                if follow.kind == "cancel" then
                    traffic.drop(brain, name, moves, follow.why)
                    follow = nil
                elseif follow.kind == "done" then
                    log("debug", string.format("[crew:traffic] bot=%s ends %s in %.0fms", name, tostring(moves.id), now - (moves.made or now)))
                    brain:direct(name, nil)
                    follow = nil
                end
            end
        elseif name == crew.lead then
            M.jammed[name] = traffic.loosen(brain, bot, map, crew, M.jammed[name])
        end
        me.planned = follow ~= nil
        if now >= legs_free or (me.boxed == true and legs.boxed(crew, me, order) == false) then
            local direction, wake, pile = nil, nil, nil
            if follow ~= nil then
                direction = follow.kind == "step" and field.toward(me.x, me.y, follow.x, follow.y) or nil
                wake      = now + crew.pace
            else
                direction, wake, pile = legs.run(crew, me, order)
                local jam = me.jammed
                if direction == nil and jam ~= nil then
                    local spots = { string.format("%d,%d>%d,%d", me.x, me.y, jam.x, jam.y) }
                    for _, tile in ipairs(brain:occupied(bot) or {}) do
                        spots[#spots + 1] = string.format("%d,%d", tile.x, tile.y)
                    end
                    local key = table.concat(spots, " ")
                    if M.crossed[name] ~= key then
                        M.crossed[name] = key
                        traffic.untangle(brain, bot, { range = jam.range }, { x = jam.x, y = jam.y, gx = jam.gx, gy = jam.gy }, now)
                    end
                end
            end
            pcall(function()
                M.probed = M.probed or {}
                if direction == nil and next(crew.mobs) == nil and now - (M.probed[name] or 0) >= 2000 then
                    M.probed[name] = now
                    local lead     = crew.members[crew.lead]
                    local sides    = {}
                    for side = 1, 4 do
                        local sx, sy, skey = field.walk(crew.field, me.x, me.y, side)
                        local holder       = sx ~= nil and crew.taken[skey] or nil
                        sides[#sides + 1]  = string.format("%d:%s", side, sx == nil and "#" or holder == nil and "." or
                            (crew.members[holder.name or ""] == holder and ("m:" .. holder.name)) or (holder.oid ~= nil and ("o:" .. tostring(holder.oid))) or
                            string.format("x:%.0f,%.0f", holder.x or -1, holder.y or -1))
                    end
                    local near = {}
                    for _, other in ipairs(brain:occupied(bot) or {}) do
                        if math.abs(other.x - me.x) + math.abs(other.y - me.y) <= 3 then
                            near[#near + 1] = string.format("%.0f,%.0f", other.x, other.y)
                        end
                    end
                    log("debug",
                        string.format(
                            "[crew:probe] bot=%s at=%.0f,%.0f lead=%.0f,%.0f modes=%s wake=%.0f held=%.0f boxed=%s advance=%s settled=%s bound=%s sees=%s sides=%s occupied=%s chief=%s ordered=%s closed=%s urge=%s heard=%s",
                            name, me.x, me.y, lead.x, lead.y, table.concat(order.modes or {}, "+"), (wake or math.huge) == math.huge and -1 or wake - now,
                            (me.held or 0) - now, tostring(me.boxed), tostring(crew.advance), tostring(crew.settled ~= nil), tostring(crew.bound ~= nil and crew.bound.map),
                            tostring(field.sees(crew.field, lead.x, lead.y, me.x, me.y)), table.concat(sides, " "), table.concat(near, " "), tostring(crew.chief),
                            tostring(crew.ordered),
                            tostring(crew.closed ~= nil), tostring(crew.urge), (function()
                                local list = {}
                                for who, said in pairs(crew.heard or {}) do
                                    list[#list + 1] = string.format("%s:%s", who, tostring(said.urge))
                                end
                                table.sort(list)
                                return table.concat(list, ",")
                            end)()))
                end
            end)
            legs_free = math.min(now + crew.pace, wake or math.huge)
            if direction == nil then
                witness(crew, me, "stay")
            end
            if pile ~= nil then
                act(brain, bot, crew, me, { kind = "pick", pile = pile })
                tally.pick = (tally.pick or 0) + 1
            end
            still = still and direction == nil and (wake or math.huge) == math.huge
            local door, hop = false, false
            if direction ~= nil then
                door, hop = legs.exits(crew, me, order, direction)
            end
            if door then
                local leaving  = order.retreat ~= true and crew.leaving or nil
                local bound    = order.retreat ~= true and leaving == nil and crew.bound or nil
                crossed        = now
                M.parted[name] = hop and M.parted[name] or {
                    map = map,
                    leaving = leaving,
                    plan = M.plans[name],
                    stuffed = me.stuffed,
                    study = me.study,
                    at = now,
                    leg = bound ~= nil and crew.gate ~= true and lap.leg(crew.plan, map, brain:recall(bot, "leg"), bound.target or bound.map, now) or nil
                }
                brain:unlatch(bot, direction - 1)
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
                    if order.pile ~= nil and next(crew.mobs) ~= nil then
                        log("debug", string.format("[crew:fetch] bot=%s at=%.0f,%.0f to=%.0f,%.0f pile=%.0f,%.0f", name, me.x, me.y, tx, ty, order.pile.x, order.pile.y))
                    end
                    pcall(function()
                        if next(crew.mobs) ~= nil and ((crew.field.faces[key] or 4) <= 2 or me.hp <= (order.blow or 0)) then
                            log("debug",
                                string.format("[crew:corner] bot=%s from=%.0f,%.0f to=%.0f,%.0f faces=%.0f space=%.0f modes=%s hp=%.0f near=%s pressed=%.0f", name, me.x, me.y, tx,
                                    ty,
                                    crew.field.faces[key] or -1, crew.field.space[key] or -1, table.concat(order.modes or {}, "+"), me.hp, sketch(crew, me), me.pressed or 0))
                        end
                        M.strides = M.strides or {}
                        M.strides[name] = { fx = me.x, fy = me.y, tx = tx, ty = ty, at = now }
                    end)
                    witness(crew, me, "step", tx, ty)
                    brain:step(bot, direction - 1)
                    local scene = 0
                    for oid, mob in pairs(crew.mobs) do
                        scene = scene + oid * (mob.x * crew.field.height + mob.y + 1)
                    end
                    for _, member in pairs(crew.members) do
                        if member ~= me then
                            scene = scene + #member.name * (member.x * crew.field.height + member.y + 1)
                        end
                    end
                    local still = scenes[#scenes - 1] == scene
                    scenes[#scenes + 1] = scene
                    if #scenes > 3 then
                        table.remove(scenes, 1)
                    end
                    local back = paced[#paced - 1]
                    paced[#paced + 1] = key
                    if #paced > 3 then
                        table.remove(paced, 1)
                    end
                    local swayed = sway
                    sway = (back == key and #paced == 3) and sway + 1 or 0
                    if sway > 0 then
                        local cause   = M.swaying(order)
                        causes        = sway == 1 and {} or causes
                        causes[cause] = (causes[cause] or 0) + 1
                    end
                    if sway == 0 and swayed >= 3 then
                        log("debug", string.format("[crew:swayed] bot=%s times=%.0f at=%.0f,%.0f loot=%.0f other=%.0f", name, swayed, me.x, me.y, causes.loot or 0,
                            causes.other or 0))
                        M.swayed(brain, bot, causes)
                    end
                    if sway == 3 then
                        local sides, others = {}, {}
                        for side = 1, 4 do
                            local sx, sy, skey = field.walk(crew.field, me.x, me.y, side)
                            local holder       = sx ~= nil and crew.taken[skey] or nil
                            sides[#sides + 1]  = string.format("%d:%s", side, sx == nil and "#" or holder == nil and "." or (holder.name or ("m" .. tostring(holder.oid))))
                        end
                        for other, member in pairs(crew.members) do
                            if other ~= name then
                                local plan          = crew.orders[other] or {}
                                others[#others + 1] = string.format("%s@%.0f,%.0f/%s/want=%s", other, member.x, member.y, table.concat(plan.modes or {}, "+"),
                                    type(member.want) == "table" and string.format("%.0f,%.0f", member.want.x or -1, member.want.y or -1) or "-")
                            end
                        end
                        log("debug",
                            string.format(
                                "[crew:sway] bot=%s still=%s from=%.0f,%.0f to=%.0f,%.0f modes=%s chase=%s pile=%s want=%s cornered=%s near=%s pressed=%.0f sides=%s others=%s",
                                name, tostring(still), me.x, me.y, tx, ty, table.concat(order.modes or {}, "+"),
                                me.chase ~= nil and string.format("%.0f,%.0f", me.chase.x, me.chase.y) or "-",
                                order.pile ~= nil and string.format("%.0f,%.0f", order.pile.x, order.pile.y) or "-",
                                type(me.want) == "table" and string.format("%.0f,%.0f", me.want.x or -1, me.want.y or -1) or tostring(me.want), tostring(me.cornered),
                                sketch(crew, me),
                                me.pressed or 0, table.concat(sides, " "), table.concat(others, " ")))
                    end
                    legs_free             = math.max(now + crew.pace, wake or 0)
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
            brawls       = brawls + (order.brawl == true and 1 or 0)
            local pulled = me.pulled
            if pulled ~= nil and now >= pulled.at + crew.beat then
                me.missed = (me.ready[pulled.spell] or 0) <= pulled.at and pulled or nil
                me.pulled = nil
                if me.missed ~= nil then
                    log("debug",
                        string.format("[crew:missed] bot=%s spell=%s at=%.0f,%.0f mob=%.0f,%.0f now=%.0f,%.0f", name, pulled.spell, pulled.x, pulled.y, pulled.mx, pulled.my, me.x,
                            me.y))
                end
            end
            local poured = me.pouring == true
            local action = hands.run(crew, me, order)
            if action ~= nil and order.charge ~= nil and action.spell == order.charge.spell and now - crossed < crew.pace then
                action = nil
            end
            local dealt = {}
            for oid, mob in pairs(crew.mobs) do
                for spell, cast in pairs(mob.casts or {}) do
                    if cast.at == crew.now then
                        brain:casting(bot, oid, spell, cast.at)
                    end
                end
                dealt[oid] = (mob.dealt or {})[me.name] or 0
            end
            brain:dealt(bot, dealt)
            declare(brain, bot, crew, me, now)
            if poured ~= (me.pouring == true) then
                pcall(function()
                    log("debug", string.format("[crew:pouring] bot=%s on=%s mp=%.0f t=%.0f", name, tostring(me.pouring == true), me.mp, now))
                end)
            end
            if action ~= nil and action.lane ~= nil then
                action.lane.at = now
                me.pulled      = action.lane
            end
            still = still and action == nil and me.dead == false
            if action ~= nil then
                me.swung   = action.kind == "swing" and now + crew.swing or me.swung
                me.casting = action.kind ~= "swing" and action.kind ~= "turn" and now + crew.beat or me.casting
                hands_free = math.min(action.kind == "swing" and math.max(me.casting or 0, now) or math.max(me.casting or 0, now + crew.beat),
                    me.nigh == true and math.max(me.swung or now, now) or math.huge)
                if action.recall == true then
                    M.parted[name] = {
                        map = map,
                        leaving = crew.leaving,
                        recalled = true,
                        plan = M.plans[name],
                        stuffed = crew.leaving ~= nil and me.stuffed or nil,
                        study = crew.leaving ~= nil and me.study or nil,
                        at = now
                    }
                    local landed = brain:jump(bot, action.spell or action.item)
                    log("debug",
                        string.format("[crew] bot=%s recall=%s map=%.0f why=%s at=%.0f,%.0f landed=%s", name, action.spell or action.item, map, tostring(crew.leaving), me.x, me.y,
                            tostring(landed)))
                else
                    act(brain, bot, crew, me, action)
                end
                ledger(brain, bot, me, action, now)
                acts            = acts + 1
                local label     = string.format("%s>%s", action.spell or action.item or action.kind, tostring(action.target or action.prey or action.oid or action.count or ""))
                tally[label]    = (tally[label] or 0) + 1
                fall[#fall + 1] = { at = now, text = string.format("t=%.0f act=%s", now - began, label) }
            else
                hands_free = me.held ~= nil and math.min(me.held, math.max(now + crew.pace, me.casting or 0)) or now + crew.pace
            end
            me.held = nil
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
                    "[crew:tick] bot=%s kind=%s t=%.0f hp=%.0f%% mp=%.0f%% at=%.0f,%.0f mobs=%.0f beside=%.0f steps=%.0f acts=%.0f brawls=%.0f wakes=%.0f cpu=%.2fms/s look=%.2f review=%.2f legs=%.2f hands=%.2f lead=%.0f,%.0f prey=%s seen=%s parts=%s plan=%s did=%s",
                    name,
                    string.format("%s/%s/%s", order.legs, table.concat(order.modes or {}, "+"),
                        order.pile ~= nil and string.format("%d,%d", order.pile.x, order.pile.y) or "-"), now - began, me.hp * 100 / math.max(me.max_hp, 1),
                    me.mp * 100 / math.max(me.max_mp, 1), me.x, me.y, count, me.pressed or 0,
                    steps, acts, brawls, wakes, spent / math.max(now - began, 1), cost.look / math.max(now - began, 1), cost.review / math.max(now - began, 1),
                    cost.legs / math.max(now - began, 1), cost.hands / math.max(now - began, 1), crew.members[crew.lead].x, crew.members[crew.lead].y, sketch(crew, me),
                    table.concat(spots, " "),
                    string.format("observe:%.2f muster:%.2f ally:%.2f mobs:%.2f taken:%.2f", crew.parts.observe / math.max(now - began, 1),
                        crew.parts.muster / math.max(now - began, 1),
                        crew.parts.ally / math.max(now - began, 1), crew.parts.mobs / math.max(now - began, 1), crew.parts.taken / math.max(now - began, 1)),
                    string.format("hunted:%s swept:%s urge:%s go:%s onward:%s leaving:%s goal:%s burst:%s felled:%d econ:%s corner:%s chase:%s lying:%s",
                        crew.prey == nil and "all" or tostring(#(function()
                            local list = {}
                            for oid in pairs(crew.prey) do
                                list[#list + 1] = oid
                            end
                            return list
                        end)()), tostring(tactics.swept(crew)), tostring(crew.urge), tostring(crew.go), crew.onward ~= nil and tostring(crew.onward.map) or "-",
                        tostring(crew.leaving),
                        crew.goal ~= nil and string.format("%d,%d", crew.goal.x, crew.goal.y) or "-",
                        tostring(crew.burst == name), M.felled[name] or 0, economy(crew), tostring(me.cornered),
                        me.chase ~= nil and string.format("%d,%d", me.chase.x, me.chase.y) or "-", (function()
                            local count, oldest = 0, 0
                            for _, since in pairs(M.sighted[name] or {}) do
                                count, oldest = count + 1, math.max(oldest, now - since)
                            end
                            return string.format("%.0f/%.0f", count, oldest)
                        end)()),
                    recount(tally)))
            tally = {}
        end
        local news = ail.news(me)
        if now - posted >= crew.pace * 2 or still or me.want ~= told or news ~= heard then
            posted, told, heard = now, me.want, news
            publish(brain, bot, crew, me, seen, now)
        end
        if still then
            pcall(function()
                local charge = order ~= nil and order.charge or nil
                log("debug",
                    string.format(
                        "[crew:rest] bot=%s casting=%.0f held=%.0f mp=%.0f/%.0f hp=%.0f/%.0f charge=%s parched=%s legs=%s modes=%s advance=%s settled=%s lead=%s at=%.0f,%.0f", name,
                        (me.casting or now) - now, (me.held or now) - now, me.mp, me.max_mp or 0, me.hp, me.max_hp or 0, charge ~= nil and charge.spell or "-",
                        charge ~= nil and tostring(tactics.parched(me, charge, 1)) or "-", order ~= nil and tostring(order.legs) or "-",
                        order ~= nil and table.concat(order.modes or {}, "+") or "-", tostring(crew.advance), tostring(crew.settled), tostring(crew.lead), me.x, me.y))
            end)
            rested[name] = now
            return leave("REST")
        end
        spent      = spent + (clock() - start)
        wakes      = wakes + 1
        local wake = math.min(legs_free, hands_free) - now
        if brain.idle ~= nil then
            brain:idle(bot, order ~= nil and "CREW/" .. table.concat(order.modes or {}, "+") or "CREW/", false)
        end
        bot:sleep(math.floor(math.max(wake, M.tick)))
    end
end

return M
