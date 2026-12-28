local bench    = require("test.bench")
local grids    = require("sim.grid")
local profiles = require("test.profiles")

local function world(mobs, timers, crewing)
    timers      = timers or { names = {}, left = {} }
    local grid  = grids.load(1494)
    local clock = 1000000
    local sent  = { steps = 0, casts = {}, aimed = {}, swings = 0, posts = 0, sleeps = 0 }
    local seats = {}
    local function seat(name, profile, x, y)
        local base  = profiles[profile]
        local known = {}
        for slot, spell in ipairs(base.spells) do
            known[slot] = { slot = slot, name = spell }
        end
        seats[name] = { name = name, profile = profile, x = x, y = y, hp = base.hp, max_hp = base.hp, mp = base.mp, max_mp = base.mp, spells = known, oid = 100 + #known + x }
    end
    seat("lead", "warrior4", 9, 20)
    seat("mend", "poet4", 9, 23)
    seat("more", "poet4", 11, 23)
    local group = "group\n  * lead\n    mend\n    more"
    local brain = {}
    grid.warped = string.rep("\0", grid.width * grid.height)
    function brain:grid()
        return grid
    end
    function brain:links()
        local found = {}
        for _, warp in ipairs(grid.warps or {}) do
            found[#found + 1] = warp.dest
        end
        return found
    end
    function brain:observe(bot)
        local own = seats[bot.name_]
        return {
            now = clock,
            hp = own.hp,
            max_hp = own.max_hp,
            mp = own.mp,
            max_mp = own.max_mp,
            ghost = own.dead == true,
            level = 99,
            class = profiles[own.profile].class,
            promotion = 4,
            facing = 0,
            defense = 0,
            buffs = timers.names,
            buff_left = timers.left,
            cast_ago = timers.cast,
            refused_ago = timers.refused,
            ineffective_ago = timers.ineffective,
            delayed = timers.delayed,
            spells = own.spells,
            grouping = true,
            group = group
        }
    end
    function brain:roster(bot)
        local found = {}
        for name, own in pairs(seats) do
            if name ~= bot.name_ and own.told ~= nil then
                table.insert(found, { name = name, map = own.map or 1494, profile = own.told })
            elseif name ~= bot.name_ then
                table.insert(found,
                    {
                        name = name,
                        map = own.map or 1494,
                        profile = {
                            self = { hp = own.hp, max_hp = own.max_hp, mp = own.mp, max_mp = own.max_mp, ghost = own.dead == true },
                            spells = own.spells,
                            buffs = timers.names,
                            buff_left = timers.left,
                            world = { map = 1494, x = own.x, y = own.y },
                            corpse = own.corpse,
                            buried = own.buried,
                            dry = own.dry,
                            doing = own.doing,
                            now = clock
                        }
                    })
            end
        end
        return found
    end
    function brain:ally(_, name)
        local own = seats[name]
        return { oid = own.oid, x = own.x, y = own.y, percent = (own.shown or own.hp) * 100 // own.max_hp }
    end
    function brain:prey()
        return mobs
    end
    sent.herd   = {}
    sent.fallen = {}
    local function kept(oid)
        sent.herd[oid] = sent.herd[oid] or { hexes = {}, dealt = {} }
        return sent.herd[oid]
    end
    function brain:herd(_, _, now, stale)
        for _, mob in pairs(sent.herd) do
            for spell, hex in pairs(mob.hexes) do
                if (hex.laid and hex.ends <= now) or (hex.laid == false and hex.at <= stale) then
                    mob.hexes[spell] = nil
                end
            end
        end
        local view, unseen = {}, {}
        for _, sight in ipairs(mobs) do
            local state = kept(sight.oid)
            state.acted = sight.acted or state.acted or now - (sight.speed or 1000)
            view[sight.oid] = {
                id      = sight.id,
                x       = sight.x,
                y       = sight.y,
                face    = sight.face,
                max_hp  = sight.hp or 0,
                hp      = math.floor((sight.hp or 0) * (sight.ratio or 1)),
                damage  = sight.damage or 0,
                acted   = state.acted,
                period  = sight.speed or 1000,
                effects = sight.effects or {},
                hexes   = state.hexes,
                dealt   = state.dealt
            }
        end
        for oid in pairs(sent.herd) do
            unseen[oid] = view[oid] == nil and sent.fallen[oid] == nil or nil
        end
        local fallen = {}
        for oid, loss in pairs(sent.fallen) do
            fallen[#fallen + 1] = { oid = oid, id = loss.id, at = loss.at }
        end
        return view, unseen, fallen
    end
    sent.hoard = {}
    function brain:hoard(_, _, now, _, watch)
        return require("crew.loot").remember(sent.hoard, watch.found, watch.x, watch.y, now)
    end
    function brain:picked(_, oid)
        sent.hoard[oid] = nil
    end
    function brain:casting(_, oid, spell, at)
        local found = kept(oid).hexes[spell]
        if found == nil or found.laid == false then
            kept(oid).hexes[spell] = { laid = false, at = at }
        end
    end
    function brain:laid(_, oid, spell, ends)
        kept(oid).hexes[spell] = { laid = true, at = (kept(oid).hexes[spell] or { at = 0 }).at, ends = ends }
    end
    function brain:dealt(who, amounts)
        for oid, amount in pairs(amounts) do
            kept(oid).dealt[who:oid()] = amount > 0 and amount or nil
        end
    end
    local stored = {}
    function brain:recall(who, key)
        return key == "crewing" and crewing or (stored[who:name()] or {})[key]
    end
    function brain:remember(who, key, value)
        stored[who:name()]      = stored[who:name()] or {}
        stored[who:name()][key] = value
    end
    function brain:occupied()
        return {}
    end
    local plans = {}
    function brain:directed(name)
        return plans[name]
    end
    function brain:direct(name, plan)
        plans[name] = plan
    end
    function brain:untangle()
        return nil
    end
    function brain:warp_at()
        return false
    end
    function brain:worn()
        return {}
    end
    function brain:inventory()
        return {}
    end
    function brain:items()
        return {}
    end
    function brain:death()
        return nil
    end
    function brain:active()
        return sent.sleeps < 40
    end
    function brain:unlatch()
        return false
    end
    function brain:step(bot, direction)
        local own    = seats[bot.name_]
        own.x, own.y = own.x + ({ [0] = 0, 1, 0, -1 })[direction], own.y + ({ [0] = -1, 0, 1, 0 })[direction]
        sent.steps   = sent.steps + 1
    end
    function brain:face()
    end
    function brain:swing()
        sent.swings = sent.swings + 1
    end
    function brain:use()
    end
    function brain:jump()
        return false
    end
    function brain:cast(bot, slot, oid)
        local spell       = seats[bot.name_].spells[slot].name
        sent.casts[spell] = (sent.casts[spell] or 0) + 1
        sent.aimed[spell] = oid
    end
    function brain:post(_, told)
        sent.posts, sent.told = sent.posts + 1, told
    end
    local function bot(name)
        local it = { name_ = name }
        function it:name()
            return name
        end
        function it:map()
            return 1494
        end
        function it:position()
            return { seats[name].x, seats[name].y }
        end
        function it:oid()
            return seats[name].oid
        end
        function it:item_count()
            return 0
        end
        function it:sleep(ms)
            assert(ms > 0, "sleep must be positive")
            clock       = clock + ms
            sent.sleeps = sent.sleeps + 1
        end
        local watched = {}
        function it:subscribe(spec)
            watched[#watched + 1] = spec
            return #watched
        end
        function it:unsubscribe(id)
            if id ~= nil then
                watched[id] = false
            else
                watched = {}
            end
        end
        function it:changes()
            local found = {}
            for id, spec in ipairs(watched) do
                if spec ~= false and (spec.topic == "mate" or spec.topic == "seat") then
                    for _, entry in ipairs(brain:roster(it, { spec.name })) do
                        if entry.name == spec.name then
                            found[#found + 1] = { id = id, topic = spec.topic, name = spec.name, value = spec.topic == "mate" and entry.profile or entry.map }
                        end
                    end
                elseif spec ~= false then
                    found[#found + 1] = { id = id, topic = spec.topic, name = "" }
                end
            end
            return found
        end
        return it
    end
    return brain, bot, sent, seats
end

local function storied(crossed, floors, idle)
    local online                  = require("crew.online")
    local brain, bot, sent, seats = world({})
    local grid                    = brain:grid()
    local door                    = 28 * grid.width + 4
    grid.warps                    = { { x = 4, y = 28, dest = 7 } }
    grid.warped                   = string.rep(string.char(0), door) .. string.char(1) .. string.rep(string.char(0), grid.width * grid.height - door - 1)
    seats.lead.x, seats.lead.y    = 5, 28
    seats.mend.x, seats.mend.y    = 7, 28
    seats.more.x, seats.more.y    = 8, 28
    local kept, maps              = {}, {}
    local roster                  = brain.roster
    function brain:roster(who)
        local found = roster(self, who)
        for _, entry in ipairs(found) do
            entry.map           = maps[entry.name] or 1494
            entry.profile.task  = (idle or {})[entry.name] == nil and "CREW" or nil
            entry.profile.urge  = true
            entry.profile.go    = true
            entry.profile.doing = (kept[entry.name] or {}).doing or (maps[entry.name] == nil and { gate = 1494, task = "CREW" } or nil)
        end
        return found
    end
    local ally = brain.ally
    function brain:ally(who, name)
        return maps[name] == nil and ally(self, who, name) or nil
    end
    function brain:recall(who, key)
        return (kept[who.name_] or {})[key]
    end
    function brain:remember(who, key, value)
        kept[who.name_]      = kept[who.name_] or {}
        kept[who.name_][key] = value
    end
    function brain:unlatch()
        return false
    end
    function brain:step(who, direction)
        local own  = seats[who.name_]
        local x, y = own.x + ({ [0] = 0, 1, 0, -1 })[direction], own.y + ({ [0] = -1, 0, 1, 0 })[direction]
        if y * grid.width + x == door then
            maps[who.name_] = 7
        else
            own.x, own.y = x, y
        end
        sent.steps = sent.steps + 1
    end
    local function member(name)
        local it = bot(name)
        function it:map()
            return maps[name] or 1494
        end
        online.floors[name]                                            = { [1494] = true, [7] = true }
        online.plans[name]                                             = { name = "ground", floors = floors or { 1494, 7 } }
        online.carried[name], online.scouts[name], online.lapped[name] = nil, nil, nil
        online.parted[name]                                            = nil
        return it
    end
    online.fields[1494], online.links[1494] = nil, nil
    for _, name in ipairs(crossed or {}) do
        maps[name] = 7
    end
    return online, brain, member, kept, maps, seats
end

log = log or function()
end
clock = clock or function()
    return 0
end

local function mourned(options)
    local online                  = require("crew.online")
    local mobs                    = {}
    local brain, bot, sent, seats = world(mobs)
    local lead, own               = bot("lead"), seats.lead
    local kinds                   = { "동동주", "노란비서", "호박" }
    local bag, floor, death       = {}, {}, nil
    local tries, spot             = 0, { x = own.x, y = own.y }
    online.stuck.lead             = nil
    local function fall()
        own.dead, own.hp = true, 0
        death            = { map = 1494, x = spot.x, y = spot.y, left = 1000, fell = 1, items = {} }
    end
    for oid, name in ipairs(kinds) do
        floor[oid] = { oid = oid, x = spot.x, y = spot.y, names = { name } }
    end
    local observe = brain.observe
    function brain:observe(who)
        local seen = observe(self, who)
        seen.beast, seen.bag, seen.capacity = 0, #bag, 26
        return seen
    end
    function lead:money()
        return 0
    end
    function brain:item()
        return nil
    end
    function brain:items()
        local found = {}
        for _, item in pairs(floor) do
            found[#found + 1] = item
        end
        return found
    end
    function brain:inventory()
        return bag
    end
    function brain:death()
        return death
    end
    function brain:bury()
        death = nil
    end
    function brain:loot()
        tries = tries + 1
        if death == nil then
            fall()
            if options.late then
                own.dead, own.hp = false, own.max_hp
            end
            return false, true
        end
        local answer = options.answer ~= nil and options.answer(tries) or "all"
        if answer == "lost" then
            return false, false
        end
        local taken = 0
        for oid, item in pairs(floor) do
            if item.x == own.x and item.y == own.y and (answer == "all" or (answer == "one" and taken == 0)) then
                bag[#bag + 1] = { slot = #bag, name = item.names[1], count = 1 }
                floor[oid]    = nil
                taken         = taken + 1
            end
        end
        return taken > 0, true
    end
    local function run()
        sent.sleeps = 0
        for _, watched in pairs(online.watched) do
            watched.dirty.all = true
        end
        online.run(brain, lead)
    end
    if options.dying then
        run()
        bench.equal(own.dead == true, options.late ~= true, "it dies while it picks")
    else
        fall()
    end
    own.dead, own.hp = false, own.max_hp
    own.x, own.y     = spot.x, spot.y + 1
    if options.gone then
        floor = {}
    end
    tries = 0
    if options.held then
        mobs[1] = { oid = 77, id = 1, x = spot.x, y = spot.y, face = 0, hp = 1000000000, damage = 1, speed = 1000 }
        run()
        bench.equal(tries, 0, "out of reach")
        bench.equal(death ~= nil, true, "still to take")
        mobs[1] = nil
    end
    for _ = 1, 3 do
        run()
    end
    return #bag, death, tries
end

return {
    { "ready only on a floor the old brain hunts", function()
        local online           = require("crew.online")
        local brain, bot, _, _ = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local lead             = bot("lead")
        online.floors.lead     = nil
        assert(online.ready(brain, lead) == false)
        online.floors.lead = { [1] = true }
        assert(online.ready(brain, lead) == false, "ready on another floor")
        online.floors.lead = { [1494] = true }
        assert(online.ready(brain, lead) == true)
        local none, other  = world({})
        online.floors.lead = { [1494] = true }
        assert(online.ready(none, other("lead")) == true, "not ready on a hunted floor without mobs")
    end },
    { "a healer that fell before it took the floor goes back to the crew and raises itself, a striker nobody can raise is left to the shrine", function()
        local online                   = require("crew.online")
        local brain, bot, sent, seats  = world({})
        local mend, lead               = bot("mend"), bot("lead")
        local floors                   = { [1494] = true }
        seats.mend.dead, seats.mend.hp = true, 0
        online.floors.mend             = nil
        bench.equal(online.ready(brain, mend), false, "with no floor the crew does not hold it")
        bench.equal(online.rejoin(brain, mend, nil), false, "with no plan or no mate it is not taken")
        bench.equal(online.floors.mend, nil, "and holds no floor")
        bench.equal(online.rejoin(brain, mend, floors), true, "taken back")
        online.run(brain, mend)
        bench.equal((sent.casts["부활"] or 0) > 0, true, "it raises itself")
        seats.lead.dead, seats.lead.hp = true, 0
        seats.more.dead, seats.more.hp = true, 0
        seats.mend.mp, seats.more.mp   = 0, 0
        bench.equal(online.rejoin(brain, lead, floors), false, "nobody can raise it")
        bench.equal(online.floors.lead, nil, "so it goes to the shrine")
        online.floors.mend = nil
    end },
    { "a striker of a crew lying dead whole keeps the floor while a dead healer can still raise it, and gives it up when its patience is over", function()
        local online               = require("crew.online")
        local brain, bot, _, seats = world({})
        local lead                 = bot("lead")
        local fell                 = brain:observe(lead).now
        function brain:death()
            return { map = 1494, x = 9, y = 20, left = 60, fell = fell / 1000, items = {} }
        end
        for _, own in pairs(seats) do
            own.dead, own.hp, own.mp, own.dry = true, 0, 0, true
        end
        online.floors.lead = { [1494] = true }
        bench.equal(online.ready(brain, lead), false, "no healer has the mana")
        seats.mend.mp      = 600
        online.floors.lead = { [1494] = true }
        bench.equal(online.ready(brain, lead), true, "the healer can raise itself and it")
        seats.mend.mp      = 300
        online.floors.lead = { [1494] = true }
        bench.equal(online.ready(brain, lead), false, "one raise and nothing to refill by")
        seats.mend.buried  = { x = 9, y = 23 }
        online.floors.lead = { [1494] = true }
        bench.equal(online.ready(brain, lead), true, "its drinks lie in its corpse")
        online.plans.lead  = { name = "ground", floors = { 1494 }, afar = 40 }
        lead:sleep(9000)
        online.floors.lead = { [1494] = true }
        bench.equal(online.ready(brain, lead), true, "the walk back from town takes longer")
        lead:sleep(2000)
        online.floors.lead = { [1494] = true }
        bench.equal(online.ready(brain, lead), false, "it walks back sooner than it is raised")
        online.floors.lead, online.plans.lead = nil, nil
    end },
    { "a mate that decides during the fight reads the plan its lead tells, late or back from a lost link, and never one of another mate", function()
        ACTION                        = ACTION or { TASK = 1, HOLD = 2 }
        local online                  = require("crew.online")
        local decide                  = require("brain.decide")
        local brain, bot, sent, seats = world({}, nil, "always")
        local lead, mend, more        = bot("lead"), bot("mend"), bot("more")
        setmetatable(brain, { __index = function()
            return function()
                return nil
            end
        end })
        function more:int()
            return 50
        end
        function more:item_count()
            return 100
        end
        brain:remember(more, "ground", "ground")
        function brain:reserved()
            return {}
        end
        local function told(who, plan)
            brain:remember(who, "course", plan)
            sent.sleeps = 0
            online.run(brain, who)
            seats[who:name()].told = sent.told
        end
        local function reads()
            online.plans.more, online.chosen.more, online.floors.more = nil, nil, nil
            decide.decide(brain, more)
            return (online.plans.more or {}).name
        end
        told(mend, { name = "old", floors = { 1495 }, team = 3 })
        told(lead, { name = "ground", floors = { 1494 }, team = 3 })
        bench.equal(sent.told.task, "CREW", "told from the fight")
        bench.equal(reads(), "ground", "with nothing in mind")
        told(lead, { name = "moor", floors = { 1494, 1495 }, team = 3 })
        bench.equal(reads(), "moor", "a new plan")
        told(lead, nil)
        bench.equal(reads(), nil, "a dropped plan, though another mate still tells an old one")
        online.plans.more, online.chosen.more, online.floors.more = nil, nil, nil
    end },
    { "a healer lying dead without a plan is raised by the living healer though it has the mana itself", function()
        local online                   = require("crew.online")
        local brain, bot, sent, seats  = world({})
        local more                     = bot("more")
        seats.mend.dead, seats.mend.hp = true, 0
        seats.mend.doing               = { state = "PREPARE", reason = "plan" }
        online.floors.more             = { [1494] = true }
        online.run(brain, more)
        bench.equal((sent.casts["부활"] or 0) > 0, true, "raised")
        bench.equal(sent.aimed["부활"], seats.mend.oid, "the one without a plan")
        online.floors.more = nil
    end },
    { "a pick sent while dying says nothing about the corpse, raised it goes back and takes it all", function()
        local taken, death = mourned({ dying = true })
        bench.equal(taken, 3, "taken")
        bench.equal(death, nil, "done")
    end },
    { "a pick refused while dying that is answered after the raise does not hide the corpse", function()
        local taken, death = mourned({ dying = true, late = true })
        bench.equal(taken, 3, "taken")
        bench.equal(death, nil, "done")
    end },
    { "a corpse that comes up one piece at a time is taken to the last piece", function()
        local taken, death = mourned({ answer = function()
            return "one"
        end })
        bench.equal(taken, 3, "taken")
        bench.equal(death, nil, "done")
    end },
    { "a pick that got no answer is sent again", function()
        local taken, death = mourned({ answer = function(tries)
            return tries <= 2 and "lost" or "all"
        end })
        bench.equal(taken, 3, "taken")
        bench.equal(death, nil, "done")
    end },
    { "a corpse the server refuses to a full bag is let go after it was tried", function()
        local taken, death, tries = mourned({ answer = function()
            return "none"
        end })
        bench.equal(taken, 0, "taken")
        bench.equal(death, nil, "let go")
        bench.equal(tries >= 1 and tries <= 3, true, "tried " .. tries)
    end },
    { "a corpse under a mob is kept in mind until the tile is free", function()
        local taken, death = mourned({ held = true })
        bench.equal(taken, 3, "taken")
        bench.equal(death, nil, "done")
    end },
    { "a corpse that is gone is let go once its tile is reached", function()
        local taken, death, tries = mourned({ gone = true })
        bench.equal(taken, 0, "taken")
        bench.equal(death, nil, "let go")
        bench.equal(tries, 0, "nothing to pick")
    end },
    { "a corpse counts for a refill only on this floor, while it lies there and holds a drink", function()
        local online = require("crew.online")
        local death  = { map = 7, x = 3, y = 4, left = 10, items = { ["동동주"] = 2 } }
        bench.equal(online.buried(death, 7).x, 3, "drinks in reach")
        bench.equal(online.buried(death, 8), nil, "another floor")
        bench.equal(online.buried({ map = 7, x = 3, y = 4, left = 0, items = death.items }, 7), nil, "decayed")
        bench.equal(online.buried({ map = 7, x = 3, y = 4, left = 10, items = { ["노란비서"] = 2 } }, 7), nil, "no drink")
        bench.equal(online.buried(nil, 7), nil, "no death")
    end },
    { "a mob counts as dead only when the server says so, wherever it fell and whoever saw it", function()
        local online           = require("crew.online")
        local edge             = { oid = 1, id = 1143, x = 17, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        local near             = { oid = 2, id = 1143, x = 10, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        local mobs             = { edge, near }
        local brain, bot, sent = world(mobs)
        local mend             = bot("mend")
        local crew             = require("crew.state").new(require("crew.field").new(grids.load(1494)))
        online.felled.mend     = 0
        online.look(brain, mend, crew)
        table.remove(mobs, 2)
        online.look(brain, mend, crew)
        bench.equal(online.felled.mend, 0, "gone from the screen but not dead")
        table.remove(mobs, 1)
        sent.fallen[1] = { id = 1143, at = 1000 }
        online.look(brain, mend, crew)
        bench.equal(online.felled.mend, 1, "fell at the edge of the screen")
        sent.fallen[3] = { id = 1143, at = 1200 }
        online.look(brain, mend, crew)
        bench.equal(online.felled.mend, 2, "a mob only a mate saw falls too")
        online.look(brain, mend, crew)
        bench.equal(online.felled.mend, 2, "and none is counted twice")
    end },
    { "a mob that fell out of sight after it was given up for lagging behind counts as dead but not as its own kill", function()
        local online           = require("crew.online")
        local legs             = require("crew.legs")
        local far              = { oid = 1, id = 1143, x = 17, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        local mobs             = { far }
        local brain, bot, sent = world(mobs)
        local mend             = bot("mend")
        local crew             = require("crew.state").new(require("crew.field").new(grids.load(1494)))
        online.felled.mend     = 0
        online.slain.mend      = nil
        local me               = online.look(brain, mend, crew)
        local mob              = crew.mobs[1]
        mob.dealt              = { mend = 5 }
        me.lagged              = { at = crew.now - 2 * mob.period, far = 0 }
        bench.equal(legs.behind(crew, me), nil, "given up")
        bench.equal(mob.dealt, nil, "nobody holds it")
        table.remove(mobs, 1)
        sent.fallen[1] = { id = 1143, at = 1000 }
        online.look(brain, mend, crew)
        bench.equal(online.felled.mend, 1, "it fell")
        bench.equal(online.slain.mend, nil, "not to its own blows")
    end },
    { "a traced bot that falls tells whom each near mob aimed at and when it expected the hit at every step it chose", function()
        local online               = require("crew.online")
        local mob                  = { oid = 7, id = 1143, x = 9, y = 22, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        local brain, bot, _, seats = world({ mob })
        local mend                 = bot("mend")
        local told, write          = {}, log
        local traced               = true
        log                        = function(_, line)
            told[#told + 1] = line
        end
        function brain:recall(_, key)
            return key == "traced" and traced or nil
        end
        local sleep = mend.sleep
        local naps  = 0
        function mend:sleep(time)
            naps = naps + 1
            if naps == 8 then
                seats.mend.dead, seats.mend.hp = true, 0
                seats.more.dead, seats.more.hp = true, 0
                seats.mend.mp, seats.more.mp   = 0, 0
            end
            return sleep(self, time)
        end
        local function falls()
            told, naps                     = {}, 0
            seats.mend.dead, seats.mend.hp = false, 100
            seats.more.dead, seats.more.hp = false, seats.more.max_hp
            online.floors.mend             = { [1494] = true }
            assert(online.ready(brain, mend) == true)
            online.run(brain, mend)
            local chosen, dead = 0, 0
            for _, line in ipairs(told) do
                assert(line:find("witness=", 1, true) == nil, line)
                if line:find("[crew:fall]", 1, true) ~= nil and line:find("due=", 1, true) ~= nil then
                    chosen = chosen + ((line:find("sees=step", 1, true) or line:find("sees=stay", 1, true)) and line:find("7@9,22/to:", 1, true) and 1 or 0)
                    dead   = dead + (line:find("sees=dead", 1, true) and 1 or 0)
                end
            end
            return chosen, dead
        end
        local chosen, dead = falls()
        traced             = false
        local quiet, still = falls()
        log                = write
        online.floors.mend = nil
        bench.equal(chosen > 0, true, "the choices are told")
        bench.equal(dead, 1, "and the moment it fell")
        bench.equal(quiet + still, 0, "a bot nobody traces keeps none of it")
    end },
    { "the mana held back for the return spell is never more than there is, and is held again once mana comes back", function()
        local online          = require("crew.online")
        local tactics         = require("crew.tactics")
        local brain, bot, _, seats = world({})
        local mend            = bot("mend")
        local own             = seats.mend
        own.spells            = { { name = "귀환", slot = 1 } }
        local crew            = require("crew.state").new(require("crew.field").new(grids.load(1494)))
        local cases           = {
            { mp = 1000, left = 970, stash = 30, spell = "귀환" },
            { mp = 30,   left = 0,   stash = 30, spell = "귀환" },
            { mp = 29,   left = 0,   stash = 29 },
            { mp = 0,    left = 0,   stash = 0 },
            { mp = 1000, left = 970, stash = 30, spell = "귀환" },
        }
        online.look(brain, mend, crew)
        for _, case in ipairs(cases) do
            own.mp       = case.mp
            local me     = online.look(brain, mend, crew)
            local recall = tactics.recall(me)
            bench.equal(me.mp, case.left, "mana left to use with " .. case.mp)
            bench.equal(me.stash, case.stash, "mana held back with " .. case.mp)
            bench.equal(recall and recall.spell, case.spell, "recall with " .. case.mp)
        end
    end },
    { "a debuff counts as laid once its effect shows on the mob, or once the server says the mob already bears it", function()
        local online           = require("crew.online")
        local sight            = { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        local timers           = { names = {}, left = {} }
        local brain, bot, sent = world({ sight }, timers)
        local mend             = bot("mend")
        online.floors.mend     = { [1494] = true }
        assert(online.ready(brain, mend) == true)
        local function clock()
            return brain:observe(mend).now
        end
        local function hex()
            return sent.herd[1].hexes["마비"]
        end
        sight.acted = clock()
        brain:casting(mend, 1, "마비", clock())
        mend:sleep(100)
        online.ready(brain, mend)
        bench.equal(hex().laid, false, "still casting, no effect yet")
        mend:sleep(1000)
        online.ready(brain, mend)
        bench.equal(hex(), nil, "a cast nothing answered is forgotten")
        brain:casting(mend, 1, "마비", clock())
        online.last.mend = { spell = "마비", at = clock(), oid = 1 }
        timers.refused = 0
        mend:sleep(100)
        timers.refused = 50
        online.ready(brain, mend)
        bench.equal(hex().laid, true, "a refusal means the mob already bears it")
        brain:casting(mend, 1, "마비", clock())
        bench.equal(hex().laid, true, "a cast on a mob that bears it changes nothing")
        timers.refused, online.last.mend = nil, nil
        sent.herd[1].hexes["마비"] = nil
        brain:casting(mend, 1, "마비", clock())
        sight.effects = { [1] = clock() + 50 }
        mend:sleep(100)
        online.ready(brain, mend)
        bench.equal(hex().ends, clock() - 50 + 20000, "laid from the effect")
        mend:sleep(20000)
        online.ready(brain, mend)
        bench.equal(hex(), nil, "worn off")
        online.floors.mend = nil
    end },
    { "an effect two casts of a kind may have shown lasts as long as the shorter of them", function()
        local online           = require("crew.online")
        local spells           = require("crew.data.spells").spells
        local sight            = { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        local brain, bot, sent = world({ sight }, { names = {}, left = {} })
        local mend             = bot("mend")
        online.floors.mend     = { [1494] = true }
        assert(online.ready(brain, mend) == true)
        local function clock()
            return brain:observe(mend).now
        end
        brain:casting(mend, 1, "마비", clock())
        mend:sleep(400)
        brain:casting(mend, 1, "만파지독", clock())
        local shown   = clock() + 50
        sight.effects = { [spells["마비"].effect] = shown }
        mend:sleep(100)
        online.ready(brain, mend)
        local hexes = sent.herd[1].hexes
        bench.equal(hexes["마비"].ends, shown + spells["만파지독"].buff_time * 1000, "the paralysis")
        bench.equal(hexes["만파지독"].ends, shown + spells["만파지독"].buff_time * 1000, "the wave")
        sent.herd     = {}
        sight.effects = {}
        online.ready(brain, mend)
        brain:casting(mend, 1, "마비", clock())
        shown         = clock() + 50
        sight.effects = { [spells["마비"].effect] = shown }
        mend:sleep(400)
        brain:casting(mend, 1, "만파지독", clock())
        online.ready(brain, mend)
        bench.equal(sent.herd[1].hexes["마비"].ends, shown + spells["마비"].buff_time * 1000, "a wave cast after the effect showed changes nothing")
        online.floors.mend = nil
    end },
    { "a sweep the server calls ineffective means every mob it was cast on already bears it, not one that came later", function()
        local online           = require("crew.online")
        local spells           = require("crew.data.spells").spells
        local timers           = { names = {}, left = {} }
        local mobs             = {}
        local brain, bot, sent = world(mobs, timers)
        local mend             = bot("mend")
        local function sight(oid)
            mobs[#mobs + 1] = { oid = oid, id = 1143, x = 8 + oid, y = 20, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        end
        local function clock()
            return brain:observe(mend).now
        end
        local function laid(oid, name)
            local hex = sent.herd[oid].hexes[name]
            return hex ~= nil and hex.laid
        end
        online.floors.mend = { [1494] = true }
        sight(1)
        sight(2)
        for _, case in ipairs({ { spell = "귀염추혼소", span = spells["저주"].buff_time }, { spell = "만파지독", span = spells["만파지독"].buff_time } }) do
            local name                       = case.spell
            timers.ineffective, timers.refused = nil, nil
            sent.herd                        = {}
            mobs[3]                          = nil
            assert(online.ready(brain, mend) == true)
            brain:casting(mend, 1, name, clock())
            brain:casting(mend, 2, name, clock())
            online.last.mend = { spell = name, at = clock() }
            mend:sleep(100)
            timers.refused = 50
            online.ready(brain, mend)
            bench.equal(laid(1, name), false, name .. ": an answer to a single curse says nothing about the sweep")
            timers.refused, timers.ineffective = nil, 150
            online.ready(brain, mend)
            bench.equal(laid(1, name), false, name .. ": an answer from before the cast")
            timers.ineffective = 50
            sight(3)
            online.ready(brain, mend)
            bench.equal(laid(1, name) and laid(2, name), true, name .. ": both bear it")
            bench.equal(sent.herd[1].hexes[name].ends, clock() + case.span * 1000, name .. ": as long as the shortest of its kind")
            bench.equal(laid(3, name), false, name .. ": the one that came later is still open")
        end
        sent.herd = {}
        online.ready(brain, mend)
        brain:casting(mend, 1, "혼마술", clock())
        online.last.mend = { spell = "혼마술", at = clock(), oid = 1 }
        mend:sleep(100)
        timers.ineffective = 50
        online.ready(brain, mend)
        bench.equal(laid(1, "혼마술"), false, "a single curse is not judged by it")
        online.floors.mend, online.last.mend = nil, nil
    end },
    { "a spell the server says still cools waits as long as the server says, whatever was reckoned", function()
        local online     = require("crew.online")
        local grid       = require("crew.field").new(grids.load(1494))
        local timers     = { names = {}, left = {} }
        local brain, bot = world({}, timers)
        local mend       = bot("mend")
        local crew       = require("crew.state").new(grid)
        local flood      = "백호의희원'첨"
        local me         = online.look(brain, mend, crew)
        local start      = crew.now
        online.last.mend   = { spell = flood, at = start }
        online.delays.mend = { [flood] = 1 }
        timers.cast        = { [flood] = 0 }
        me                 = online.look(brain, mend, crew)
        bench.equal(me.ready[flood], start + 1000, "reckoned")
        mend:sleep(2000)
        timers.cast        = { [flood] = 2000 }
        timers.delayed     = { ago = 100, left = 9000 }
        online.last.mend   = { spell = flood, at = crew.now + 2000 }
        me                 = online.look(brain, mend, crew)
        bench.equal(me.ready[flood], start + 1000, "an answer from before the cast")
        mend:sleep(100)
        timers.delayed     = { ago = 50, left = 9000 }
        me                 = online.look(brain, mend, crew)
        local ready        = crew.now - 50 + 9000
        bench.equal(me.ready[flood], ready, "as the server says")
        online.last.mend   = { spell = "봉황의기원", at = crew.now }
        timers.delayed     = { ago = 0, left = 5000 }
        me                 = online.look(brain, mend, crew)
        bench.equal(me.ready["봉황의기원"], nil, "a spell that never cools was not the one refused")
        bench.equal(me.ready[flood], ready, "kept after other casts")
        online.last.mend, online.delays.mend, online.cooling.mend = nil, nil, nil
    end },
    { "a cleanse that one bot saw later than the curse laid after it does not clear that curse, one that shows after the curse does", function()
        local online           = require("crew.online")
        local shed             = require("crew.data.hunting").mobs[1143].sheds[1]
        local name             = shed.cures[1]
        local shown            = require("crew.data.spells").spells[name].effect
        local mob              = { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 }
        local brain, bot, sent = world({ mob }, { names = {}, left = {} })
        local mend             = bot("mend")
        local function clock()
            return brain:observe(mend).now
        end
        online.floors.mend     = { [1494] = true }
        assert(online.ready(brain, mend) == true)
        brain:casting(mend, 1, name, clock())
        local cast  = clock()
        mob.effects = { [shed.effect] = cast + 30, [shown] = cast + 80 }
        mend:sleep(100)
        online.ready(brain, mend)
        bench.equal(sent.herd[1].hexes[name].ends > clock(), true, "cleansed before the curse showed")
        mob.effects = { [shed.effect] = cast + 90, [shown] = cast + 80 }
        online.ready(brain, mend)
        bench.equal(sent.herd[1].hexes[name].ends, cast + 90, "cleansed after it showed")
        online.floors.mend = nil
    end },
    { "a cooldown runs from the cast the server confirmed, a buff packet starts none", function()
        local online           = require("crew.online")
        local timers           = { names = { "만파지독" }, left = { ["만파지독"] = 7000 } }
        local brain, bot, _, _ = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } }, timers)
        local mend             = bot("mend")
        online.floors.mend     = { [1494] = true }
        online.cooling.mend    = nil
        assert(online.ready(brain, mend) == true)
        bench.equal(online.cooling.mend["만파지독"], nil, "a buff laid on me is no cooldown")
        timers.cast = { ["만파지독"] = 500 }
        online.delays.mend = { ["만파지독"] = 60 }
        online.ready(brain, mend)
        bench.equal(online.cooling.mend["만파지독"], brain:observe(mend).now - 500 + 60000, "counted from the confirmed cast")
        online.floors.mend, online.cooling.mend, online.delays.mend = nil, nil, nil
    end },
    { "the floor goes back to the old brain when the striker is dead and none can raise it", function()
        local online            = require("crew.online")
        local brain, bot, _, at = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local mend              = bot("mend")
        online.floors.mend      = { [1494] = true }
        assert(online.ready(brain, mend) == true)
        at.lead.hp             = 0
        at.lead.dead           = true
        at.mend.mp, at.more.mp = 0, 0
        at.more.dry            = true
        mend:sleep(1000)
        local ready, held = online.ready(brain, mend)
        bench.equal(ready, false, "ready")
        bench.equal(held, false, "held")
        bench.equal(online.floors.mend, nil, "floors")
    end },
    { "healers that can raise a fallen striker keep the floor and raise it", function()
        local online               = require("crew.online")
        local brain, bot, sent, at = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local mend                 = bot("mend")
        online.floors.mend         = { [1494] = true }
        at.lead.hp                 = 0
        at.lead.dead               = true
        bench.equal(online.ready(brain, mend), true, "ready")
        online.run(brain, mend)
        bench.equal(sent.aimed["부활"], at.lead.oid, "raise target")
    end },
    { "with a way out the healers of a dead striker keep the floor and walk to the exit", function()
        local online               = require("crew.online")
        local brain, bot, sent, at = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local mend                 = bot("mend")
        local grid                 = brain:grid()
        grid.warps                 = { { x = 9, y = 26, dest = 1 } }
        online.fields[1494]        = nil
        online.floors.mend         = { [1494] = true }
        at.lead.hp                 = 0
        at.lead.dead               = true
        at.lead.map                = 1
        local ready                = online.ready(brain, mend)
        grid.warps                 = {}
        bench.equal(ready, true, "ready")
        online.run(brain, mend)
        online.fields[1494] = nil
        assert(sent.steps > 0 and at.mend.y > 23, string.format("steps %d y %d", sent.steps, at.mend.y))
    end },
    { "a member that leaves without the mana for its return spell walks out instead of trying the spell", function()
        local online = require("crew.online")
        local cases  = { { mp = 0, jumps = false }, { mp = 30, jumps = true } }
        for _, case in ipairs(cases) do
            local brain, bot, sent, at = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
            local mend                 = bot("mend")
            local grid                 = brain:grid()
            local jumps                = 0
            grid.warps                 = { { x = 9, y = 26, dest = 1 } }
            online.fields[1494]        = nil
            online.floors.mend         = { [1494] = true }
            at.lead.hp                 = 0
            at.lead.dead               = true
            at.lead.map                = 1
            at.mend.mp, at.more.mp     = case.mp, case.mp
            table.insert(at.mend.spells, { slot = #at.mend.spells + 1, name = "귀환" })
            function brain:jump()
                jumps = jumps + 1
                return false
            end
            local ready = online.ready(brain, mend)
            grid.warps  = {}
            bench.equal(ready, true, "ready")
            online.run(brain, mend)
            online.fields[1494] = nil
            bench.equal(jumps > 0, case.jumps, "tries the spell with mana " .. case.mp)
            bench.equal(case.jumps or (sent.steps > 0 and at.mend.y > 23), true, "walks to the exit with mana " .. case.mp)
        end
    end },
    { "a dead healer warped off the floor does not break the crew, a living one off the floor does", function()
        local online              = require("crew.online")
        local brain, bot, _, at   = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local mend                = bot("mend")
        online.floors.mend        = { [1494] = true }
        at.more.dead, at.more.map = true, 1
        mend:sleep(1000)
        bench.equal(online.ready(brain, mend), true, "ready with a dead mate away")
        at.more.dead = false
        mend:sleep(1000)
        bench.equal(online.ready(brain, mend), true, "ready while the mate that stood beside me a moment ago is away")
        online.beside.mend = nil
        bench.equal(online.ready(brain, mend), false, "ready with a living mate away")
    end },
    { "a mate that fell here and came back to life elsewhere does not break the crew", function()
        local online                = require("crew.online")
        local brain, bot, _, at     = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local mend                  = bot("mend")
        online.floors.mend          = { [1494] = true }
        at.more.map, at.more.corpse = 1, { map = 1494, x = at.more.x, y = at.more.y }
        online.beside.mend          = nil
        mend:sleep(1000)
        bench.equal(online.ready(brain, mend), true, "ready")
    end },
    { "a crew that ended its lap does not take the next floor on its way out", function()
        local online       = require("crew.online")
        local brain, bot   = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local mend         = bot("mend")
        online.floors.mend = { [1494] = true }
        bench.equal(online.ready(brain, mend), true, "ready on a floor of the lap")
        online.lapped.mend = { name = "ground", maps = { 1494 } }
        bench.equal(online.ready(brain, mend), false, "ready after the lap ended")
        online.lapped.mend = nil
    end },
    { "yield: a drink that ran out on a floor with no door and a member off the floor", function()
        local online = require("crew.online")
        local crew   = bench.crew()
        local lead   = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 13)
        bench.ready(crew)
        bench.equal(online.yield(crew, lead), nil, "nothing to yield for")
        lead.short = true
        bench.equal(online.yield(crew, lead), "SUPPLY", "drink ran out")
        for _, member in pairs(crew.members) do
            member.scrolls = { ["노란비서"] = 1 }
        end
        bench.equal(online.yield(crew, lead), nil, "every member holds a recall")
        for _, member in pairs(crew.members) do
            member.scrolls = {}
        end
        lead.short  = false
        crew.absent = 1
        bench.equal(online.yield(crew, lead), "APART", "member off the floor")
        crew.absent = 0
        bench.equal(online.yield(crew, lead), nil, "everyone back")
    end },
    { "a member alone on a floor waits for its mates only while nothing threatens it", function()
        local online = require("crew.online")
        for _, profile in ipairs({ "warrior4", "poet4", "mage4" }) do
            local crew  = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
            local alone = bench.join(crew, "alone", profile, 10, 10)
            bench.ready(crew)
            crew.absent, crew.missing = 1, { "more" }
            bench.equal(online.yield(crew, alone), "APART", profile .. " with nothing near waits")
            bench.mob(crew, 1, 10, 9)
            bench.ready(crew)
            crew.absent, crew.missing = 1, { "more" }
            bench.equal(online.yield(crew, alone), nil, profile .. " with a mob on it does not stand still")
        end
    end },
    { "a member shut in by mobs fights on with a mate off the floor", function()
        local online = require("crew.online")
        local crew   = bench.crew()
        local lead   = bench.join(crew, "lead", "mage4", 10, 10)
        for oid, at in ipairs({ { 9, 10 }, { 11, 10 }, { 10, 9 }, { 10, 11 } }) do
            bench.mob(crew, oid, at[1], at[2])
        end
        bench.ready(crew)
        crew.absent = 1
        bench.equal(online.yield(crew, lead), nil, "no tile to walk to")
    end },
    { "a healer does not stop beside a striker that is being struck though another mate is missing", function()
        local online = require("crew.online")
        local crew   = bench.crew(21, 21, nil, { { 0, 10, false }, { 20, 10 } })
        local lead   = bench.join(crew, "lead", "warrior4", 10, 10)
        local mend   = bench.join(crew, "mend", "poet4", 10, 14)
        bench.mob(crew, 1, 10, 9)
        bench.ready(crew)
        crew.absent, crew.missing = 1, { "more" }
        bench.equal(mend.verge, nil, "nothing strikes the healer")
        bench.equal(online.yield(crew, lead), nil, "the striker fights on")
        bench.equal(online.yield(crew, mend), nil, "and the healer with it")
        crew.mobs = {}
        bench.ready(crew)
        crew.absent, crew.missing = 1, { "more" }
        bench.equal(online.yield(crew, mend), "APART", "with it quiet they wait for the other")
    end },
    { "lead walks off to gather for its blast and the healer wards it", function()
        local online               = require("crew.online")
        local brain, bot, sent, at = world({ { oid = 1, id = 1143, x = 9, y = 12, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } })
        local done, why            = online.run(brain, bot("lead"))
        assert(done == true and why == "INTERRUPTED", tostring(why))
        assert(sent.steps > 0 and (at.lead.x ~= 9 or at.lead.y ~= 20), "lead did not walk")
        sent.sleeps = 0
        online.run(brain, bot("mend"))
        assert((sent.casts["보호"] or 0) + (sent.casts["무장"] or 0) > 0, "healer cast no ward")
    end },
    { "a healer heals its partner that cannot stand two blows", function()
        local online               = require("crew.online")
        local timers               = { names = { "보호", "무장" }, left = { ["보호"] = 60000, ["무장"] = 60000 } }
        local brain, bot, sent, at = world({ { oid = 1, id = 1143, x = 9, y = 19, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } }, timers)
        at.mend.hp                 = 1000
        online.run(brain, bot("more"))
        bench.equal(sent.aimed["봉황의기원"], at.mend.oid, "heal target")
    end },
    { "hp a partner spent on itself is read from what it posts, not from its stale bar", function()
        local online               = require("crew.online")
        local timers               = { names = { "보호", "무장" }, left = { ["보호"] = 60000, ["무장"] = 60000 } }
        local brain, bot, sent, at = world({ { oid = 1, id = 1143, x = 9, y = 19, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } }, timers)
        at.mend.shown              = at.mend.max_hp
        at.mend.hp                 = 1000
        online.run(brain, bot("more"))
        bench.equal(sent.aimed["봉황의기원"], at.mend.oid, "heal target")
    end },
    { "a crew that owns its map roams it with no mob in sight", function()
        local online               = require("crew.online")
        local brain, bot, sent, at = world({}, nil, "always")
        local lead                 = bot("lead")
        online.floors.lead         = nil
        assert(online.ready(brain, lead) == true, "not ready")
        assert(sent.posts > 0, "did not announce itself")
        local told = { self = sent.told.self }
        bench.equal(#require("crew.peer").strangers(told, { told }), 0, "a mate can weigh the announced profile")
        local x, y = at.lead.x, at.lead.y
        online.run(brain, lead)
        assert(sent.steps > 0 and (at.lead.x ~= x or at.lead.y ~= y), "lead did not roam")
    end },
    { "a healer with nothing to do rests until something changes", function()
        local online               = require("crew.online")
        local timers               = { names = { "보호", "무장" }, left = { ["보호"] = 60000, ["무장"] = 60000 } }
        local brain, bot, sent, at = world({}, timers, "always")
        local mend                 = bot("mend")
        at.mend.y                  = at.lead.y + 2
        assert(online.ready(brain, mend) == true, "not ready")
        local done, why = online.run(brain, mend)
        assert(done == true and why == "REST", tostring(why))
        bench.equal(sent.sleeps, 0, "sleeps")
        bench.equal(online.ready(brain, mend), false, "ready with nothing changed")
        bench.equal(online.pause("mend"), 0, "pause")
        at.lead.y = at.lead.y - 1
        bench.equal(online.ready(brain, mend), true, "ready after the lead moved")
        bench.equal(online.pause("mend"), online.wait, "pause after the change")
    end },
    { "a big heal still cooling is not cast again", function()
        local online               = require("crew.online")
        local timers               = { names = { "보호", "무장" }, left = { ["보호"] = 60000, ["무장"] = 60000 }, cast = { ["백호의희원"] = 1000 } }
        local brain, bot, sent, at = world({ { oid = 1, id = 1143, x = 9, y = 19, ratio = 1, hp = 2000000, damage = 67000, speed = 750 } }, timers)
        at.lead.hp                 = at.lead.max_hp // 10
        online.delays.mend         = { ["백호의희원"] = 31 }
        online.run(brain, bot("mend"))
        online.delays.mend         = nil
        assert((sent.casts["백호의희원"] or 0) == 0, "cast the cooling big heal")
        assert((sent.casts["봉황의기원"] or 0) > 0, "did not heal the lead")
    end },
    { "with a floor onward and nothing in sight the striker steps through the door and records the floor it left", function()
        local online, brain, member, kept, maps = storied()
        local lead                              = member("lead")
        assert(online.ready(brain, lead) == true, "not ready")
        local _, why = online.run(brain, lead)
        bench.equal(why, "MOVED", "leave")
        bench.equal(maps.lead, 7, "map")
        bench.equal(kept.lead.leg.map, 7, "leg map")
        assert(kept.lead.leg.left[1494] ~= nil, "floor left not recorded")
        online.fields[1494], online.plans.lead, online.floors.lead = nil, nil, nil
    end },
    { "a member cut off the moment it leaves the ground still ends its lap once it lands elsewhere", function()
        local online, brain, member, _, maps = storied(nil, { 1494 })
        local lead                           = member("lead")
        function brain:active()
            return maps.lead ~= 7
        end
        assert(online.ready(brain, lead) == true, "not ready")
        local _, why = online.run(brain, lead)
        bench.equal(why, "INTERRUPTED", "leave")
        bench.equal(maps.lead, 7, "map")
        bench.equal(online.lapped.lead, nil, "lap ended before anyone looked where it landed")
        maps.lead = 1494
        online.depart(brain, lead)
        bench.equal(online.lapped.lead, nil, "lap ended on the floor it never left")
        maps.lead = 7
        online.depart(brain, lead)
        bench.equal((online.lapped.lead or {}).name, "ground", "lap")
        online.fields[1494], online.plans.lead, online.floors.lead, online.lapped.lead = nil, nil, nil, nil
    end },
    { "a member that recalled out of a fight starts a new resupply, one still on the floor does not", function()
        local online, brain, member, kept, maps = storied(nil, { 1494 })
        local lead                              = member("lead")
        kept.lead                               = { servicing = { at = -1 }, supplied = -1 }
        online.parted.lead                      = { map = 1494, recalled = true, at = 5 }
        online.depart(brain, lead)
        bench.equal(kept.lead.servicing.at, -1, "servicing while still there")
        maps.lead = 7
        online.depart(brain, lead)
        bench.equal(kept.lead.servicing.at, 5, "servicing after the recall")
        bench.equal(online.parted.lead, nil, "record")
        online.fields[1494], online.plans.lead, online.floors.lead = nil, nil, nil
    end },
    { "a healer that recalled is not waited for, the healer still on the floor raises the striker and does not run after the one that left", function()
        local online, brain, member, _, maps, seats = storied()
        local tactics                               = require("crew.tactics")
        local mend                                  = member("mend")
        local crew                                  = require("crew.state").new(require("crew.field").new(brain:grid()))
        online.plans.mend                           = { name = "ground", floors = { 1494, 7 }, gate = 5, open = true }
        local roster, left                          = brain.roster, nil
        function brain:roster(who)
            local found = roster(self, who)
            for _, entry in ipairs(found) do
                entry.profile.gone = entry.name == "more" and left or nil
            end
            return found
        end
        local function look()
            mend:sleep(250)
            online.look(brain, mend, crew)
            tactics.review(crew)
        end
        look()
        seats.lead.dead, seats.lead.hp = true, 0
        seats.mend.x, seats.mend.y     = 14, 28
        seats.more.x, seats.more.y     = 6, 28
        look()
        bench.equal(crew.rising.lead, "more", "the nearer healer raises while both are here")
        left = 1494
        look()
        bench.equal(crew.rising.lead, "mend", "the one that recalled no longer does")
        maps.more = 17
        for _ = 1, 40 do
            look()
        end
        bench.equal(crew.fled, nil, "and is not run after once it stands in town")
        bench.equal(online.yield(crew, crew.members.mend), nil, "nor waited for")
        left, maps.more = nil, nil
        look()
        bench.equal(crew.members.more.out, nil, "back on the floor it counts again")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "a healer left by a mate without a word raises the fallen striker first and goes after the mate then", function()
        local online, brain, member, _, maps, seats = storied()
        local tactics                               = require("crew.tactics")
        local mend                                  = member("mend")
        local crew                                  = require("crew.state").new(require("crew.field").new(brain:grid()))
        online.plans.mend                           = { name = "ground", floors = { 1494, 7 }, gate = 5, open = true }
        local function look()
            mend:sleep(250)
            online.look(brain, mend, crew)
            tactics.review(crew)
        end
        look()
        seats.lead.dead, seats.lead.hp = true, 0
        look()
        maps.more = 17
        for _ = 1, 40 do
            look()
        end
        bench.equal(crew.missing[1], "more", "the mate is missed")
        bench.equal(crew.fled, nil, "but the striker comes first")
        bench.equal(online.yield(crew, crew.members.mend), nil, "and the healer does not stop for it")
        seats.lead.dead, seats.lead.hp = false, seats.lead.max_hp
        look()
        look()
        bench.equal((crew.fled or {}).why, "missing", "raised, the crew goes after the mate")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "a healer that can no longer raise the fallen striker does not hold the crew, it goes after the missing mate", function()
        for _, spent in ipairs({ false, true }) do
            local online, brain, member, _, maps, seats = storied()
            local tactics                               = require("crew.tactics")
            local mend                                  = member("mend")
            local crew                                  = require("crew.state").new(require("crew.field").new(brain:grid()))
            online.plans.mend                           = { name = "ground", floors = { 1494, 7 }, gate = 5, open = true }
            local function look()
                mend:sleep(250)
                online.look(brain, mend, crew)
                tactics.review(crew)
            end
            look()
            seats.lead.dead, seats.lead.hp = true, 0
            maps.more                      = 17
            for _ = 1, 40 do
                look()
            end
            bench.equal(crew.fled, nil, "it stays while it can raise")
            if spent then
                seats.mend.mp = 0
                look()
                look()
                bench.equal(crew.rising.lead ~= "mend", true, "it can raise no more")
                bench.equal((crew.fled or {}).why, "missing", "so the crew leaves")
            end
            online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
        end
    end },
    { "a missing healer that stood nearer the fallen striker does not keep the healer still there from being its raiser", function()
        local online, brain, member, _, maps, seats = storied()
        local tactics                               = require("crew.tactics")
        local mend                                  = member("mend")
        local crew                                  = require("crew.state").new(require("crew.field").new(brain:grid()))
        online.plans.mend                           = { name = "ground", floors = { 1494, 7 }, gate = 5, open = true }
        seats.mend.x, seats.more.x                  = 8, 6
        local function look()
            mend:sleep(250)
            online.look(brain, mend, crew)
            tactics.review(crew)
        end
        look()
        seats.lead.dead, seats.lead.hp = true, 0
        look()
        bench.equal(crew.rising.lead, "more", "the nearer one is to raise it")
        maps.more = 17
        for _ = 1, 40 do
            look()
        end
        bench.equal(crew.missing[1], "more", "it is missed")
        bench.equal(crew.rising.lead, "mend", "the other takes over")
        bench.equal(crew.fled, nil, "and stays")
        crew = require("crew.state").new(require("crew.field").new(brain:grid()))
        look()
        bench.equal(crew.missing[1], "more", "a floor it only just walked into, the mate is still missed")
        bench.equal(crew.fled, nil, "and it does not run before it knows who can raise")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "the news that a striker stands again comes with where its corpse lies, so nobody takes the floor for done", function()
        local online               = require("crew.online")
        local brain, bot, _, seats = world({})
        local posts, lead, own     = require("crew.post").posted, bot("lead"), seats.lead
        local kept, told, spot     = posts.lead, nil, { x = own.x + 3, y = own.y }
        posts.lead                 = { self = { ghost = true, hp = 0 }, fled = false, urge = false, go = false }
        local corpse               = { map = 1494, x = spot.x, y = spot.y, left = 1000, fell = 1, items = {} }
        function brain:death()
            return corpse
        end
        function brain:bury()
            corpse = nil
        end
        function brain:post(_, profile)
            if told == nil and profile.self.ghost ~= true then
                told = { corpse = profile.corpse }
            end
        end
        own.dead, own.hp = false, 50
        for _, watched in pairs(online.watched) do
            watched.dirty.all = true
        end
        online.floors.lead = { [1494] = true }
        online.run(brain, lead)
        bench.equal(told ~= nil, true, "told")
        bench.equal(((told or {}).corpse or {}).x, spot.x, "with the corpse")
        posts.lead = kept
    end },
    { "a striker that fell twice knows of the other corpse the moment the first is emptied", function()
        local online               = require("crew.online")
        local brain, bot, _, seats = world({})
        local lead, own            = bot("lead"), seats.lead
        local crew                 = require("crew.state").new(require("crew.field").new(brain:grid()))
        local corpses              = { { map = 1494, x = own.x, y = own.y, left = 1000, fell = 1, items = {} }, { map = 1494, x = own.x + 2, y = own.y, left = 1000, fell = 2, items = {} } }
        function brain:death()
            return corpses[1]
        end
        function brain:bury()
            table.remove(corpses, 1)
        end
        for _, watched in pairs(online.watched) do
            watched.dirty.all = true
        end
        online.look(brain, lead, crew)
        bench.equal(#corpses, 1, "the first is empty")
        bench.equal((crew.members.lead.corpse or {}).x, own.x + 2, "the second is known at once")
        online.fields[1494] = nil
    end },
    { "a member cut off by its recall tells the crew it left, one cut off on the floor or at the next floor's door does not", function()
        local online, brain, member, _, _ = storied(nil, { 1494 })
        local post                        = require("crew.post")
        local lead                        = member("lead")
        local kept                        = post.posted.lead
        local parted, told                = nil, nil
        function brain:active()
            online.parted.lead = parted
            return false
        end
        function brain:post(_, profile)
            told = profile.gone
        end
        for _, case in ipairs({ { nil, nil }, { { map = 1494, leg = {} }, nil }, { { map = 1494, recalled = true }, 1494 }, { { map = 1494, leaving = "lap" }, 1494 } }) do
            post.posted.lead, told = { self = {} }, nil
            parted                 = case[1]
            assert(online.ready(brain, lead) == true, "not ready")
            told         = nil
            local _, why = online.run(brain, lead)
            bench.equal(why, "INTERRUPTED", "leave")
            bench.equal(told, case[2], "told")
        end
        post.posted.lead                                                               = kept
        online.fields[1494], online.plans.lead, online.floors.lead, online.parted.lead = nil, nil, nil, nil
    end },
    { "a mate whose bar fell to nothing stays fallen until it posts again, and what it posts then counts over the bar", function()
        local online, brain, member, _, _, seats = storied()
        local mend                               = member("mend")
        local crew                               = require("crew.state").new(require("crew.field").new(brain:grid()))
        local roster, since                      = brain.roster, nil
        function brain:roster(who)
            local found = roster(self, who)
            for _, entry in ipairs(found) do
                entry.profile.now = since or entry.profile.now
            end
            return found
        end
        since = brain:observe(mend).now
        online.look(brain, mend, crew)
        bench.equal(crew.members.lead.hp, seats.lead.hp, "whole")
        seats.lead.shown = 0
        for _ = 1, 3 do
            mend:sleep(30)
            online.look(brain, mend, crew)
            bench.equal(crew.members.lead.hp, 0, "the bar is the last thing heard")
        end
        since = brain:observe(mend).now
        online.look(brain, mend, crew)
        bench.equal(crew.members.lead.hp, seats.lead.hp, "a later post is")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "a striker that fell while the crew ran no longer tells it to run, so the healers that come back stay to raise it", function()
        local online, brain, member, _, _, seats = storied()
        local tactics                            = require("crew.tactics")
        local lead                               = member("lead")
        local crew                               = require("crew.state").new(require("crew.field").new(brain:grid()))
        online.look(brain, lead, crew)
        crew.fled = { by = "mend", why = "heard", at = crew.now }
        tactics.review(crew)
        bench.equal(crew.fled ~= nil, true, "it runs while it lives")
        crew.members.lead.hp = 0
        tactics.review(crew)
        bench.equal(crew.fled, nil, "out of health, not yet a ghost, it does not")
        crew.fled = { by = "mend", why = "heard", at = crew.now }
        local observe = brain.observe
        function brain:observe(who)
            local seen = observe(self, who)
            seen.ghost = seats[who.name_].dead == true
            return seen
        end
        seats.lead.dead, seats.lead.hp = true, 0
        lead:sleep(250)
        online.look(brain, lead, crew)
        tactics.review(crew)
        bench.equal(crew.fled, nil, "fallen, it does not")
        online.fields[1494], online.plans.lead, online.floors.lead = nil, nil, nil
    end },
    { "a healer does not step through before its striker", function()
        local online, brain, member, _, maps = storied()
        local mend                           = member("mend")
        assert(online.ready(brain, mend) == true, "not ready")
        online.run(brain, mend)
        bench.equal(maps.mend, nil, "map")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "a member that remembers another floor walks to the door its leader names", function()
        local online, brain, member, kept, _, seats = storied(nil, { 1494, 7, 9 })
        local mend                                  = member("mend")
        kept.mend                                   = { leg = { name = "ground", map = 9, left = {} } }
        local roster                                = brain.roster
        function brain:roster(who)
            local found = roster(self, who)
            for _, entry in ipairs(found) do
                entry.profile.onward = 7
            end
            return found
        end
        assert(online.ready(brain, mend) == true, "not ready")
        online.run(brain, mend)
        assert(seats.mend.x < 7, "stood still")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "a striker that stands on another floor waiting for the crew is still part of it", function()
        local online, brain, member, _, maps = storied({ "lead" }, nil, { lead = true })
        local mend                           = member("mend")
        online.beside.mend                   = nil
        mend:sleep(1000)
        bench.equal(online.ready(brain, mend), true, "ready")
        local _, why = online.run(brain, mend)
        bench.equal(why, "MOVED", "goes after it")
        bench.equal(maps.mend, 7, "map")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "a healer stepping through a door does not trade its health for mana on the way, and does so once the door refused it", function()
        for _, refused in ipairs({ false, true }) do
            local online, brain, member, _, maps, seats = storied({ "lead" })
            local hands                                 = require("crew.hands")
            local mend, run, step, cast                 = member("mend"), hands.run, brain.step, brain.cast
            local first, charged, mended                = nil, nil, false
            seats.mend.x                                = 5
            function brain:step(who, direction)
                step(self, who, direction)
                if maps.mend ~= nil then
                    first     = first or self:observe(who).now
                    maps.mend = refused == false and maps.mend or nil
                end
            end
            function brain:cast(who, slot, oid)
                local spell = seats.mend.spells[slot].name
                if first ~= nil then
                    charged = charged or (spell == "공력증강" and self:observe(who).now or nil)
                    mended  = mended or spell == "봉황의기원"
                end
                return cast(self, who, slot, oid)
            end
            function hands.run(_, me)
                me.turned = not me.turned
                return { kind = "cast", spell = (refused and me.turned) and "봉황의기원" or "공력증강", target = me.name }
            end
            assert(online.ready(brain, mend) == true, "not ready")
            online.run(brain, mend)
            hands.run = run
            assert(first ~= nil, "steps at the door")
            if refused then
                assert(charged ~= nil and charged - first >= 250, "charges only after the step is over")
                bench.equal(mended, true, "mends meanwhile")
            else
                bench.equal(charged, nil, "keeps its health")
            end
            online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
        end
    end },
    { "a healer whose striker is on the next floor stays in the crew and goes after it", function()
        local online, brain, member, kept, maps = storied({ "lead" })
        local mend                              = member("mend")
        assert(online.ready(brain, mend) == true, "not ready")
        local _, why = online.run(brain, mend)
        bench.equal(why, "MOVED", "leave")
        bench.equal(maps.mend, 7, "map")
        bench.equal(kept.mend.leg.map, 7, "leg map")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "at the gate the striker steps into the first floor once the crew is gathered, with no leg noted", function()
        local online, brain, member, kept, maps = storied(nil, { 7 })
        local lead                              = member("lead")
        online.floors.lead, online.gates.lead   = { [7] = true }, 1494
        assert(online.ready(brain, lead) == true, "not ready")
        local _, why = online.run(brain, lead)
        bench.equal(why, "MOVED", "leave")
        bench.equal(maps.lead, 7, "map")
        bench.equal((kept.lead or {}).leg, nil, "no leg")
        bench.equal(online.gates.lead, 1494, "gate kept for those still outside")
        online.fields[1494], online.plans.lead, online.floors.lead, online.gates.lead = nil, nil, nil, nil
    end },
    { "a member that waits outside the crew posts that it lives again, so a crewmate that saw its ghost does not hold the gate for it", function()
        local online, brain, member, _, _, seats = storied(nil, { 7 })
        seats.lead.dead                          = true
        local mend                               = member("mend")
        online.floors.mend, online.gates.mend    = { [7] = true }, 1494
        local post                               = require("crew.post")
        post.posted.mend                         = { self = { hp = 0, ghost = true }, world = { map = 140, x = 1, y = 1 }, now = 0 }
        local sent                               = nil
        function brain:post(_, entry)
            sent = entry
        end
        bench.equal(online.ready(brain, mend), false, "the striker still reads as a ghost")
        bench.equal(sent ~= nil and sent.self.ghost, false, "alive")
        bench.equal(sent ~= nil and sent.world.map, 1494, "where it stands")
        sent = nil
        online.ready(brain, mend)
        bench.equal(sent, nil, "posted once")
        post.posted.mend = nil
        online.fields[1494], online.plans.mend, online.floors.mend, online.gates.mend = nil, nil, nil, nil
    end },
    { "at the gate a healer does not go in before its striker", function()
        local online, brain, member, _, maps  = storied(nil, { 7 })
        local mend                            = member("mend")
        online.floors.mend, online.gates.mend = { [7] = true }, 1494
        assert(online.ready(brain, mend) == true, "not ready")
        online.run(brain, mend)
        bench.equal(maps.mend, nil, "map")
        online.fields[1494], online.plans.mend, online.floors.mend, online.gates.mend = nil, nil, nil, nil
    end },
    { "at the gate a healer follows its striker in once it is on the first floor", function()
        local online, brain, member, _, maps  = storied({ "lead" }, { 7 })
        local mend                            = member("mend")
        online.floors.mend, online.gates.mend = { [7] = true }, 1494
        assert(online.ready(brain, mend) == true, "not ready")
        local _, why = online.run(brain, mend)
        bench.equal(why, "MOVED", "leave")
        bench.equal(maps.mend, 7, "map")
        online.fields[1494], online.plans.mend, online.floors.mend, online.gates.mend = nil, nil, nil, nil
    end },
    { "a healer at the gate goes in after a striker that fell on the first floor and raises it", function()
        local online, brain, member, _, maps, seats = storied({ "lead" }, { 7 })
        local mend                                  = member("mend")
        seats.lead.dead                             = true
        online.floors.mend, online.gates.mend       = { [7] = true }, 1494
        assert(online.ready(brain, mend) == true, "not ready")
        local _, why = online.run(brain, mend)
        bench.equal(why, "MOVED", "leave")
        bench.equal(maps.mend, 7, "map")
        online.fields[1494], online.plans.mend, online.floors.mend, online.gates.mend = nil, nil, nil, nil
    end },
    { "a healer goes on after a striker that fell on the next floor", function()
        local online, brain, member, _, maps, seats = storied({ "lead" })
        local mend                                  = member("mend")
        seats.lead.dead                             = true
        assert(online.ready(brain, mend) == true, "not ready")
        local _, why = online.run(brain, mend)
        bench.equal(why, "MOVED", "leave")
        bench.equal(maps.mend, 7, "map")
        online.fields[1494], online.plans.mend, online.floors.mend = nil, nil, nil
    end },
    { "every death counts once, one raised between two looks and one after the brain is attached again too", function()
        local online = require("crew.online")
        local book   = { fell = 0 }
        bench.equal(online.tally(book, 0), 0, "alive")
        bench.equal(online.tally(book, 1), 1, "raised before the next look")
        bench.equal(online.tally(book, 1), 0, "the same death")
        bench.equal(online.tally(book, 0), 0, "attached again")
        bench.equal(online.tally(book, 2), 2, "two since")
        bench.equal(book.deaths, 3, "total")
    end },
    { "the live record keeps a death that was raised before the next look", function()
        local live  = require("integration.scenarios.brain.state.live")
        local falls = 0
        local bot   = {}
        function bot:name()
            return "one"
        end
        function bot:map()
            return 1
        end
        local ctx = {}
        function ctx:bot()
            return bot
        end
        function ctx:progress()
        end
        local now, mind = 0, {}
        function mind:observe()
            now = now + 1000
            return { now = now, hp = 100, max_hp = 100, mp = 10, max_mp = 10, ghost = false, map = 1, class = "WARRIOR", level = 99, exp = 0, group = "" }
        end
        function mind:falls()
            return falls
        end
        for _, silent in ipairs({ "recall", "activities", "idling", "state", "progress" }) do
            mind[silent] = function()
                return nil
            end
        end
        local named = id2map
        id2map      = function()
            return nil
        end
        local unit  = live.open(ctx, 0, { "warrior4" }, 0)
        live.sample(unit, { mind })
        falls = 1
        live.sample(unit, { mind })
        live.sample(unit, { mind })
        local once = unit.members[1].deaths
        live.sample(unit, { setmetatable({}, { __index = mind }) })
        id2map = named
        bench.equal(once, 1, "deaths")
        bench.equal(unit.members[1].deaths, 2, "a new brain that already fell once")
    end },
    { "a healer at the gate goes in for a striker that fell past the first floor", function()
        local online, brain, member, _, maps, seats = storied({ "lead" }, { 7, 9 })
        local mend                                  = member("mend")
        local links                                 = brain.links
        function brain:links(map)
            return map == 7 and { 9, 1494 } or map == 9 and { 7 } or links(self, map)
        end
        online.links[7], online.links[9]      = nil, nil
        maps.lead, seats.lead.dead            = 9, true
        online.floors.mend, online.gates.mend = { [7] = true, [9] = true }, 1494
        assert(online.ready(brain, mend) == true, "not ready")
        online.run(brain, mend)
        bench.equal(maps.mend, 7, "map")
        online.links[7], online.links[9]                                              = nil, nil
        online.fields[1494], online.plans.mend, online.floors.mend, online.gates.mend = nil, nil, nil, nil
    end },
    { "a fallen striker whose healers left the group no longer waits for them", function()
        local online, brain, member, _, _, seats = storied()
        local tactics                            = require("crew.tactics")
        local lead                               = member("lead")
        local crew                               = require("crew.state").new(require("crew.field").new(brain:grid()))
        online.look(brain, lead, crew)
        tactics.review(crew)
        local observe, group = brain.observe, nil
        function brain:observe(who)
            local seen = observe(self, who)
            seen.ghost = true
            seen.group = group or seen.group
            return seen
        end
        seats.lead.dead = true
        lead:sleep(250)
        online.look(brain, lead, crew)
        tactics.review(crew)
        bench.equal(crew.rising.lead ~= nil, true, "waits while they are in the group")
        group = "group\n  * lead"
        online.look(brain, lead, crew)
        tactics.review(crew)
        bench.equal(crew.rising.lead, nil, "goes to the shrine")
        online.fields[1494], online.plans.lead, online.floors.lead = nil, nil, nil
    end },
    { "a striker that went in first keeps its crew while the others are still at the gate", function()
        local online, brain, member = storied({ "lead" }, { 7 })
        local lead                  = member("lead")
        online.floors.lead          = { [7] = true }
        online.fields[7]            = nil
        online.beside.lead          = nil
        bench.equal(online.ready(brain, lead), false, "without the gate the crew is apart")
        online.floors.lead, online.gates.lead = { [7] = true }, 1494
        bench.equal(online.ready(brain, lead), true, "with the gate")
        online.fields[1494], online.fields[7], online.plans.lead, online.floors.lead, online.gates.lead = nil, nil, nil, nil, nil
    end },
    { "at the gate the crew is gathered only when every member stands by the door to the first floor", function()
        local online, brain, member, kept, maps, seats = storied(nil, { 7 })
        local lead                                     = member("lead")
        member("mend")
        member("more")
        local door = online.door(brain, lead, 5, 28)
        bench.equal(door.x * 100 + door.y, 428, "door")
        bench.equal(door.range, 6, "reach of two steps a member")
        bench.equal(online.gathered(brain, lead), true, "all by the door")
        kept.mend = { doing = { gate = 1494, state = "TRAVEL", task = "TRIP", reason = "muster" } }
        bench.equal(online.gathered(brain, lead), false, "a member on the gate still walking to the door")
        kept.mend = { doing = { gate = 1494, state = "PREPARE", reason = "gate" } }
        bench.equal(online.gathered(brain, lead), true, "a member holding at the gate")
        for _, doing in ipairs({ { gate = 1494, state = "PREPARE", reason = "share" }, { gate = 1494, state = "PREPARE", task = "TRIP", reason = "share" } }) do
            kept.mend = { doing = doing }
            bench.equal(online.gathered(brain, lead), false, "nobody goes in while a bottle changes hands")
            bench.equal(online.gathered(brain, lead, true), true, "a member that waits for or brings a bottle is here to trade")
        end
        kept.more = { doing = { gate = 1494, state = "TRAVEL", task = "TRIP", reason = "muster" } }
        bench.equal(online.gathered(brain, lead, true), false, "no trade before the last member came")
        kept.more = nil
        kept.mend = { doing = { gate = 7, state = "PREPARE", reason = "share" } }
        bench.equal(online.gathered(brain, lead, true), false, "a trade at another gate")
        kept.mend = { doing = { state = "PREPARE", task = "TRIP", reason = "supply" } }
        bench.equal(online.gathered(brain, lead), false, "a member passing by on its way to a shop")
        kept.mend = nil
        seats.lead.x = 30
        bench.equal(online.gathered(brain, lead), false, "me far from the door")
        seats.lead.x = 5
        maps.more    = 7
        bench.equal(online.gathered(brain, lead), true, "a member already on the first floor")
        maps.more  = nil
        local ally = brain.ally
        function brain:ally(who, name)
            return name ~= "more" and ally(self, who, name) or nil
        end
        bench.equal(online.gathered(brain, lead), true, "a member holding at the gate though not on my screen")
        brain.ally                                                                   = ally
        online.fields[1494], online.plans.lead, online.plans.mend, online.plans.more = nil, nil, nil, nil
        online.floors.lead, online.floors.mend, online.floors.more                   = nil, nil, nil
    end },
    { "at the gate a member that stops holding there is apart at once, one off my screen is not", function()
        local online, brain, member, kept = storied(nil, { 7 })
        local lead                        = member("lead")
        member("mend")
        online.floors.lead, online.gates.lead = { [7] = true }, 1494
        assert(online.ready(brain, lead) == true, "not ready")
        local ally = brain.ally
        function brain:ally(who, name)
            return name ~= "mend" and ally(self, who, name) or nil
        end
        bench.equal(online.ready(brain, lead), true, "off my screen")
        brain.ally = ally
        kept.mend  = { doing = { state = "PREPARE", task = "TRIP", reason = "supply" } }
        bench.equal(online.ready(brain, lead), false, "apart")
        kept.mend = nil
        online.fields[1494], online.plans.lead, online.plans.mend, online.floors.lead, online.floors.mend, online.gates.lead = nil, nil, nil, nil, nil, nil
    end },
    { "a map that is not the gate is not taken outside the ground", function()
        local online, brain, member = storied(nil, { 7 })
        local lead                  = member("lead")
        online.floors.lead          = { [7] = true }
        bench.equal(online.ready(brain, lead), false, "ready")
        bench.equal(online.gate(brain, lead, nil), 1494, "gate by its door")
        bench.equal(online.gate(brain, lead, { 3 }), nil, "heading elsewhere")
        online.fields[1494], online.plans.lead, online.floors.lead = nil, nil, nil
    end },
    { "a member whose drink ran out walks out with the crew and tells the old brain it is servicing", function()
        local online, brain, member, kept, maps = storied(nil, { 1494 })
        local lead                              = member("lead")
        local stock                             = 1
        function lead:item_count(item)
            return item == "동동주" and stock or 0
        end
        local observe = brain.observe
        function brain:observe(who)
            local seen = observe(self, who)
            seen.money = 1000
            return seen
        end
        assert(online.ready(brain, lead) == true, "not ready")
        stock        = 0
        local _, why = online.run(brain, lead)
        bench.equal(why, "MOVED", "leave")
        bench.equal(maps.lead, 7, "map")
        bench.equal(kept.lead.servicing.leave, true, "servicing")
        bench.equal(kept.lead.leg, nil, "no leg")
        online.fields[1494], online.plans.lead, online.floors.lead, online.carried.lead = nil, nil, nil, nil
    end },
    { "a member whose drink runs out at the gate tells the old brain it is servicing instead of holding the crew there", function()
        local online, brain, member, kept, maps = storied(nil, { 7 })
        local lead                              = member("lead")
        local stock                             = 1
        function lead:item_count(item)
            return item == "동동주" and stock or 0
        end
        local observe = brain.observe
        function brain:observe(who)
            local seen = observe(self, who)
            seen.money = 1000
            return seen
        end
        online.floors.lead, online.gates.lead = { [7] = true }, 1494
        online.ready(brain, lead)
        stock = 0
        lead:sleep(1000)
        bench.equal(online.ready(brain, lead), false, "the crew does not go in")
        bench.equal(maps.lead, nil, "stays at the gate")
        bench.equal(kept.lead ~= nil and kept.lead.servicing ~= nil and kept.lead.servicing.leave, true, "servicing")
        online.fields[1494], online.plans.lead, online.floors.lead, online.gates.lead, online.carried.lead = nil, nil, nil, nil, nil
    end },
    { "steps back and forth are summed by cause for the run that watches, and telling the cause leaves the fight as it was", function()
        local online = require("crew.online")
        local kept   = {}
        local brain  = {}
        function brain:recall(_, key)
            return kept[key]
        end
        function brain:remember(_, key, value)
            kept[key] = value
        end
        online.swayed(brain, {}, { loot = 3 })
        bench.equal(kept.sways, nil, "nobody watches")
        kept.ledger = { since = "a" }
        online.swayed(brain, {}, { loot = 3 })
        online.swayed(brain, {}, { loot = 4, other = 2 })
        bench.equal(kept.sways.loot, 7, "loot")
        bench.equal(kept.sways.other, 2, "the rest")
        kept.ledger = { since = "b" }
        online.swayed(brain, {}, { other = 1 })
        bench.equal(kept.sways.loot, 0, "a new run starts over")
        bench.equal(kept.sways.other, 1, "a new run starts over")

        local function fight(told)
            local mobs = {}
            for index = 1, 24 do
                mobs[index] = { oid = index, id = 1143, x = 4 + index % 8, y = 9 + index // 8, ratio = 1, hp = 2000000, damage = 1000, speed = 750 }
            end
            local legs   = require("crew.legs")
            local real   = legs.run
            local causes = {}
            legs.run     = function(crew, me, order)
                local direction, wake, pile = real(crew, me, order)
                if told then
                    causes[online.swaying(order)] = true
                end
                return direction, wake, pile
            end
            math.randomseed(7)
            local mind, bot, sent = world(mobs)
            online.run(mind, bot("lead"))
            legs.run     = real
            local spells = {}
            for spell, count in pairs(sent.casts) do
                spells[#spells + 1] = spell .. count
            end
            table.sort(spells)
            return string.format("%d %d %s", sent.steps, sent.swings, table.concat(spells, ",")), causes
        end
        local plain        = fight(false)
        local told, causes = fight(true)
        bench.equal(told, plain, "the same steps, swings and casts")
        bench.equal(next(causes) ~= nil, true, "the cause was asked at every step")
        bench.equal(online.swaying({ sweeps = {}, pile = {} }), "loot", "on the way to a pile")
        bench.equal(online.swaying({}), "other", "any other step")
        bench.equal(plain ~= "0 0 ", true, plain)
    end },
    { "a member whose drink runs out at the gate after an earlier trip starts a new trip instead of reusing the finished one", function()
        local online, brain, member, kept, maps = storied(nil, { 7 })
        local lead                              = member("lead")
        local stock                             = 1
        function lead:item_count(item)
            return item == "동동주" and stock or 0
        end
        local observe = brain.observe
        function brain:observe(who)
            local seen = observe(self, who)
            seen.money = 1000
            return seen
        end
        online.floors.lead, online.gates.lead = { [7] = true }, 1494
        online.ready(brain, lead)
        local old = { at = -1, leave = true }
        brain:remember(lead, "servicing", old)
        stock = 0
        lead:sleep(1000)
        bench.equal(online.ready(brain, lead), false, "the crew does not go in")
        bench.equal(maps.lead, nil, "stays at the gate")
        local now = kept.lead ~= nil and kept.lead.servicing or nil
        bench.equal(now ~= nil and now ~= old and now.at > old.at and now.leave, true, "a newer servicing")
        online.fields[1494], online.plans.lead, online.floors.lead, online.gates.lead, online.carried.lead = nil, nil, nil, nil, nil
    end },
}
