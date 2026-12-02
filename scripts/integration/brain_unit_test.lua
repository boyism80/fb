local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local data     = require("brain.data.combat")
local decide   = require("brain.decide")
local ground   = require("brain.policies.ground")
local hunting  = require("brain.data.hunting")
local party    = require("brain.policies.party")
local items    = require("brain.data.items")
local recovery = require("brain.policies.recovery")
local spells   = require("brain.data.spells")
local driver   = require("sim.world.driver")
local facts    = require("sim.facts")
local roster   = require("sim.world.roster")
local suite    = require("sim.world.suite")

require("brain.policies.sweep").on = true

local records = nil
local mind    = nil

local function shared()
    records = records or require(roster.team.data)
    mind    = mind or brain.new()
    return records, mind
end

local ONLY = os.getenv("UNIT_ONLY")

local function skipped(name)
    return ONLY ~= nil and string.find(name, ONLY, 1, true) == nil
end

local function report(name, passed, detail)
    log("debug",
        string.format("[unit] %s %s%s", passed and "PASS" or "FAIL", name, passed and "" or " : " .. tostring(detail)))
    return passed
end

local function mob_named(name, x, y, oid)
    for _, mob in pairs(hunting.mobs) do
        if mob.name == name then
            local copy = {}
            for key, value in pairs(mob) do
                copy[key] = value
            end
            copy.x, copy.y, copy.oid, copy.ratio = x, y, oid, 1
            return copy
        end
    end
    error("no mob " .. name)
end

local function state(name, changes)
    local list, brain_ = shared()
    local base         = driver.prepare(suite.profile(list, name, 100000, brain_), roster.team)
    base.bag           = driver.stocked(base.bag.capacity)
    base.spells        = driver.versed(base.spells or {})
    base.record        = { memory = { serviced = 0 }, failures = {} }
    base.now           = 1000
    base.party         = {}
    base.group         = {}
    base.buffs         = {}
    base.pace          = { swing = data.swing, step = data.walk }
    base.world.x       = 10
    base.world.y       = 10
    base.world.mobs    = {}
    base.world.items   = {}
    base.self.hp       = base.self.max_hp
    base.self.mp       = base.self.max_mp
    for key, value in pairs(changes or {}) do
        base.self[key] = value
    end
    return base, facts.bind(brain_, base)
end

local function captured(name)
    local list, brain_ = shared()
    local found        = nil
    for _, record in ipairs(list.records) do
        if found == nil and record.snap.self.name == name then
            found = record.snap
        end
    end
    local base   = driver.prepare(found, roster.solo)
    base.bag     = driver.stocked(base.bag.capacity)
    base.now     = 1000
    base.party   = {}
    base.group   = {}
    base.pace    = { swing = data.swing, step = data.walk }
    base.self.hp = base.self.max_hp
    base.self.mp = base.self.max_mp
    return base, facts.bind(brain_, base)
end

local function buffed(snap)
    local active = {}
    for _, name in ipairs(snap.buffs or {}) do
        active[name] = true
    end
    for _, learned in ipairs(snap.spells or {}) do
        local spell = spells.spells[learned.name]
        if spell ~= nil and spell.role == "BUFF" then
            active[learned.name] = true
        end
    end
    local list = {}
    for name in pairs(active) do
        table.insert(list, name)
    end
    table.sort(list)
    return list
end

local function surround(snap, name, count)
    local spots = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    for index = 1, count do
        table.insert(snap.world.mobs,
            mob_named(name, snap.world.x + spots[index][1], snap.world.y + spots[index][2], 100 + index))
    end
    return snap.world.mobs[1]
end

local function unhealed(snap)
    local kept = {}
    for _, learned in ipairs(snap.spells) do
        if (spells.spells[learned.name] or {}).role ~= "HEAL" then
            table.insert(kept, learned)
        end
    end
    snap.spells = kept
    local held  = {}
    for _, item in ipairs(snap.bag.items) do
        if (items[item.name] or {}).hp == nil then
            table.insert(held, item)
        end
    end
    snap.bag.items, snap.bag.used = held, #held
end

local function without(snap, name)
    local kept = {}
    for _, learned in ipairs(snap.spells) do
        if learned.name ~= name then
            table.insert(kept, learned)
        end
    end
    snap.spells = kept
end

local function open_ground(bound, map)
    local function open(cx, cy)
        for x = cx - 1, cx + 3 do
            for y = cy - 2, cy + 2 do
                if bound.floor(map, x, y) == false then
                    return false
                end
            end
        end
        return true
    end
    for y = 3, 80 do
        for x = 3, 80 do
            if open(x, y) then
                return x, y
            end
        end
    end
    return nil, nil
end

local function walled(bound)
    return setmetatable({
        steps = function()
            return { false }
        end,
    }, { __index = bound })
end


local function poets_beside(share)
    local snap, bound                          = state("warrior3")
    local ox, oy                               = open_ground(bound, 1575)
    local one                                  = state("poet3")
    local two                                  = state("poet3")
    two.self.name                              = two.self.name .. "b"
    snap.world.map, snap.world.x, snap.world.y = 1575, ox + 1, oy
    one.world.map, one.world.x, one.world.y    = 1575, ox + 3, oy - 1
    two.world.map, two.world.x, two.world.y    = 1575, ox + 3, oy + 1
    local mob                                  = mob_named("흉노전사", ox, oy, 901)
    mob.attack                                 = "AGGRESSIVE"
    snap.world.mobs                            = { mob }
    one.world.mobs                             = { mob }
    two.world.mobs                             = { mob }
    snap.self.hp                               = math.floor(snap.self.max_hp * share)
    snap.self.struck                           = 0
    snap.record.memory.battle                  = { map = 1575, oid = 901 }
    snap.record.memory.ground                  = "흉노족5-"
    snap.record.memory.commit                  = "흉노족5-"
    local names                                = { snap.self.name, one.self.name, two.self.name }
    snap.group, snap.leader                    = names, names[1]
    one.group, two.group                       = names, names
    one.leader, two.leader                     = names[1], names[1]
    snap.party                                 = { party.profile(one, bound, nil), party.profile(two, bound, nil) }
    local crew                                 = require("brain.policies.escort").present(snap, bound)
    return snap, bound, mob, crew ~= nil and crew.heal / 1000 or 0
end

local function heals_dropped(snap)
    local kept = {}
    for _, learned in ipairs(snap.spells) do
        if (spells.spells[learned.name] or {}).role ~= "HEAL" then
            table.insert(kept, learned)
        end
    end
    snap.spells = kept
end

local apart_grounds = { ["rogue50+poet65"] = "평양자호굴", ["poet65+rogue50"] = "평양자호굴" }

local function apart_floors(me, mate, changes)
    local first, seen          = state(me)
    local team                 = state(mate)
    first.party                = { party.profile(team, seen, nil) }
    first.group                = { team.self.name, first.self.name }
    first.leader               = first.self.name
    first.record.memory.commit = apart_grounds[me .. "+" .. mate]
    local plan                 = party.plan(first, seen)
    local snap, bound          = state(me)
    local crew                 = state(mate)
    crew.world.map             = plan.floors[1].map
    snap.world.map             = plan.floors[#plan.floors].map
    snap.party                 = { party.profile(crew, bound, nil) }
    for key, value in pairs(changes or {}) do
        snap.party[1][key] = value
    end
    snap.group                = { crew.self.name, snap.self.name }
    snap.leader               = snap.self.name
    snap.record.memory.commit = plan.name
    snap.buffs                = {}
    for _, learned in ipairs(snap.spells) do
        local spell = spells.spells[learned.name]
        if spell ~= nil and spell.role == "BUFF" then
            table.insert(snap.buffs, learned.name)
        end
    end
    return snap, bound
end

local function after_flight(me, lead)
    local head, seen           = state(lead)
    local mate                 = state(me)
    head.party                 = { party.profile(mate, seen, nil) }
    head.group                 = { head.self.name, mate.self.name }
    head.leader                = head.self.name
    local plan                 = party.plan(head, seen)
    local profile              = party.profile(head, seen, nil)
    local snap, bound          = state(me)
    snap.party                 = { profile }
    snap.group                 = { head.self.name, snap.self.name }
    snap.leader                = head.self.name
    snap.record.memory.fleeing = { map = plan.floors[1].map, name = "x", at = snap.now - 9000, ends = snap.now - 5000 }
    snap.record.memory.joined  = snap.now - 60000
    snap.buffs                 = {}
    for _, learned in ipairs(snap.spells) do
        local spell = spells.spells[learned.name]
        if spell ~= nil and spell.role == "BUFF" then
            table.insert(snap.buffs, learned.name)
        end
    end
    return snap, bound, profile, plan
end

local function leave_by(name, walk, trapped, drop, beside)
    local snap, bound = state(name)
    local go = require("brain.trees.go")
    for _, spell in ipairs(drop or {}) do
        without(snap, spell)
    end
    if trapped then
        snap.self.struck = 0
        snap.record.memory.spot = { map = snap.world.map, x = snap.world.x, y = snap.world.y, at = 0 }
    end
    for index, mob in ipairs(beside or {}) do
        table.insert(snap.world.mobs, mob_named(mob, snap.world.x + 1, snap.world.y, 900 + index))
    end
    local options = {}
    for index = 1, #go.jumps(snap, false) do
        table.insert(options, { index = index, cost = 30, dest = 29 })
    end
    local mock = setmetatable({
        leaps = function()
            return { walk = walk, options = options }
        end,
    }, { __index = bound })
    local chosen = go.choose(snap, mock, { maps = { 29 }, leaving = true },
        { closed = {}, perilous = {}, shunned = {}, spent = {} })
    return chosen ~= nil and chosen.name or "WALK"
end

local function threatened_walk(width, height, setup)
    local enums  = require("sim.world.runtime").enums()
    local open   = string.rep("\0", width * height)
    local map    = require("sim.world.map").new(1,
        { width = width, height = height, blocked = open, collisions = open }, enums)
    local threat = { x = setup.from[1], y = setup.from[2], data = { id = 7, speed = setup.speed } }
    map:enter(threat)
    local world    = {
        map = map,
        mobs = { [1] = threat },
        characters = {},
        enums = enums,
        move = function(self, object, direction)
            local allowed, x, y = self.map:passable(object.x, object.y, direction, object)
            if allowed ~= true then
                return false
            end
            self.map:shift(object, x, y)
            return true
        end,
    }
    local walker   = setmetatable({
        active = world,
        me = { x = 0, y = height // 2, hp = 100, dead = false },
        clock = 0,
        ends = 60000,
        pace = { step = 250 },
        memory = {},
        session = { group = function() return nil end, profiles = {} },
    }, { __index = driver.Actor })
    walker.closest = math.huge
    walker.advance = function(self, duration)
        self.clock = self.clock + duration
        if setup.at ~= nil and self.clock >= setup.at and threat.x ~= setup.to[1] then
            map:shift(threat, setup.to[1], setup.to[2])
        end
        self.closest = math.min(self.closest, math.abs(self.me.x - threat.x) + math.abs(self.me.y - threat.y))
    end
    return walker, threat
end

local function hooked(list, steps)
    local hooks = require("sim.hooks")
    local fired = {}
    local actor = {
        clock = 0,
        base = { self = { name = "hooked", class = "ROGUE", level = 99 } },
        active = { map = { id = 1 }, mobs = {} },
        me = { x = 5, y = 5, hp = 100, mp = 10, stats = { kills = 1 } },
        session = { actors = {} },
        options = { hooks = hooks.build(list), stall = 30000, bounce = 1000 },
        fire = function(_, rule)
            table.insert(fired, rule)
        end,
    }
    actor.session.actors[1] = actor
    local snap, bound = state("rogue99")
    for _, step in ipairs(steps) do
        actor.clock = step.at
        for key, value in pairs(step.me or {}) do
            actor.me[key] = value
        end
        hooks.check(actor, snap, bound, step.decision, step.path)
    end
    return table.concat(fired, " ")
end

local spy_layouts = {
    landed = {
        { "검", 1, 14 }, { "검", 3, 17 }, { "유", 9, 20 }, { "수", 7, 11 }, { "검", 3, 18 }, { "검", 6, 20 }, { "검", 4, 16 },
        { "유", 7, 17 }, { "유", 1, 18 }, { "유", 5, 16 }, { "수", 5, 17 }, { "수", 1, 21 }, { "유", 1, 23 }, { "수", 7, 24 },
        { "유", 4, 10 },
    },
    closed = {
        { "검", 1, 15 }, { "검", 2, 17 }, { "유", 9, 19 }, { "수", 7, 12 }, { "검", 2, 18 }, { "검", 6, 19 }, { "검", 3, 16 },
        { "유", 6, 17 }, { "유", 1, 18 }, { "유", 4, 16 }, { "수", 5, 17 }, { "수", 1, 20 }, { "유", 1, 22 }, { "수", 6, 24 },
        { "유", 3, 10 },
    },
    asked = {
        { "유", 1, 21 }, { "유", 8, 19 }, { "수", 6, 23 }, { "검", 2, 19 }, { "검", 5, 19 }, { "유", 6, 17 }, { "유", 1, 18 },
        { "수", 5, 18 }, { "수", 1, 19 }, { "검", 2, 17 }, { "검", 3, 17 }, { "유", 3, 16 }, { "검", 1, 15 }, { "수", 6, 12 },
        { "유", 2, 10 },
    },
    sealed = {
        { "검", 1, 15 }, { "검", 2, 17 }, { "유", 7, 19 }, { "수", 5, 12 }, { "검", 2, 18 }, { "검", 4, 19 }, { "검", 9, 13 },
        { "검", 3, 17 }, { "유", 5, 17 }, { "유", 1, 18 }, { "유", 2, 16 }, { "수", 4, 18 }, { "수", 1, 19 }, { "유", 1, 20 },
        { "수", 5, 23 }, { "유", 2, 11 },
    },
}
local spy_plan    = nil

local function spy_house(who, layout, mine, theirs, setup)
    if spy_plan == nil then
        local first, sight = state("warrior99")
        spy_plan           = ground.hold({ first, (state("poet99")) }, sight, "부여비밀세작의집")
        if spy_plan == nil then
            error("premise: no plan for the ground")
        end
    end
    local kinds       = { ["검"] = "일본밀정'검", ["유"] = "일본밀정'유", ["수"] = "일본밀정'수" }
    local mobs, taken = {}, {}
    for index, entry in ipairs(layout) do
        local mob  = mob_named(kinds[entry[1]], entry[2], entry[3], 100 + index)
        mob.attack = "AGGRESSIVE"
        table.insert(mobs, mob)
        table.insert(taken, { x = mob.x, y = mob.y })
    end
    local snap, bound                          = state(who == "W" and "warrior99" or "poet99")
    local mate, seen                           = state(who == "W" and "poet99" or "warrior99")
    local me, name                             = snap.self.name, mate.self.name
    local lead                                 = who == "W" and me or name
    snap.world.map, snap.world.x, snap.world.y = mine[1], mine[2], mine[3]
    mate.world.map, mate.world.x, mate.world.y = theirs[1], theirs[2], theirs[3]
    snap.world.mobs, snap.world.occupied       = mobs, taken
    mate.world.mobs, mate.world.occupied       = mate.world.map == snap.world.map and mobs or {},
        mate.world.map == snap.world.map and taken or {}
    snap.buffs, mate.buffs                     = buffed(snap), buffed(mate)
    for _, extra in ipairs({ "무장", "보호" }) do
        table.insert(snap.buffs, extra)
        table.insert(mate.buffs, extra)
    end
    snap.group, snap.leader                         = { lead, lead == me and name or me }, lead
    mate.group, mate.leader                         = snap.group, lead
    snap.record.memory.commit                       = spy_plan.name
    mate.record.memory.commit                       = spy_plan.name
    local posted                                    = setup(snap, mate, bound, mobs)
    snap.party                                      = { party.profile(mate, seen, posted) }
    bound.ally                                      = function(asked)
        return asked == name and mate.world.map == snap.world.map and { oid = 9001, x = mate.world.x, y = mate.world.y, percent = 100 } or nil
    end
    local plan_of, vanguard_of, named_of            = party.plan, party.vanguard, party.vanguard_name
    party.plan                                      = function()
        return spy_plan
    end
    party.vanguard_name                             = function()
        return lead
    end
    party.vanguard                                  = function(view)
        return lead ~= view.self.name and party.members(view)[1] or nil
    end
    data.trace                                      = true
    local ok, chosen                                = pcall(decide.choose, snap, bound, nil, nil)
    data.trace                                      = false
    party.plan, party.vanguard, party.vanguard_name = plan_of, vanguard_of, named_of
    bound.direct(me, nil)
    bound.direct(name, nil)
    if ok == false then
        error(chosen)
    end
    local rows = decide.offers[me] or {}
    return chosen or {}, rows[1] ~= nil and rows[1].path or ""
end

local function crowded(who, spots, tune)
    battle.forget()
    party.forget()
    decide.forget()
    local snap, bound                          = state(who)
    snap.world.map, snap.world.x, snap.world.y = 1554, 20, 20
    snap.world.occupied                        = {}
    snap.buffs                                 = buffed(snap)
    snap.group                                 = { snap.self.name }
    local mates                                = {}
    for index, name in ipairs({ "poet4", "poet4b" }) do
        local mate, seen                           = state(name)
        mate.world.map, mate.world.x, mate.world.y = 1554, 19, 19 + index
        mate.buffs                                 = buffed(mate)
        table.insert(snap.party, party.profile(mate, seen, { task = "AID" }))
        table.insert(snap.group, mate.self.name)
        mates[mate.self.name] = { oid = 9000 + index, x = mate.world.x, y = mate.world.y, percent = 100 }
    end
    snap.leader = snap.self.name
    bound.ally  = function(asked)
        return mates[asked]
    end
    for index, spot in ipairs(spots) do
        local mob  = mob_named(spot[1], 20 + spot[2], 20 + spot[3], 500 + index)
        mob.attack = "AGGRESSIVE"
        table.insert(snap.world.mobs, mob)
        table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
    end
    if tune ~= nil then
        tune(snap)
    end
    local best = battle.choose(snap, bound, snap.world.mobs[1], true)
    return tostring(best and best.key), best ~= nil and #(best.extra or {}) or -1, best
end

local function uncursing(tune)
    return function(snap)
        for _, member in ipairs(snap.party or {}) do
            local kept = {}
            for _, learned in ipairs(member.spells or {}) do
                local spell = spells.spells[learned.name]
                if spell == nil or spell.role ~= "DEBUFF" then
                    table.insert(kept, learned)
                end
            end
            member.spells = kept
        end
        if tune ~= nil then
            tune(snap)
        end
    end
end

local function cursed(tune)
    return function(snap)
        snap.record.memory.marks = snap.record.memory.marks or {}
        for _, mob in ipairs(snap.world.mobs or {}) do
            snap.record.memory.marks[tostring(mob.oid)] = { ["혼마술"] = snap.now }
        end
        if tune ~= nil then
            tune(snap)
        end
    end
end

local function beset(share, hp)
    battle.forget()
    party.forget()
    decide.forget()
    local snap, bound                          = state("warrior4")
    snap.world.map, snap.world.x, snap.world.y = 1554, 20, 20
    snap.world.occupied                        = {}
    snap.buffs                                 = buffed(snap)
    snap.group                                 = { snap.self.name }
    local mates                                = {}
    for index, name in ipairs({ "poet4", "poet4b" }) do
        local mate, seen                           = state(name)
        mate.world.map, mate.world.x, mate.world.y = 1554, 19, 19 + index
        mate.buffs                                 = buffed(mate)
        mate.self.mp                               = math.floor(mate.self.max_mp * share)
        table.insert(snap.party, party.profile(mate, seen, { task = "AID" }))
        table.insert(snap.group, mate.self.name)
        mates[mate.self.name] = { oid = 9000 + index, x = mate.world.x, y = mate.world.y, percent = 100 }
    end
    snap.leader = snap.self.name
    bound.ally  = function(asked)
        return mates[asked]
    end
    for index, spot in ipairs({ { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
        local mob  = mob_named("흉노전사", 20 + spot[1], 20 + spot[2], 500 + index)
        mob.attack = "AGGRESSIVE"
        table.insert(snap.world.mobs, mob)
        table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
    end
    snap.self.hp = math.floor(snap.self.max_hp * hp)
    return snap, bound, snap.world.mobs[1]
end

local function covering(comers, pocket, blocked, mana, beneath, kind, beside, extra)
    battle.forget()
    party.forget()
    decide.forget()
    local cover      = require("brain.tasks.cover")
    local lead, seen = state("warrior4")
    local poets      = { (state("poet4")), (state("poet4b")) }
    local team       = { lead, poets[1], poets[2] }
    local names      = { lead.self.name, poets[1].self.name, poets[2].self.name }
    lead.world.map   = 1576
    local ox, oy     = open_ground(seen, 1576)
    local spots      = { { ox + 12, oy + 6 }, { ox + 6, oy + 6 }, { ox + 12, oy + 8 } }
    if extra ~= nil and extra.spot ~= nil then
        spots[2] = { spots[1][1] + extra.spot[1], spots[1][2] + extra.spot[2] }
    end
    for index, member in ipairs(team) do
        member.world.map, member.world.x, member.world.y = 1576, spots[index][1], spots[index][2]
        member.world.mobs, member.world.occupied         = {}, {}
        member.buffs                                     = buffed(member)
        member.group                                     = names
        member.leader                                    = lead.self.name
        member.record.memory.commit                      = "흉노족5-"
    end
    poets[1].self.mp = math.floor(poets[1].self.max_mp * (mana or 1))
    local views      = { seen, facts.bind(select(2, shared()), poets[1]), facts.bind(select(2, shared()), poets[2]) }
    local idle       = { task = "FIELD", kind = ACTION.HOLD }
    lead.party       = { party.profile(poets[1], views[2], idle), party.profile(poets[2], views[3], idle) }
    local plan       = party.plan(lead, seen)
    local me         = {}
    for key, entry in pairs(poets[1]) do
        me[key] = entry
    end
    local bound          = facts.bind(select(2, shared()), me)
    me.party             = { party.profile(lead, seen, idle), party.profile(poets[2], views[3], idle) }
    me.party[1].plan     = plan
    me.party[1].vanguard = lead.self.name
    if blocked then
        me.party[2].blocker = { x = me.world.x, y = me.world.y }
    end
    me.world.mobs     = {}
    me.world.occupied = {}
    for index = 1, comers do
        local mob  = mob_named(kind or "흉노평민", me.world.x - (pocket and 1 or 2) - index,
            me.world.y + (pocket and 0 or index % 2),
            500 + index)
        mob.attack = "AGGRESSIVE"
        table.insert(me.world.mobs, mob)
    end
    if beneath then
        table.insert(me.world.mobs, mob_named("흉노평민", me.world.x, me.world.y, 599))
    end
    for index = 1, beside or 0 do
        local side = ({ { 1, 0 }, { 0, 1 }, { 0, -1 } })[index]
        local mob  = mob_named(kind or "흉노평민", me.world.x + side[1], me.world.y + side[2], 550 + index)
        mob.attack = "AGGRESSIVE"
        table.insert(me.world.mobs, mob)
    end
    for index = 1, extra ~= nil and extra.lead or 0 do
        local spot = ({ { 3, -1 }, { 4, 0 }, { 1, -3 }, { 2, -3 } })[index]
        local mob  = mob_named(kind or "흉노평민", lead.world.x + spot[1], lead.world.y + spot[2], 570 + index)
        mob.attack = "AGGRESSIVE"
        table.insert(me.world.mobs, mob)
    end
    for index = 1, extra ~= nil and extra.far or 0 do
        local mob  = mob_named(kind or "흉노평민", lead.world.x + 2 + index, lead.world.y, 590 + index)
        mob.attack = "AGGRESSIVE"
        table.insert(me.world.mobs, mob)
    end
    for _, mob in ipairs(me.world.mobs) do
        table.insert(me.world.occupied, { x = mob.x, y = mob.y })
    end
    for _, side in ipairs(pocket and { { 1, 0 }, { 0, 1 }, { 0, -1 } } or {}) do
        table.insert(me.world.occupied, { x = me.world.x + side[1], y = me.world.y + side[2] })
    end
    if cover.off_way(me) == false or cover.alone(me) == false then
        return -math.huge, cover.cast(me, bound) ~= nil
    end
    return cover.worth(me, bound), cover.cast(me, bound) ~= nil
end

local function mustered(who, part, mana, dosed)
    battle.forget()
    party.forget()
    decide.forget()
    local muster = require("brain.tasks.muster")
    muster.forget()
    local lead, seen = state("warrior4")
    local poets      = { (state("poet4")), (state("poet4b")) }
    local team       = { lead, poets[1], poets[2] }
    local names      = { lead.self.name, poets[1].self.name, poets[2].self.name }
    lead.self.hp     = math.floor(lead.self.max_hp * part)
    lead.world.map   = 1576
    local exit       = seen.route({ 1577 }).path[1]
    local spots      = {}
    for dx = -3, 3 do
        for dy = -3, 3 do
            local walk = seen.steps(1576, exit.x + dx, exit.y + dy, { { x = exit.x, y = exit.y, range = 0 } })[1]
            if type(walk) == "number" and walk >= 1 and walk <= 3 then
                table.insert(spots, { x = exit.x + dx, y = exit.y + dy, walk = walk })
            end
        end
    end
    table.sort(spots, function(left, right)
        return left.walk < right.walk
    end)
    local mates = {}
    for index, member in ipairs(team) do
        member.world.map, member.world.x, member.world.y = 1576, spots[index].x, spots[index].y
        member.world.mobs, member.world.occupied         = {}, {}
        member.buffs                                     = buffed(member)
        member.group                                     = names
        member.leader                                    = lead.self.name
        member.record.memory.commit                      = "흉노족5-"
        mates[member.self.name]                          = { oid = 9000 + index, x = member.world.x, y = member.world.y, percent = 100 }
    end
    for _, poet in ipairs(poets) do
        poet.self.mp = math.floor(poet.self.max_mp * mana)
        if dosed == false then
            poet.bag = { items = {}, used = 0, capacity = poet.bag.capacity }
        end
    end
    local views            = { seen, facts.bind(select(2, shared()), poets[1]), facts.bind(select(2, shared()), poets[2]) }
    local idle             = { task = "FIELD", kind = ACTION.HOLD }
    lead.party             = { party.profile(poets[1], views[2], idle), party.profile(poets[2], views[3], idle) }
    local plan             = party.plan(lead, seen)
    lead.record.memory.leg = { name = plan.name, map = 1577 }
    local me, bound        = lead, seen
    if who == "poet" then
        me = {}
        for key, entry in pairs(poets[1]) do
            me[key] = entry
        end
        bound                = facts.bind(select(2, shared()), me)
        me.party             = { party.profile(lead, seen, idle), party.profile(poets[2], views[3], idle) }
        me.party[1].plan     = plan
        me.party[1].vanguard = lead.self.name
    end
    bound.ally = function(asked)
        return mates[asked]
    end
    local hunt = require("brain.trees.hunt").tree
    muster.ready(me, bound)
    local early       = require("brain.tree").run(hunt, me, bound)
    local held        = early == nil or early.action == nil or early.action.dest == nil or early.action.dest.maps == nil
    me.now            = me.now + 10000
    local found, path = require("brain.tree").run(hunt, me, bound)
    local dest        = found ~= nil and found.action ~= nil and found.action.dest or nil
    local heal        = muster.heal(me, bound)
    return {
        ready   = muster.ready(me, bound),
        held    = held,
        crossed = dest ~= nil and dest.maps ~= nil and dest.maps[1] or nil,
        path    = type(path) == "table" and table.concat(path, ">") or "",
        thirsts = muster.thirsts(me, bound),
        dry     = muster.thirsts(me, bound) and muster.dry(me),
        heal    = heal ~= nil and heal.key or nil,
        aimed   = heal ~= nil and heal.oid == mates[lead.self.name].oid,
    }
end

local function pouring(poet, striker, mine, theirs)
    party.forget()
    decide.forget()
    local snap, bound                          = state(poet)
    local mate, seen                           = state(striker)
    local me, name                             = snap.self.name, mate.self.name
    snap.world.map, snap.world.x, snap.world.y = 1554, 10, 10
    mate.world.map, mate.world.x, mate.world.y = 1554, 12, 10
    snap.world.occupied, mate.world.occupied   = {}, {}
    snap.buffs, mate.buffs                     = buffed(snap), buffed(mate)
    for _, extra in ipairs({ "무장", "보호" }) do
        table.insert(snap.buffs, extra)
        table.insert(mate.buffs, extra)
    end
    snap.self.mp            = math.floor(snap.self.max_mp * mine)
    mate.self.mp            = math.floor(mate.self.max_mp * theirs)
    snap.group, snap.leader = { name, me }, name
    mate.group, mate.leader = snap.group, name
    snap.party              = { party.profile(mate, seen, { task = "FIELD", kind = ACTION.ATTACK }) }
    bound.ally              = function(asked)
        return asked == name and { oid = 9001, x = mate.world.x, y = mate.world.y, percent = 100 } or nil
    end
    local poured            = require("brain.tasks.aid").pour(snap, bound)
    local ok, chosen        = pcall(decide.choose, snap, bound, nil, nil)
    if ok == false then
        error(chosen)
    end
    return poured, chosen or {}, snap
end

local function dogged(snap, bound, steps)
    local fired             = {}
    local dog               = require("sim.hooks")
    local actor             = {
        clock = 0,
        me = { stats = { kills = 1, exp = 0 } },
        session = { actors = {} },
        fire = function(_, rule)
            fired[rule] = true
        end,
    }
    actor.session.actors[1] = actor
    for _, step in ipairs(steps) do
        actor.clock = step.at
        if step.change ~= nil then
            step.change(snap, actor)
        end
        dog.check(actor, snap, bound, step.decision, step.path)
    end
    return fired
end

local function repeated(count, spacing, decision, path, change)
    local steps = {}
    for index = 1, count do
        table.insert(steps, { at = index * spacing, decision = decision, path = path, change = change })
    end
    return steps
end

local function recorded(name)
    local _, brain_ = shared()
    local module = "sim.data.cases." .. name
    package.loaded[module] = nil
    local snap = require(module)
    return snap, facts.bind(brain_, snap)
end

local function as_healer(snap, bound)
    local poet  = snap.party[1]
    local world = {}
    for key, value in pairs(snap.world) do
        world[key] = value
    end
    world.x, world.y = poet.world.x, poet.world.y
    local view = {}
    for key, value in pairs(snap) do
        view[key] = value
    end
    view.self, view.bag, view.spells, view.buffs, view.pace, view.persona = poet.self, poet.bag, poet.spells, poet.buffs, poet.pace, poet.persona
    view.world                                                            = world
    view.record                                                           = { memory = { serviced = 0 }, failures = {} }
    view.party                                                            = { {
        self = snap.self,
        world = { map = snap.world.map, x = snap.world.x, y = snap.world.y },
        bag = snap.bag,
        spells = snap.spells,
        buffs = snap.buffs,
        pace = snap.pace,
        task = "DEFEND",
    } }
    local _, brain_                                                       = shared()
    local query                                                           = facts.bind(brain_, view)
    query.ally                                                            = function(name)
        return name == snap.self.name and { oid = 9001, percent = 100 * snap.self.hp / snap.self.max_hp } or nil
    end
    return view, query
end

local function swings_watched(snap, bound)
    local hits  = {}
    local actor = {
        clock = 0,
        me = { stats = { kills = 1, exp = 0 } },
        session = { actors = {} },
        fire = function(_, rule)
            hits[rule] = true
        end,
    }
    local check = require("sim.hooks").check
    for _ = 1, 8 do
        actor.clock = actor.clock + 100
        check(actor, snap, bound, { task = "FIELD", kind = ACTION.ATTACK, key = "SWING" }, "strike")
    end
    return hits
end

local function swings_watched_dry(snap, bound)
    local hits  = {}
    local actor = {
        clock = 0,
        me = { stats = { kills = 1, exp = 0 }, mp = snap.self.mp, hp = snap.self.hp, max_hp = snap.self.max_hp },
        session = { actors = {} },
        fire = function(_, rule)
            hits[rule] = true
        end,
    }
    local check = require("sim.hooks").check
    for index = 1, 40 do
        actor.clock = index * 1000
        check(actor, snap, bound, { task = "DEFEND", kind = ACTION.ATTACK, key = "SWING" }, "weigh")
    end
    return hits
end

local function any()
    return true
end

local NULL = {
    write = function()
    end,
    flush = function()
    end,
}

local function scene(name, members, options)
    if skipped(name) then
        return true
    end
    data.trace = true
    local list, brain_ = shared()
    local profiles = {}
    for _, member in ipairs(members) do
        local snap = suite.profile(list, member, 100000, brain_)
        local ready = {}
        for key, entry in pairs(snap) do
            ready[key] = entry
        end
        ready.bag       = options.bare and { items = {}, used = 0, capacity = snap.bag.capacity } or driver.stocked(snap.bag.capacity)
        ready.spells    = driver.versed(snap.spells or {})
        snap            = ready
        local overrides = { grouping = true }
        for key, value in pairs(options.changes ~= nil and options.changes[#profiles + 1] or {}) do
            overrides[key] = value
        end
        table.insert(profiles, {
            profile = snap,
            overrides = overrides,
            prepared = options.bare ~= true,
            rooted = options.rooted ~= nil and options.rooted[#profiles + 1] or nil
        })
    end
    local settings = setmetatable({
        seed = options.seed or 1,
        output = NULL,
        goal = options.goal,
        guard = true,
        halt = true,
        stall = 30000,
        bounce = 1000,
        sparse = options.sparse,
        arrange = options.arrange,
        drops = false,
        duration = (options.seconds or 120) * 1000,
    }, { __index = roster.team })
    local trace = os.getenv("UNIT_TRACE")
    if trace ~= nil then
        settings.acts   = true
        settings.output = io.open(trace, "wb")
    end
    local _, session = driver.team(brain_, profiles, settings, options.ground or {})
    local verdict    = session.verdict or "NO_GOAL"
    local checked    = true
    local detail     = {}
    if options.check ~= nil then
        local note
        checked, note = options.check(session)
        table.insert(detail, note)
    end
    for _, actor in ipairs(session.actors) do
        local rows = decide.offers[actor.base.self.name or ""] or {}
        local top  = rows[1] or {}
        table.insert(detail,
            string.format("%s map=%s (%s,%s) hp=%s mp=%s %s %s", actor.base.self.name, actor.active.map.id,
                actor.me.x, actor.me.y, actor.me.hp, actor.me.mp, tostring(top.task), tostring(top.path)))
    end
    return report(name, verdict == "PASS" and checked,
        string.format("%s t=%.0fs | %s", verdict, session.clock / 1000, table.concat(detail, " | ")))
end

local function case(name, body)
    return function()
        if skipped(name) then
            return true
        end
        require("brain.policies.party").forget()
        require("brain.decide").forget()
        local ok, passed, detail = pcall(body)
        if ok == false then
            return report(name, false, passed)
        end
        return report(name, passed, detail)
    end
end

test_suite {
    name      = "Brain Unit Test",
    bot_count = 0,

    scenarios = {
        {
            parallel = {
                [0] = {
                    case("a mage with 헬파이어 rests to its strongest spell of fixed cost, not to all its mana", function()
                        local snap  = state("mage99")
                        local prime = recovery.prime(snap)
                        return prime > 0 and prime <= snap.self.max_mp,
                            string.format("prime=%.0f max=%d", prime, snap.self.max_mp)
                    end),
                    case("a mage beside its warrior and poet still casts 헬파이어 at full mana, its mana refilled after", function()
                        local snap, bound = state("mage99")
                        local names       = { snap.self.name }
                        snap.party        = {}
                        for index, name in ipairs({ "warrior99", "poet99" }) do
                            local mate = state(name)
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x,
                                snap.world.y + index
                            table.insert(snap.party, party.profile(mate, bound, nil))
                            table.insert(names, mate.self.name)
                        end
                        snap.group, snap.leader = names, names[2]
                        local mob               = surround(snap, "흑해골", 1)
                        local pick              = battle.choose(snap, bound, mob, true)
                        return pick ~= nil and pick.key == "헬파이어", tostring(pick and pick.key)
                    end),
                    case("a mage at full mana casts 헬파이어 at a lone 흑해골 unless the server still delays it", function()
                        local function picked(delay)
                            local snap, bound = state("mage99")
                            snap.buff_left    = delay ~= nil and { ["헬파이어"] = delay } or {}
                            local mob         = surround(snap, "흑해골", 1)
                            local pick        = battle.choose(snap, bound, mob, true)
                            return pick ~= nil and pick.key or "nil"
                        end
                        local ready, delayed = picked(nil), picked(5000)
                        return ready == "헬파이어" and delayed ~= "헬파이어",
                            string.format("ready=%s delayed=%s", ready, delayed)
                    end),
                    case("a cast whose fixed delay the server may not tell yet is held by the bot's own record of it", function()
                        local snapshot = require("brain.snapshot")
                        local cooled   = combat.cooled(nil, "초혼비무", 1000)
                        local early    = snapshot.cooling({ now = 11000, buff_left = { ["헬파이어"] = 3000 } }, cooled)
                        local late     = snapshot.cooling({ now = 32000 }, cooled)
                        local formula  = combat.cooled(nil, "백호의희원", 1000)
                        return early["초혼비무"] == 20000 and early["헬파이어"] == 3000 and late["초혼비무"] == nil and formula == nil,
                            string.format("early=%s late=%s formula=%s", tostring(early["초혼비무"]),
                                tostring(late["초혼비무"]), tostring(formula))
                    end),
                    case("a warrior's fight is worked out without the strike its delay holds", function()
                        local snap, bound = state("warrior3")
                        local mob         = mob_named("흉노전사", snap.world.x + 1, snap.world.y, 501)
                        local ready       = combat.outcome(snap, bound, mob, nil, 100)
                        snap.buff_left    = { ["초혼비무"] = 20000, ["쇄혼비무"] = 20000 }
                        local held        = combat.outcome(snap, bound, mob, nil, 100)
                        return held.time > ready.time, string.format("ready=%.0f held=%.0f", ready.time, held.time)
                    end),
                    case("a mage's 지폭지술 counts every mob in sight and 삼매진화 the mobs beside its target", function()
                        local function picked(spots, cooling)
                            local snap, bound = state("mage3")
                            snap.buff_left    = cooling or {}
                            for index, spot in ipairs(spots) do
                                table.insert(snap.world.mobs,
                                    mob_named("흉노전사", snap.world.x + spot[1], snap.world.y + spot[2], 500 + index))
                            end
                            local pick = battle.choose(snap, bound, snap.world.mobs[1], true)
                            return tostring(pick and pick.key), pick ~= nil and #(pick.extra or {}) or -1
                        end
                        local scattered          = { { 3, 0 }, { 0, 5 }, { -5, -2 }, { 6, 4 }, { 2, -6 }, { -3, 6 } }
                        local clustered          = { { 3, 0 }, { 4, 0 }, { 3, 1 }, { 3, -1 }, { 2, 0 } }
                        local wide, wide_extra   = picked(scattered)
                        local close, close_extra = picked(clustered, { ["지폭지술"] = 100000 })
                        return wide == "지폭지술" and wide_extra == 5 and close == "삼매진화" and close_extra == 4,
                            string.format("scattered=%s/%d clustered=%s/%d", wide, wide_extra, close, close_extra)
                    end),
                    case("a mage spends no 헬파이어 on a 흑해골 a sliver of whose hp is left", function()
                        local function picked(ratio)
                            local snap, bound = state("mage99")
                            local mob         = surround(snap, "흑해골", 1)
                            mob.ratio         = ratio
                            local pick        = battle.choose(snap, bound, mob, true)
                            return pick ~= nil and pick.key or "nil"
                        end
                        local whole, sliver = picked(1), picked(0.02)
                        return whole == "헬파이어" and sliver ~= "헬파이어",
                            string.format("whole=%s sliver=%s", whole, sliver)
                    end),
                    case("a mage beside its poet thirsts for 헬파이어 as its delay runs out, more from a short bar than from half of one", function()
                        local thirst  = require("brain.policies.thirst")
                        local tree    = require("brain.tree")
                        local restore = require("brain.trees.restore")
                        local function thirsty(ratio, left)
                            local snap, bound = state("mage99")
                            snap.self.mp      = math.floor(snap.self.max_mp * ratio)
                            snap.buff_left    = left > 0 and { ["헬파이어"] = left } or {}
                            local names       = { snap.self.name }
                            for index, name in ipairs({ "warrior99", "poet99" }) do
                                local mate = state(name)
                                mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x,
                                    snap.world.y + index
                                table.insert(snap.party, party.profile(mate, bound, nil))
                                table.insert(names, mate.self.name)
                            end
                            snap.group, snap.leader = names, names[2]
                            table.insert(snap.world.mobs, mob_named("흑해골", snap.world.x + 3, snap.world.y, 101))
                            local found = thirst.charge(snap, bound)
                            local node  = tree.run(restore.thirst, snap, bound)
                            return found, node ~= nil and node.action.kind == ACTION.CAST
                        end
                        local ready, cast = thirsty(0.2, 0)
                        local soon        = thirsty(0.2, 300)
                        local later       = thirsty(0.2, 5000)
                        local half        = thirsty(0.5, 0)
                        local full        = thirsty(1, 0)
                        return ready ~= nil and ready > 0 and cast and soon < ready and later < soon and half ~= nil and half < ready and full == nil,
                            string.format("ready=%s soon=%s later=%s half=%s full=%s cast=%s", tostring(ready),
                                tostring(soon), tostring(later), tostring(half), tostring(full), tostring(cast))
                    end),
                    case("a poet at the door goes in once its vanguard holds the mobs on the landing, not into them", function()
                        local poet, bound = state("poet4")
                        poet.self.name    = "landing_poet"
                        poet.world.map    = 1489
                        poet.world.x      = 14
                        poet.world.y      = 19
                        local other       = state("rogue3")
                        other.self.name   = "landing_rogue"
                        local lead        = party.member(party.profile(other, bound, nil))
                        lead.world        = { map = 1554, x = 31, y = 1, mobs = {}, items = {} }
                        local arrival     = { map = 1554, x = 30, y = 1 }
                        local nest        = {
                            mob_named("흉노평민", 30, 2, 1), mob_named("흉노평민", 29, 2, 2), mob_named("흉노전사", 28, 2, 3),
                            mob_named("흉노전사", 31, 2, 4), mob_named("흉노평민", 27, 2, 5), mob_named("흉노전사", 30, 3, 6),
                            mob_named("흉노평민", 29, 3, 7), mob_named("흉노전사", 32, 3, 8),
                        }
                        lead.landing      = { map = 1554, mobs = nest }
                        local crowded     = party.crossable(poet, bound, lead, arrival)
                        lead.landing      = { map = 1554, mobs = {} }
                        local held        = party.crossable(poet, bound, lead, arrival)
                        lead.landing      = nil
                        local unknown     = party.crossable(poet, bound, lead, arrival)
                        local far         = { mob_named("흉노평민", 30, 14, 9) }
                        lead.landing      = { map = 1554, mobs = far }
                        local distant     = party.crossable(poet, bound, lead, arrival)
                        return crowded == false and held and unknown and distant,
                            string.format("crowded=%s held=%s unknown=%s distant=%s", tostring(crowded), tostring(held),
                                tostring(unknown), tostring(distant))
                    end),
                    case("a poet dry on a quiet floor charges before it walks on with its crew, not at a full bar nor where a blow after it would end it", function()
                        local first, sight = state("poet4")
                        local other        = state("warrior3")
                        local made         = ground.hold({ first, other }, sight, "졸본흑해골굴")
                        if made == nil then
                            return false, "premise: no plan for the ground"
                        end
                        local plan = {}
                        for key, entry in pairs(made) do
                            plan[key] = entry
                        end
                        local floor = plan.floors[1].map
                        local function picked(mp, beside)
                            local snap, bound                          = state("poet4")
                            local lead, seen                           = state("warrior3")
                            snap.world.map, snap.world.x, snap.world.y = floor, 10, 10
                            lead.world.map, lead.world.x, lead.world.y = floor, 11, 10
                            snap.self.mp                               = math.floor((snap.self.max_mp or 0) * mp)
                            snap.self.hp                               = beside and math.floor(snap.self.max_hp * 0.4) or snap.self.hp
                            snap.world.mobs                            = beside and { mob_named("흉노전사", 10, 11, 7001), mob_named("흉노전사", 9, 10, 7002), mob_named("흉노평민", 10,
                                9,
                                7003), mob_named("흉노평민", 9, 11, 7004) } or {}
                            snap.world.occupied                        = {}
                            snap.buffs                                 = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            snap.group                                      = { snap.self.name, lead.self.name }
                            snap.leader                                     = lead.self.name
                            lead.group, lead.leader                         = snap.group, lead.self.name
                            snap.party                                      = { party.profile(lead, seen,
                                { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { floor } } }) }
                            local plan_of, vanguard_of, named_of            = party.plan, party.vanguard,
                                party.vanguard_name
                            party.plan                                      = function()
                                return plan
                            end
                            party.vanguard_name                             = function()
                                return lead.self.name
                            end
                            party.vanguard                                  = function(view, facts)
                                return party.members(view)[1]
                            end
                            data.trace                                      = true
                            local ok, chosen                                = pcall(decide.choose, snap, bound, nil, nil)
                            data.trace                                      = false
                            party.plan, party.vanguard, party.vanguard_name = plan_of, vanguard_of, named_of
                            if ok == false then
                                return "error " .. tostring(chosen)
                            end
                            local rows = decide.offers[snap.self.name] or {}
                            return string.format("%s/%s path=%s", tostring(chosen and chosen.task),
                                tostring(chosen and chosen.kind), rows[1] ~= nil and rows[1].path or "")
                        end
                        local dry  = picked(0.01, false)
                        local full = picked(1, false)
                        local near = picked(0.01, true)
                        local function charged(seen)
                            return string.find(seen, "charge", 1, true) ~= nil or string.find(seen, "refill", 1, true) ~= nil
                        end
                        return
                            string.find(dry, "REST/", 1, true) ~= nil and charged(dry) and charged(full) == false and string.find(near, "recharge", 1, true) == nil and
                            string.find(near, "charge_thirst", 1, true) == nil and string.find(near, "refill", 1, true) == nil,
                            string.format("dry=%s full=%s near=%s", dry, full, near)
                    end),
                    case("a poet whose bar a heal emptied charges before it heals its dying warrior a little at a time", function()
                        local recovery     = require("brain.policies.recovery")
                        local thirst       = require("brain.policies.thirst")
                        local first, sight = state("poet4")
                        local other        = state("warrior3")
                        local made         = ground.hold({ first, other }, sight, "졸본흑해골굴")
                        local plan         = {}
                        for key, entry in pairs(made or {}) do
                            plan[key] = entry
                        end
                        local floor = plan.floors[1].map
                        local out = {}
                        for _, dry_crew in ipairs({ true }) do
                            local snap, bound = state("poet4")
                            snap.self.name = "dry_poet"
                            snap.world.map, snap.world.x, snap.world.y = floor, 10, 10
                            snap.self.mp = 5000
                            snap.buffs = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            local lead, seen                           = state("warrior3")
                            lead.self.name                             = "dry_warrior"
                            lead.world.map, lead.world.x, lead.world.y = floor, 13, 10
                            lead.self.hp                               = math.floor(lead.self.max_hp * 0.3)
                            lead.buffs                                 = { "보호", "무장" }
                            lead.buff_left                             = { ["보호"] = 170000, ["무장"] = 170000 }
                            local mate                                 = state("poet4b")
                            mate.self.name                             = "dry_mate"
                            mate.world.map, mate.world.x, mate.world.y = floor, 10, 12
                            mate.self.mp                               = dry_crew and 3000 or mate.self.max_mp
                            mate.buffs                                 = { "보호", "무장" }
                            mate.buff_left                             = { ["보호"] = 170000, ["무장"] = 170000 }
                            snap.world.mobs                            = {
                                mob_named("흉노전사", 14, 10, 8001), mob_named("흉노전사", 13, 11, 8002),
                                mob_named("흉노평민", 15, 12, 8003), mob_named("흉노평민", 16, 9, 8004),
                                mob_named("흉노전사", 8, 14, 8005), mob_named("흉노평민", 6, 10, 8006),
                            }
                            snap.world.occupied                        = {}
                            snap.group                                 = { snap.self.name, lead.self.name, mate.self
                                .name }
                            snap.leader                                = lead.self.name
                            snap.party                                 = { party.profile(lead, seen, nil), party.profile(mate, seen, nil) }
                            bound.ally                                 = function(name)
                                for _, member in ipairs({ lead, mate }) do
                                    if member.self.name == name then
                                        return {
                                            oid = name == lead.self.name and 9101 or 9102,
                                            x = member.world.x,
                                            y = member.world.y
                                        }
                                    end
                                end
                                return nil
                            end
                            local plan_of                              = party.plan
                            party.plan                                 = function() return plan end
                            local exposed                              = recovery.exposed(snap, bound)
                            local quench                               = thirst.charge(snap, bound)
                            local refill                               = thirst.refill(snap, bound)
                            local free                                 = recovery.free(snap)
                            data.trace                                 = true
                            local ok, chosen                           = pcall(decide.choose, snap, bound, nil, nil)
                            data.trace                                 = false
                            party.plan                                 = plan_of
                            local rows                                 = decide.offers[snap.self.name] or {}
                            table.insert(out,
                                string.format("dry_crew=%s exposed=%s thirst=%s refill=%s free=%s chosen=%s path=%s",
                                    tostring(dry_crew),
                                    tostring(exposed), tostring(quench), tostring(refill), tostring(free),
                                    ok and tostring(chosen and chosen.task) or ("error " .. tostring(chosen)),
                                    rows[1] ~= nil and rows[1].path or ""))
                        end
                        return
                            (string.find(out[1], "chosen=REST", 1, true) ~= nil or string.find(out[1], "chosen=GUARD", 1, true) ~= nil) and
                            (string.find(out[1], "charge", 1, true) ~= nil or string.find(out[1], "refill", 1, true) ~= nil),
                            table.concat(out, " || ")
                    end),
                    case("a poet with its bar emptied steps off the 흉노 beside it before it heals or charges", function()
                        local recovery     = require("brain.policies.recovery")
                        local first, sight = state("poet4")
                        local other        = state("warrior3")
                        local made         = ground.hold({ first, other }, sight, "흉노족4-")
                        local plan         = {}
                        for key, entry in pairs(made or {}) do
                            plan[key] = entry
                        end
                        local spots = {
                            { "흉노전사", 23, 26, 1.0 }, { "흉노평민", 24, 23, 1.0 }, { "흉노평민", 21, 25, 0.17 },
                            { "흉노전사", 26, 22, 1.0 }, { "흉노평민", 23, 25, 1.0 }, { "흉노전사", 22, 26, 0.57 },
                            { "흉노평민", 24, 25, 1.0 }, { "흉노평민", 22, 27, 1.0 }, { "흉노전사", 23, 27, 1.0 },
                            { "흉노전사", 22, 28, 1.0 }, { "흉노평민", 22, 30, 1.0 }, { "흉노평민", 27, 25, 1.0 },
                        }
                        local function scene(mp_ratio)
                            local function placed(profile_name, name, x, y, hp, max_hp, mp, max_mp)
                                local snap, bound = state(profile_name)
                                snap.self.name = name
                                snap.world.map, snap.world.x, snap.world.y = 1554, x, y
                                snap.self.max_hp, snap.self.hp = max_hp, hp
                                snap.self.max_mp, snap.self.mp = max_mp, mp
                                snap.world.mobs = {}
                                for index, spot in ipairs(spots) do
                                    local mob = mob_named(spot[1], spot[2], spot[3], 8100 + index)
                                    mob.ratio = spot[4]
                                    table.insert(snap.world.mobs, mob)
                                end
                                snap.world.occupied = {}
                                snap.buffs = {}
                                for _, learned in ipairs(snap.spells) do
                                    local spell = spells.spells[learned.name]
                                    if spell ~= nil and spell.role == "BUFF" then
                                        table.insert(snap.buffs, learned.name)
                                    end
                                end
                                return snap, bound
                            end
                            local snap, bound = placed("poet4", "k_self", 23, 23, 571491, 752400,
                                math.floor(1172808 * mp_ratio), 1172808)
                            local crew = {
                                { placed("poet4b", "k_p24", 24, 24, 235035, 752400, 1172808, 1172808) },
                                { placed("poet4b", "k_p2223", 22, 23, 752400, 752400, 17790, 1172808) },
                                { placed("poet4", "k_p2221", 22, 21, 752400, 752400, 8382, 1172808) },
                                { placed("poet4b", "k_p2222", 22, 22, 752400, 752400, 9372, 1172808) },
                                { placed("rogue3", "k_rogue", 22, 25, 469042, 1640808, 952, 4856) },
                                { placed("warrior3", "k_warrior", 24, 26, 1344000, 1400000, 1500, 1516) },
                            }
                            local names = { snap.self.name }
                            for _, entry in ipairs(crew) do
                                table.insert(names, entry[1].self.name)
                            end
                            local profiles = {}
                            for _, entry in ipairs(crew) do
                                entry[1].group, entry[1].leader = names, "k_rogue"
                                table.insert(profiles, party.profile(entry[1], entry[2], nil))
                            end
                            snap.group, snap.leader, snap.party = names, "k_rogue", profiles
                            bound.ally = function(name)
                                for index, entry in ipairs(crew) do
                                    if entry[1].self.name == name then
                                        return { oid = 9300 + index, x = entry[1].world.x, y = entry[1].world.y }
                                    end
                                end
                                return nil
                            end
                            return snap, bound
                        end
                        local plan_of = party.plan
                        party.plan = function() return plan end
                        local dry, dry_bound = scene(0.014)
                        local exposed = recovery.exposed(dry, dry_bound)
                        local ok, chosen = pcall(decide.choose, dry, dry_bound, nil, nil)
                        party.plan = plan_of
                        local dest = ok and chosen ~= nil and chosen.dest or nil
                        local beside = false
                        for _, mob in ipairs(dry.world.mobs) do
                            beside = beside or (dest ~= nil and math.abs(mob.x - dest.x) + math.abs(mob.y - dest.y) == 1)
                        end
                        local detail = string.format("exposed=%s chosen=%s kind=%s dest=%s", tostring(exposed),
                            ok and tostring(chosen and chosen.task) or ("error " .. tostring(chosen)),
                            tostring(ok and chosen and chosen.kind),
                            dest ~= nil and string.format("%s,%s", tostring(dest.x), tostring(dest.y)) or "-")
                        return ok and chosen ~= nil and chosen.task == "FIELD" and chosen.kind == ACTION.MOVE and dest ~= nil and beside == false, detail
                    end),
                    case("a poet with a full bar beside a 흉노 heals where it stands", function()
                        local first, sight = state("poet4")
                        local other        = state("warrior3")
                        local made         = ground.hold({ first, other }, sight, "흉노족4-")
                        local plan         = {}
                        for key, entry in pairs(made or {}) do
                            plan[key] = entry
                        end
                        local snap, bound = state("poet4")
                        snap.self.name = "f_self"
                        snap.world.map, snap.world.x, snap.world.y = 1554, 23, 23
                        snap.self.max_hp, snap.self.hp = 752400, 571491
                        snap.self.max_mp, snap.self.mp = 1172808, 1172808
                        snap.world.mobs = { mob_named("흉노평민", 24, 23, 8201) }
                        snap.world.occupied = {}
                        snap.buffs = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell ~= nil and spell.role == "BUFF" then
                                table.insert(snap.buffs, learned.name)
                            end
                        end
                        local lead, seen = state("warrior3")
                        lead.self.name = "f_warrior"
                        lead.world.map, lead.world.x, lead.world.y = 1554, 25, 23
                        lead.self.hp = math.floor(lead.self.max_hp * 0.5)
                        lead.world.mobs = snap.world.mobs
                        snap.group, snap.leader = { snap.self.name, lead.self.name }, lead.self.name
                        lead.group, lead.leader = snap.group, lead.self.name
                        snap.party = { party.profile(lead, seen, nil) }
                        bound.ally = function(name)
                            if name == lead.self.name then
                                return { oid = 9401, x = lead.world.x, y = lead.world.y }
                            end
                            return nil
                        end
                        local plan_of = party.plan
                        party.plan = function() return plan end
                        local ok, chosen = pcall(decide.choose, snap, bound, nil, nil)
                        party.plan = plan_of
                        local detail = string.format("chosen=%s kind=%s",
                            ok and tostring(chosen and chosen.task) or ("error " .. tostring(chosen)),
                            tostring(ok and chosen and chosen.kind))
                        return ok and chosen ~= nil and chosen.task ~= "FIELD", detail
                    end),
                    case("a poet behind its 검황 heals the 검황 at a third of its hp, not itself at less than half of its own", function()
                        local recovery     = require("brain.policies.recovery")
                        local combat       = require("brain.policies.combat")
                        local first, sight = state("poet4")
                        local other        = state("warrior3")
                        local made         = ground.hold({ first, other }, sight, "흉노족5-")
                        local plan         = {}
                        for key, entry in pairs(made or {}) do
                            plan[key] = entry
                        end
                        local spots = { { "흉노전사", 32, 4, 0.96 }, { "흉노전사", 35, 5, 0.75 }, { "흉노전사", 33, 11, 1.0 }, { "흉노전사", 34, 5, 0.48 }, { "흉노평민", 31, 4, 0.38 }, { "흉노평민", 33, 6, 1.0 } }
                        local function placed(profile_name, name, x, y, hp, max_hp, mp, max_mp)
                            local snap, bound = state(profile_name)
                            snap.self.name = name
                            snap.world.map, snap.world.x, snap.world.y = 1575, x, y
                            snap.self.max_hp, snap.self.hp = max_hp, hp
                            snap.self.max_mp, snap.self.mp = max_mp, mp
                            snap.world.mobs = {}
                            for index, spot in ipairs(spots) do
                                local mob = mob_named(spot[1], spot[2], spot[3], 8100 + index)
                                mob.ratio = spot[4]
                                table.insert(snap.world.mobs, mob)
                            end
                            snap.world.occupied = {}
                            snap.buffs = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            return snap, bound
                        end
                        local out = {}
                        for _, mode in ipairs({ "now" }) do
                            local snap, bound = placed("poet4b", "t_m2", 32, 2, 333145, 752400, 1072768, 1172808)
                            local mate, mate_bound = placed("poet4", "t_m1", 35, 2, 717505, 752400, 336284, 1172808)
                            local lead, lead_bound = placed("warrior3", "t_lead", 33, 5, 520497, 1640808, 3166, 3916)
                            local names = { lead.self.name, snap.self.name, mate.self.name }
                            for _, member in ipairs({ mate, lead }) do
                                member.group, member.leader = names, lead.self.name
                            end
                            snap.group, snap.leader = names, lead.self.name
                            snap.party = { party.profile(lead, lead_bound, nil), party.profile(mate, mate_bound, nil) }
                            bound.ally = function(name)
                                if name == lead.self.name then
                                    return { oid = 9601, x = 33, y = 5, percent = 31 }
                                end
                                return name == mate.self.name and { oid = 9602, x = 35, y = 2, percent = 95 } or nil
                            end
                            local plan_of = party.plan
                            party.plan = function() return plan end
                            data.trace = true
                            local ok, chosen = pcall(decide.choose, snap, bound, nil, nil)
                            data.trace = false
                            local rows = decide.offers[snap.self.name] or {}
                            table.insert(out,
                                string.format("%s rates=%.0f regained=%.0f chosen=%s kind=%s path=%s", mode,
                                    recovery.rates(snap).hp, party.regained(snap, bound),
                                    ok and tostring(chosen and chosen.task) or ("error " .. tostring(chosen)),
                                    tostring(ok and chosen and chosen.kind),
                                    rows[1] ~= nil and rows[1].path or ""))
                            party.plan = plan_of
                        end
                        local detail = table.concat(out, " || ")
                        return string.find(detail, "sustain>tend", 1, true) ~= nil and string.find(detail, "cure_first", 1, true) == nil, detail
                    end),
                    case("a mage thirsts for 지폭지술 the more the emptier its bar, the mobs' blows about it or not", function()
                        local thirst = require("brain.policies.thirst")
                        local function thirsty(ratio, scale)
                            local snap, bound = state("mage3")
                            snap.self.mp      = math.floor(snap.self.max_mp * ratio)
                            snap.self.max_hp  = snap.self.max_hp * scale
                            snap.self.hp      = snap.self.max_hp
                            snap.buff_left    = { ["삼매진화"] = 60000, ["헬파이어"] = 7000 }
                            for index, spot in ipairs({ { 3, 0 }, { 0, 5 }, { -5, -2 }, { 6, 4 }, { 2, -6 }, { -3, 6 } }) do
                                table.insert(snap.world.mobs,
                                    mob_named("흉노전사", snap.world.x + spot[1], snap.world.y + spot[2], 500 + index))
                            end
                            return thirst.charge(snap, bound) or 0
                        end
                        local bare        = thirsty(0.2, 1)
                        local fifth, half = thirsty(0.2, 2), thirsty(0.5, 2)
                        return bare > 0 and fifth > 0 and fifth > half,
                            string.format("bare=%.0f fifth=%.0f half=%.0f", bare, fifth, half)
                    end),
                    case("a poet charges for 백호의희원 when its striker lacks most, struck or not, and not for a sliver", function()
                        local thirst = require("brain.policies.thirst")
                        local function thirsty(lack, beset)
                            local snap, bound                          = state("poet3")
                            local mate                                 = state("warrior3")
                            local other                                = state("poet3")
                            snap.self.mp                               = math.floor(snap.self.max_mp * 0.05)
                            snap.buff_left                             = { ["백호의희원"] = 300, ["백호의희원'첨"] = 40000 }
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 6
                            mate.world.map, mate.world.x, mate.world.y = 5375, 9, 4
                            other.self.name                            = other.self.name .. "b"
                            other.world.map, other.world.x             = 5375, 10
                            other.world.y                              = 6
                            mate.self.hp                               = math.floor(mate.self.max_hp * (1 - lack))
                            snap.world.mobs                            = beset and {
                                mob_named("흉노전사", 10, 4, 501),
                                mob_named("흉노전사", 8, 4, 502),
                                mob_named("흉노전사", 9, 3, 503),
                            } or { mob_named("흉노전사", 13, 4, 501) }
                            mate.world.mobs                            = snap.world.mobs
                            snap.party                                 = { party.profile(mate, bound, nil),
                                party.profile(other, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.party[1].battle                       = { oid = 501, map = 5375 }
                            snap.group                                 = { mate.self.name, snap.self.name, other.self
                                .name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(name)
                                if name == mate.self.name then
                                    return { oid = 9001, x = 9, y = 4, percent = math.floor(100 * (1 - lack)) }
                                end
                                return name == other.self.name and { oid = 9002, x = 10, y = 6, percent = 100 } or nil
                            end
                            return thirst.charge(snap, bound) or 0
                        end
                        local sudden, sliver, beset = thirsty(0.6, false), thirsty(0.1, false), thirsty(0.6, true)
                        return sudden > 0 and sliver <= 0 and beset > 0,
                            string.format("sudden=%.0f sliver=%.0f beset=%.0f", sudden, sliver, beset)
                    end),
                    case("a poet keeps 백호의희원 off a striker under blows that lacks a sliver of it, not one that lacks nearly all of it", function()
                        local aid = require("brain.tasks.aid")
                        local function healed(lack)
                            local snap, bound                          = state("poet3")
                            local mate                                 = state("warrior3")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 6
                            mate.world.map, mate.world.x, mate.world.y = 5375, 9, 4
                            mate.self.hp                               = math.floor(mate.self.max_hp * (1 - lack))
                            snap.world.mobs                            = {
                                mob_named("흉노전사", 10, 4, 501),
                                mob_named("흉노전사", 8, 4, 502),
                                mob_named("흉노전사", 9, 3, 503),
                            }
                            mate.world.mobs                            = snap.world.mobs
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.party[1].battle                       = { oid = 501, map = 5375 }
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9001, x = 9, y = 4, percent = math.floor(100 * (1 - lack)) } or nil
                            end
                            local found                                = aid.offer("heal")(snap, bound)
                            return tostring(found and found.key)
                        end
                        local sliver, most = healed(0.1), healed(0.9)
                        return sliver ~= "백호의희원" and most == "백호의희원",
                            string.format("sliver=%s most=%s", sliver, most)
                    end),
                    case("a 진선 between fights heals its 검황 at 70% of its bar before itself at 60% and before the other 진선 at 48% that lacks only the hp of its 공력증강", function()
                        local aid      = require("brain.tasks.aid")
                        local _, bound = state("poet4")
                        local ox, oy   = open_ground(bound, 1575)
                        local names    = { "warrior4", "poet4", "poet4b" }
                        local spots    = { { 3, 0, 0.7, 1 }, { 1, 0, 0.6, 1 }, { 1, 1, 0.48, 0 } }
                        local allies   = {}
                        local group    = {}
                        local function placed(index, posted)
                            local snap                                 = state(names[index])
                            local spot                                 = spots[index]
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox + spot[1], oy + spot[2]
                            snap.self.hp                               = math.floor(snap.self.max_hp * spot[3])
                            snap.self.mp                               = math.floor(snap.self.max_mp * spot[4])
                            snap.world.mobs                            = {}
                            snap.group, snap.leader                    = group, group[1]
                            snap.party                                 = {}
                            for other, profile in ipairs(posted) do
                                if other ~= index then
                                    table.insert(snap.party, profile)
                                end
                            end
                            return snap
                        end
                        for index, name in ipairs(names) do
                            local snap             = state(name)
                            group[index]           = snap.self.name
                            allies[snap.self.name] = {
                                oid = 9000 + index,
                                x = ox + spots[index][1],
                                y = oy + spots[index][2],
                                percent = math.floor(100 * spots[index][3]),
                            }
                        end
                        bound.ally   = function(name)
                            return allies[name]
                        end
                        local posted = {}
                        for _ = 1, 2 do
                            local next = {}
                            for index in ipairs(names) do
                                next[index] = party.profile(placed(index, posted), bound, nil)
                            end
                            posted = next
                        end
                        local found = aid.offer("heal")(placed(2, posted), bound)
                        return found ~= nil and found.oid == 9001,
                            string.format("key=%s oid=%s value=%s", tostring(found and found.key),
                                tostring(found and found.oid),
                                tostring(found and found.value))
                    end),
                    case("a 진선 behind its 검성 on 흉노족5-2 keeps no hp for the crowd and heals the 검성 at a tenth of its bar before itself at 31%, while a striker paying its strike with hp keeps its bar for the crowd behind the vanguard", function()
                        local aid          = require("brain.tasks.aid")
                        local rest         = require("brain.tasks.rest")
                        local first, sight = state("warrior4")
                        local made         = ground.hold({ first, (state("poet4")), (state("poet4b")) }, sight, "흉노족5-")
                        local plan         = {}
                        for key, entry in pairs(made or {}) do
                            plan[key] = entry
                        end
                        plan.peak  = 1347475
                        local oids = { 8201, 8202, 8203 }
                        local function scene(spots, fought)
                            local allies = {}
                            local group  = {}
                            for index, spot in ipairs(spots) do
                                group[index]         = "t_" .. spot[1]
                                allies[group[index]] = {
                                    oid = 9100 + index,
                                    x = spot[2],
                                    y = spot[3],
                                    percent = math.floor(100 * spot[4] / spot[5]),
                                }
                            end
                            local function placed(index, posted)
                                local spot                                 = spots[index]
                                local snap, bound                          = state(spot[1])
                                snap.self.name                             = group[index]
                                snap.world.map, snap.world.x, snap.world.y = 1576, spot[2], spot[3]
                                snap.self.hp, snap.self.max_hp             = spot[4], spot[5]
                                snap.self.mp, snap.self.max_mp             = spot[6], spot[7]
                                snap.world.mobs                            = fought and {
                                    mob_named("흉노전사", 28, 34, oids[1]),
                                    mob_named("흉노전사", 27, 34, oids[2]),
                                    mob_named("흉노전사", 26, 36, oids[3]),
                                } or {}
                                snap.world.occupied                        = {}
                                snap.buff_left                             = { ["백호의희원"] = 300000, ["백호의희원'첨"] = 300000 }
                                if fought and index == 1 then
                                    snap.record.memory.dealt = {}
                                    for _, oid in ipairs(oids) do
                                        snap.record.memory.dealt[tostring(oid)] = {
                                            damage = 3000000,
                                            map = 1576,
                                            at = snap.now,
                                            since = snap.now - 10000
                                        }
                                    end
                                end
                                snap.group, snap.leader = group, group[1]
                                bound.ally              = function(name)
                                    return allies[name]
                                end
                                snap.party              = {}
                                for other, profile in ipairs(posted) do
                                    if other ~= index then
                                        table.insert(snap.party, profile)
                                    end
                                end
                                return { snap = snap, bound = bound }
                            end
                            local posted = {}
                            for _ = 1, 2 do
                                local next = {}
                                for index in ipairs(spots) do
                                    local entry = placed(index, posted)
                                    next[index] = party.profile(entry.snap, entry.bound, nil)
                                end
                                posted = next
                            end
                            local crew = {}
                            for index in ipairs(spots) do
                                crew[index] = placed(index, posted)
                            end
                            return crew
                        end
                        local plan_of            = party.plan
                        party.plan               = function() return plan end
                        local ok, detail, passed = pcall(function()
                            local crew    = scene({
                                { "warrior4", 30, 34, 168415, 1640808, 3166, 3916 },
                                { "poet4", 33, 34, 235039, 752400, 1122808, 1172808 },
                                { "poet4b", 38, 34, 673196, 752400, 952048, 1172808 },
                            }, true)
                            local hurt    = aid.offer("heal")(crew[2].snap, crew[2].bound)
                            local whole   = aid.offer("heal")(crew[3].snap, crew[3].bound)
                            local striker = scene({
                                { "rogue3", 31, 35, 1400000, 1400000, 2456, 2456 },
                                { "warrior4", 30, 34, 1640808, 1640808, 3916, 3916 },
                                { "poet4", 33, 34, 235039, 752400, 1122808, 1172808 },
                            }, false)
                            local lines   = {}
                            for _, entry in ipairs(crew) do
                                table.insert(lines,
                                    string.format("%s=%.0f", entry.snap.self.name, rest.safe(entry.snap, entry.bound)))
                            end
                            for _, entry in ipairs(striker) do
                                table.insert(lines,
                                    string.format("%s=%.0f", entry.snap.self.name, rest.safe(entry.snap, entry.bound)))
                            end
                            local behind, poet = striker[1], striker[3]
                            local front        = party.vanguard_name(behind.snap, behind.bound)
                            return string.format("peak=%.0f hurt=%s:%s whole=%s:%s front=%s lines=%s", plan.peak or -1,
                                    tostring(hurt and hurt.key), tostring(hurt and hurt.oid),
                                    tostring(whole and whole.key),
                                    tostring(whole and whole.oid), tostring(front), table.concat(lines, " ")),
                                hurt ~= nil and hurt.oid == 9101 and whole ~= nil and whole.oid == 9101 and front ~= behind.snap.self.name and
                                rest.safe(behind.snap, behind.bound) >= behind.snap.self.max_hp and rest.safe(poet.snap, poet.bound) < poet.snap.self.max_hp
                        end)
                        party.plan               = plan_of
                        if ok == false then
                            return false, tostring(detail)
                        end
                        return passed, detail
                    end),
                    case("a crew hunts by the plan it had before one of it fell while that one lies fallen or stands without its gear, and plans anew for the same loss once nothing of a death is left", function()
                        local value = require("brain.policies.value")
                        local function crew(stripped, fallen)
                            local lead, bound              = state("warrior4")
                            local mate                     = state("poet4")
                            lead.self.name, mate.self.name = "t_hold_w", "t_hold_p"
                            for _, snap in ipairs({ lead, mate }) do
                                snap.world.map, snap.world.x, snap.world.y = 1575, 20, 20
                                snap.group, snap.leader                    = { "t_hold_w", "t_hold_p" }, "t_hold_w"
                                snap.record.memory.ground                  = "흉노족5-"
                            end
                            if stripped then
                                for _, slot in ipairs(lead.gear or {}) do
                                    slot.names = {}
                                end
                                lead.self.max_hp, lead.self.hp = 20251, 20251
                            end
                            if fallen then
                                lead.record.death = { map = 1575, x = 20, y = 20, age = 5, left = 1000, money = 0, items = {} }
                            end
                            lead.party = { party.profile(mate, bound, nil) }
                            local plan = party.plan(lead, bound)
                            return plan ~= nil and plan.rate or -1, value.baseline(lead, bound).value
                        end
                        local whole      = crew(false, false)
                        local held, hour = crew(true, true)
                        local anew       = crew(true, false)
                        return whole > 0 and held == whole and hour > 0 and anew ~= whole,
                            string.format("whole=%.0f held=%.0f hour=%.0f anew=%.0f", whole, held, hour, anew)
                    end),
                    case("a 진선 walks to heal its 검황 out of its sight posted twelve steps away, not one posted five steps away that a walk would reach at once", function()
                        local aid      = require("brain.tasks.aid")
                        local _, bound = state("poet4")
                        local ox, oy   = open_ground(bound, 1575)
                        local function offered(apart)
                            local names = { "warrior4", "poet4" }
                            local spots = { { apart, 0.87 }, { 0, 1 } }
                            local group = {}
                            for index, name in ipairs(names) do
                                group[index] = state(name).self.name
                            end
                            local function placed(index, posted)
                                local snap                                 = state(names[index])
                                snap.world.map, snap.world.x, snap.world.y = 1575, ox + spots[index][1], oy
                                snap.self.hp                               = math.floor(snap.self.max_hp * spots[index][2])
                                snap.world.mobs                            = {}
                                snap.group, snap.leader                    = group, group[1]
                                snap.party                                 = {}
                                for other, profile in ipairs(posted) do
                                    if other ~= index then
                                        table.insert(snap.party, profile)
                                    end
                                end
                                return snap
                            end
                            bound.ally   = function()
                                return nil
                            end
                            local posted = {}
                            for _ = 1, 2 do
                                local next = {}
                                for index in ipairs(names) do
                                    next[index] = party.profile(placed(index, posted), bound, nil)
                                end
                                posted = next
                            end
                            local found = aid.offer("heal")(placed(2, posted), bound)
                            return found ~= nil and found.kind == ACTION.MOVE and found.dest ~= nil and found.dest.x == ox + apart
                        end
                        local near, far = offered(5), offered(12)
                        return near == false and far == true,
                            string.format("near=%s far=%s", tostring(near), tostring(far))
                    end),
                    case("a 검성 leading two 진선 on 흉노족5-3 with no mob in sight walks for the exit before its upkeep, and with a 흉노 in sight does its upkeep first", function()
                        local names = { "warrior4", "poet4", "poet4b" }
                        local spots = { { 32, 34, 1 }, { 34, 34, 100 }, { 33, 33, 1 } }
                        local function decided(mobs)
                            local group  = {}
                            local allies = {}
                            for index, name in ipairs(names) do
                                group[index] = state(name).self.name
                                allies[group[index]] = { oid = 9000 + index, x = spots[index][1], y = spots[index][2] }
                            end
                            local function placed(index, posted)
                                local snap                                 = state(names[index])
                                local spot                                 = spots[index]
                                snap.world.map, snap.world.x, snap.world.y = 1576, spot[1], spot[2]
                                snap.self.hp                               = spot[3] > 1 and spot[3] or math.floor(snap.self.max_hp * spot[3])
                                snap.world.mobs                            = mobs
                                snap.group, snap.leader                    = group, group[1]
                                snap.record.memory.ground                  = "흉노족5-"
                                snap.record.memory.commit                  = "흉노족5-"
                                snap.party                                 = {}
                                for other, profile in ipairs(posted) do
                                    if other ~= index then
                                        table.insert(snap.party, profile)
                                    end
                                end
                                local bound = facts.bind(select(2, shared()), snap)
                                bound.ally  = function(name)
                                    return allies[name]
                                end
                                return snap, bound
                            end
                            local posted = {}
                            for _ = 1, 2 do
                                local next = {}
                                for index in ipairs(names) do
                                    next[index] = party.profile(placed(index, posted))
                                end
                                posted = next
                            end
                            local lead, bound   = placed(1, posted)
                            local found, walked = require("brain.tree").run(require("brain.trees.main"), lead, bound)
                            local action        = found ~= nil and found.action or {}
                            return table.concat(walked or {}, ">"), action.leg ~= nil and action.leg.map or nil,
                                action.dest ~= nil and string.format("%s:%s,%s", tostring(action.dest.map), tostring(action.dest.x),
                                    tostring(action.dest.y)) or ""
                        end
                        local clear, leg, dest = decided({})
                        local sighted          = decided({ mob_named("흉노평민", 26, 34, 501) })
                        spots[1][3]            = 0.23
                        local low              = decided({})
                        return
                            string.find(clear, "floor_done>hunt>on_ground>next_floor", 1, true) ~= nil and leg == 1577 and string.find(sighted, "floor_done", 1, true) == nil and
                            string.find(sighted, "upkeep", 1, true) ~= nil and string.find(low, "floor_done>hunt>on_ground>next_floor", 1, true) ~= nil,
                            string.format("clear=%s leg=%s dest=%s sighted=%s low=%s", clear, tostring(leg), dest,
                                sighted, low)
                    end),
                    case("a 검성 leading on 흉노족5-3 with no mob in sight walks toward the exit in the cooldown of a cast, so a heal on the way does not hold it", function()
                        local names = { "warrior4", "poet4", "poet4b" }
                        local spots = { { 32, 34, 0.2 }, { 34, 34, 1 }, { 33, 33, 1 } }
                        local group, allies = {}, {}
                        for index, name in ipairs(names) do
                            group[index] = state(name).self.name
                            allies[group[index]] = { oid = 9000 + index, x = spots[index][1], y = spots[index][2] }
                        end
                        local function placed(index, posted)
                            local snap                                 = state(names[index])
                            local spot                                 = spots[index]
                            snap.world.map, snap.world.x, snap.world.y = 1576, spot[1], spot[2]
                            snap.self.hp                               = math.floor(snap.self.max_hp * spot[3])
                            snap.world.mobs                            = {}
                            snap.group, snap.leader                    = group, group[1]
                            snap.record.memory.ground                  = "흉노족5-"
                            snap.record.memory.commit                  = "흉노족5-"
                            snap.party                                 = {}
                            for other, profile in ipairs(posted) do
                                if other ~= index then
                                    table.insert(snap.party, profile)
                                end
                            end
                            local bound = facts.bind(select(2, shared()), snap)
                            bound.ally  = function(name)
                                return allies[name]
                            end
                            return snap, bound
                        end
                        local posted = {}
                        for _ = 1, 2 do
                            local next = {}
                            for index in ipairs(names) do
                                next[index] = party.profile(placed(index, posted))
                            end
                            posted = next
                        end
                        local lead, bound   = placed(1, posted)
                        lead.gap            = { span = 1000, casting = true }
                        local found, walked = require("brain.tree").run(require("brain.trees.gap"), lead, bound)
                        lead.gap            = nil
                        local action        = found ~= nil and found.action or {}
                        local path          = table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via)
                        return action.kind == ACTION.MOVE and string.find(path, "onward", 1, true) ~= nil and action.dest ~= nil and (action.dest.steps or 0) > 0,
                            string.format("path=%s kind=%s steps=%s", path, tostring(action.kind),
                                tostring(action.dest and action.dest.steps))
                    end),
                    case("a 진선 at 100 hp with no mana, food or 공력증강 on 흉노족5-2 walks to no shrine beside its crew, and does hunting alone", function()
                        local function decided(crewed)
                            local snap, bound                          = state("poet4b")
                            local p1                                   = state("poet4")
                            local w                                    = state("warrior4")
                            snap.world.map, snap.world.x, snap.world.y = 1575, 21, 22
                            p1.world.map, p1.world.x, p1.world.y       = 1575, 19, 21
                            w.world.map, w.world.x, w.world.y          = 1575, 21, 23
                            snap.self.hp, snap.self.mp                 = 100, 0
                            snap.bag.items, snap.bag.used              = {}, 0
                            local learned                              = {}
                            for _, spell in ipairs(snap.spells or {}) do
                                if spell.name ~= "공력증강" then
                                    table.insert(learned, spell)
                                end
                            end
                            snap.spells = learned
                            snap.world.mobs = {}
                            if crewed then
                                local spots = { { "흉노전사", 22, 25 }, { "흉노평민", 24, 24 }, { "흉노전사", 23, 24 }, { "흉노평민", 22, 26 }, { "흉노평민", 21, 26 }, { "흉노평민", 21, 27 }, { "흉노전사", 26, 21 } }
                                for index, spot in ipairs(spots) do
                                    table.insert(snap.world.mobs, mob_named(spot[1], spot[2], spot[3], 960 + index))
                                end
                            end
                            snap.record.memory.ground, snap.record.memory.commit = "흉노족5-", "흉노족5-"
                            if crewed then
                                snap.group, snap.leader = { w.self.name, p1.self.name, snap.self.name }, w.self.name
                                p1.group, p1.leader, w.group, w.leader = snap.group, snap.leader, snap.group, snap
                                    .leader
                                for _, each in ipairs({ p1, w }) do
                                    each.record.memory.ground, each.record.memory.commit = "흉노족5-", "흉노족5-"
                                end
                                snap.party = { party.profile(w, bound, nil), party.profile(p1, bound, nil) }
                            end
                            local found, walked = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            local last, through = require("brain.tree").run(require("brain.trees.restore").recuperate,
                                snap, bound)
                            return table.concat(walked or {}, ">") ..
                                ">" .. tostring(found and found.via) .. " | last=" .. table.concat(through or {}, ">") .. ">" .. tostring(last and last.via)
                        end
                        local crewed, alone = decided(true), decided(false)
                        return string.find(crewed, "to_shrine", 1, true) == nil and string.find(alone, "to_shrine", 1, true) ~= nil,
                            string.format("crewed=%s alone=%s", crewed, alone)
                    end),
                    case("a 진선 counts its own heal as help though its crew beside it heals more, as a healer is healed by the others only in danger, and a 검성 beside the same crew does not", function()
                        local rest = require("brain.tasks.rest")
                        local function helps(name, mana)
                            local snap, bound                          = state(name)
                            local p1                                   = state("poet4")
                            local p2                                   = state("poet4b")
                            p1.self.name, p2.self.name                 = "mate1", "mate2"
                            snap.world.map, snap.world.x, snap.world.y = 1575, 21, 22
                            p1.world.map, p1.world.x, p1.world.y       = 1575, 20, 22
                            p2.world.map, p2.world.x, p2.world.y       = 1575, 22, 22
                            snap.self.hp                               = math.floor(snap.self.max_hp * 0.3)
                            snap.self.mp                               = mana or snap.self.mp
                            snap.world.mobs                            = {}
                            snap.group, snap.leader                    = { snap.self.name, p1.self.name, p2.self.name },
                                snap.self.name
                            p1.group, p1.leader, p2.group, p2.leader   = snap.group, snap.leader, snap.group, snap
                                .leader
                            snap.party                                 = { party.profile(p1, bound, nil), party.profile(p2, bound, nil) }
                            local crew                                 = require("brain.policies.escort").present(snap,
                                bound)
                            local cure                                 = require("brain.policies.recovery").mending(snap,
                                snap.self.max_hp - snap.self.hp)
                            return rest.cure_helps(snap, bound), cure and cure.hp or 0,
                                crew and crew.heal * require("brain.policies.combat").cast(snap) / 1000 or 0
                        end
                        local low = 1
                        for mana = 200, 200000, 200 do
                            local snap = state("poet4b")
                            snap.self.mp = mana
                            local cure = require("brain.policies.recovery").mending(snap, snap.self.max_hp)
                            if cure ~= nil and cure.hp > 0 then
                                low = mana
                                break
                            end
                        end
                        local poet, poet_cure, poet_crew = helps("poet4b", low)
                        local warrior, warrior_cure, warrior_crew = helps("warrior4")
                        return poet == true and poet_cure < poet_crew and warrior == false,
                            string.format("poet=%s cure=%.0f crew=%.0f mana=%d | warrior=%s cure=%.0f crew=%.0f",
                                tostring(poet), poet_cure, poet_crew, low,
                                tostring(warrior), warrior_cure, warrior_crew)
                    end),
                    case("a 검성 at a third of its bar with 흉노 two steps off casts no heal of its own beside its two 진선, food or none, and does where no poet is beside it", function()
                        local bag = require("brain.policies.bag")
                        local function decided(crewed, fed)
                            local snap, bound                          = state("warrior4")
                            local p1                                   = state("poet4")
                            local p2                                   = state("poet4b")
                            snap.self.max_hp, snap.self.max_mp         = 1640808, 3916
                            snap.world.map, snap.world.x, snap.world.y = 1575, 28, 4
                            p1.world.map, p1.world.x, p1.world.y       = 1575, 29, 1
                            p2.world.map, p2.world.x, p2.world.y       = 1575, 30, 1
                            snap.self.hp, snap.self.mp                 = math.floor(1640808 * 0.35),
                                math.floor(3916 * 0.88)
                            p1.self.hp, p1.self.mp                     = math.floor(p1.self.max_hp * 0.38),
                                math.floor(p1.self.max_mp * 0.97)
                            p2.self.hp, p2.self.mp                     = p2.self.max_hp,
                                math.floor(p2.self.max_mp * 0.22)
                            snap.world.mobs                            = {
                                mob_named("흉노전사", 29, 3, 801), mob_named("흉노전사", 29, 8, 802),
                                mob_named("흉노평민", 24, 11, 803), mob_named("흉노전사", 30, 4, 804),
                            }
                            if fed == false then
                                local kept = {}
                                for _, item in ipairs(snap.bag.items or {}) do
                                    local name = bag.unpack(item)
                                    if name ~= "웅담" then
                                        table.insert(kept, item)
                                    end
                                end
                                snap.bag.items = kept
                                snap.bag.used  = (snap.bag.used or 0) + 1
                            end
                            if crewed then
                                snap.group, snap.leader = { snap.self.name, p1.self.name, p2.self.name }, snap.self.name
                                p1.group, p1.leader, p2.group, p2.leader = snap.group, snap.leader, snap.group,
                                    snap.leader
                                for _, each in ipairs({ snap, p1, p2 }) do
                                    each.record.memory.ground, each.record.memory.commit = "흉노족5-", "흉노족5-"
                                end
                                snap.party = { party.profile(p1, bound, nil), party.profile(p2, bound, nil) }
                            else
                                snap.record.memory.ground, snap.record.memory.commit = "흉노족5-", "흉노족5-"
                            end
                            local found, walked = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            return table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via)
                        end
                        local fed, bare, alone = decided(true, true), decided(true, false), decided(false, false)
                        return string.find(fed, "cure", 1, true) == nil and string.find(bare, "cure", 1, true) == nil and string.find(alone, "cure", 1, true) ~= nil,
                            string.format("fed=%s bare=%s alone=%s", fed, bare, alone)
                    end),
                    case("a crew sweeps a ground alike whether or not its heals are on their delays right now", function()
                        local score  = require("brain.policies.score")
                        local escort = require("brain.policies.escort")
                        local floor  = nil
                        for _, bundle in ipairs(hunting.bundles) do
                            for _, entry in ipairs(bundle.name == "흉노족5-" and bundle.floors or {}) do
                                if entry.map == 1576 then
                                    floor = entry
                                end
                            end
                        end
                        local function swept(left)
                            local snap, bound = recorded("rogue_strike_delay_sweep")
                            local members     = {}
                            for _, profile in ipairs(snap.party or {}) do
                                local waits = {}
                                for name, ms in pairs(profile.buff_left or {}) do
                                    waits[name] = ms
                                end
                                for _, learned in ipairs(profile.spells or {}) do
                                    local data = spells.spells[learned.name]
                                    if data ~= nil and data.delay ~= nil then
                                        waits[learned.name] = left
                                    end
                                end
                                profile.buff_left = waits
                                table.insert(members, score.rested(escort.member(profile), "REFILL"))
                            end
                            local rested  = score.rested(snap, "REFILL")
                            local ability = score.capability(rested, bound)
                            return ground.evaluate(rested, bound, floor, ability, escort.crew(members, bound))
                        end
                        if floor == nil then
                            return false, "premise: no 1576 in 흉노족5-"
                        end
                        local waiting = swept(55000)
                        local ready   = swept(0)
                        return ready.rate > 0 and ready.rate == waiting.rate and ready.safe == waiting.safe,
                            string.format("ready=%s/%s waiting=%s/%s", tostring(ready.rate), tostring(ready.safe),
                                tostring(waiting.rate), tostring(waiting.safe))
                    end),
                    case("a mob within three tiles of a poet keeping 파력무참 up hits twice as hard, and one within a crewmate's 신령지익 takes half", function()
                        local poet, bound = state("poet3")
                        local x, y        = poet.world.x, poet.world.y
                        poet.buffs        = { "파력무참", "파력무참진" }
                        poet.world.mobs   = {
                            mob_named("흉노전사", x + 1, y, 501),
                            mob_named("흉노전사", x + 3, y - 3, 502),
                            mob_named("흉노전사", x + 4, y, 503),
                        }
                        combat.cover(poet)
                        local near, corner, far                          = table.unpack(poet.world.mobs)
                        local _, struck                                  = combat.spread(poet, near)
                        local _, plain                                   = combat.spread(poet, far)
                        local warrior                                    = state("warrior3")
                        local shield                                     = state("poet3")
                        shield.buffs                                     = { "신령지익", "신령지익진" }
                        shield.world.map, shield.world.x, shield.world.y = warrior.world.map, warrior.world.x,
                            warrior.world.y - 2
                        warrior.party                                    = { party.profile(shield, bound, nil) }
                        warrior.world.mobs                               = {
                            mob_named("흉노전사", warrior.world.x + 1, warrior.world.y, 601),
                            mob_named("흉노전사", warrior.world.x + 5, warrior.world.y, 602),
                        }
                        combat.cover(warrior)
                        local shielded, open = table.unpack(warrior.world.mobs)
                        local halved         = combat.strike(warrior, bound, shielded) / combat.strike(warrior, bound, open)
                        return
                            near.rate == 2 and corner.rate == 2 and far.rate == nil and struck / plain > 1.9 and combat.buffs(poet).skill == 2 and shielded.derate == 2 and
                            open.derate == nil and math.abs(halved - 0.5) < 0.01,
                            string.format("rates=%s/%s/%s blows=%.0f/%.0f skill=%s derates=%s/%s halved=%.3f",
                                tostring(near.rate), tostring(corner.rate), tostring(far.rate), struck, plain,
                                tostring(combat.buffs(poet).skill), tostring(shielded.derate), tostring(open.derate),
                                halved)
                    end),
                    case("a poet casts 파력무참 once its warrior stands by its prey, its area cast far off, not with the prey a walk off or no mob about, and 신령지익 only while its crew holds out", function()
                        local aid   = require("brain.tasks.aid")
                        local value = require("brain.policies.value")
                        local function weighed(ratio, crowd, prey, rising)
                            local snap, bound                          = state("poet3")
                            local mate                                 = state("warrior3")
                            local x, y                                 = snap.world.x, snap.world.y
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, x, y - 1
                            mate.self.hp                               = math.floor(mate.self.max_hp * ratio)
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].buff_left                    = { ["포효검황"] = 170000, ["혈겁만파"] = 290000 }
                            snap.party[1].rising                       = rising
                            snap.party[1].plan                         = {
                                name = "흉노족5",
                                rate = 30000,
                                floors = { { map = snap.world.map, targets = { "흉노전사" } } },
                            }
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9001, x = x, y = y - 1, percent = ratio * 100 } or nil
                            end
                            local spots                                = { { 1, -1 }, { -1, -1 }, { 0, -2 } }
                            for index = 1, crowd do
                                table.insert(snap.world.mobs,
                                    mob_named("흉노전사", x + spots[index][1], y + spots[index][2], 500 + index))
                            end
                            if prey ~= nil then
                                table.insert(snap.world.mobs, mob_named("흉노전사", x + prey[1], y + prey[2], 599))
                            end
                            local found = aid.offer("aura")(snap, bound)
                            local held  = require("brain.policies.raise").holding(snap, bound) and aid.offer("shelter")(snap, bound) or nil
                            return tostring(found and found.key), tostring(held and held.key)
                        end
                        local idle        = weighed(1, 0, nil)
                        local far         = weighed(1, 0, { 6, 4 })
                        local near        = weighed(1, 0, { 0, -3 })
                        local fought, cut = weighed(0.3, 3, nil)
                        local _, risen    = weighed(0.1, 3, nil, true)
                        return idle == "nil" and far == "nil" and near == "파력무참" and fought == "파력무참" and cut == "nil" and risen == "신령지익",
                            string.format("idle=%s far=%s near=%s fought=%s cut=%s risen=%s", idle, far, near, fought, cut, risen)
                    end),
                    case("two poets beside one warrior keep one 파력무참 up: the later name casts it only once the other holds none and is cooling", function()
                        local aid = require("brain.tasks.aid")
                        local function offered(held, lock)
                            local snap, bound                             = state("poet3b")
                            local other                                   = state("poet3")
                            local mate                                    = state("warrior3")
                            snap.self.name                                = "poet3b"
                            other.self.name                               = "poet3"
                            local x, y                                    = snap.world.x, snap.world.y
                            mate.world.map, mate.world.x, mate.world.y    = snap.world.map, x, y - 1
                            other.world.map, other.world.x, other.world.y = snap.world.map, x + 1, y
                            other.group                                   = { mate.self.name, other.self.name, snap.self
                                .name }
                            other.buffs                                   = held and { "파력무참", "파력무참진" } or {}
                            other.buff_left                               = { ["파력무참"] = lock }
                            snap.party                                    = { party.profile(mate, bound, nil), party
                                .profile(other, bound, nil) }
                            snap.party[1].plan                            = {
                                name = "흉노족5",
                                rate = 30000,
                                floors = { { map = snap.world.map, targets = { "흉노전사" } } },
                            }
                            snap.group                                    = { mate.self.name, other.self.name, snap.self
                                .name }
                            snap.leader                                   = mate.self.name
                            snap.party[1].buff_left                       = { ["포효검황"] = 170000, ["혈겁만파"] = 290000 }
                            bound.ally                                    = function(name)
                                if name == mate.self.name then
                                    return { oid = 9001, x = x, y = y - 1, percent = 100 }
                                elseif name == other.self.name then
                                    return { oid = 9002, x = x + 1, y = y, percent = 100 }
                                end
                                return nil
                            end
                            snap.world.mobs                               = { mob_named("흉노전사", x, y - 3, 599) }
                            local found                                   = aid.offer("aura")(snap, bound)
                            return tostring(found and found.key)
                        end
                        local ready   = offered(false, 0)
                        local holding = offered(true, 30000)
                        local cooling = offered(false, 60000)
                        return ready == "nil" and holding == "nil" and cooling == "파력무참",
                            string.format("ready=%s holding=%s cooling=%s", ready, holding, cooling)
                    end),
                    case("a poet heals its warrior at a tenth of its bar with 백호의희원 only once the server no longer delays it, and never itself beside a striker", function()
                        local aid = require("brain.tasks.aid")
                        local function healed(delay)
                            local snap, bound                          = state("poet3", { hp = 250000 })
                            local mate                                 = state("warrior3")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 6
                            mate.world.map, mate.world.x, mate.world.y = 5375, 9, 4
                            mate.self.hp                               = mate.self.max_hp // 10
                            snap.buff_left                             = delay ~= nil and { ["백호의희원"] = delay } or {}
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9001, x = 9, y = 4, percent = 10 } or nil
                            end
                            local names                                = {}
                            for _, learned in ipairs(snap.spells) do
                                names[learned.slot] = learned.name
                            end
                            local cure  = recovery.mending(snap, snap.self.max_hp - snap.self.hp)
                            local found = aid.offer("heal")(snap, bound)
                            return tostring(cure and names[cure.slot]), tostring(found and found.key)
                        end
                        local cure, care   = healed(nil)
                        local waited, held = healed(30000)
                        return cure ~= "백호의희원" and care == "백호의희원" and waited ~= "백호의희원" and held ~= "백호의희원",
                            string.format("cure=%s care=%s delayed cure=%s care=%s", cure, care, waited, held)
                    end),
                    case("a poet guards itself where no heal holds the blows, heals where one does, and not with none beside or short of mana", function()
                        local guard = require("brain.tasks.guard")
                        local function poet(hp, mp, mobs, rolls)
                            local snap, bound = state("poet99", { hp = hp, mp = mp })
                            surround(snap, "도깨비", mobs)
                            snap.record.memory.rolls = rolls
                            return snap, bound
                        end
                        local crowded, crowd = poet(300, 8696, 4)
                        local alone, lone    = poet(300, 8696, 0)
                        local short, few     = poet(300, 500, 4)
                        local sure, seen     = poet(300, 8696, 4, { ["금강불체"] = { tries = 9, hits = 9 } })
                        local worth          = guard.worth(crowded, crowd)
                        local cast           = guard.cast(crowded, crowd)
                        local idle           = guard.worth(alone, lone)
                        local held           = guard.worth(sure, seen)
                        local main           = require("brain.trees.main")
                        local found          = require("brain.tree").run(main, sure, seen)
                        local bare, plain    = poet(300, 8696, 4, { ["금강불체"] = { tries = 9, hits = 9 } })
                        unhealed(bare)
                        local guarded = require("brain.tree").run(main, bare, plain)
                        return
                            worth > 0 and cast ~= nil and cast.roll == "금강불체" and idle < 0 and guard.cast(short, few) == nil and held > worth and found ~= nil and
                            found.name == "REST" and guarded ~= nil and guarded.name == "GUARD",
                            string.format("worth=%.0f cast=%s idle=%.0f short=%s sure=%.0f healed=%s bare=%s", worth,
                                tostring(cast and cast.roll), idle, tostring(guard.cast(short, few) ~= nil), held,
                                tostring(found and found.name), tostring(guarded and guarded.name))
                    end),
                    case("while guarded no blow lands on the poet, and the danger comes back as the guard runs out", function()
                        local guard = require("brain.tasks.guard")
                        local function poet(left)
                            local snap, bound = state("poet99", { hp = 300 })
                            surround(snap, "도깨비", 4)
                            snap.buff_left = left ~= nil and { ["금강불체"] = left } or {}
                            return snap, bound
                        end
                        local long, bound = poet(10000)
                        local ending      = poet(100)
                        local bare        = poet(nil)
                        local window      = 2 * combat.cast(long)
                        local held        = combat.pressure(long, long, window)
                        local closing     = combat.pressure(ending, ending, window)
                        local open        = combat.pressure(bare, bare, window)
                        return battle.burst(long) == 0 and held == 0 and closing > 0 and closing < open and guard.cast(long, bound) == nil and battle.burst(bare) > 0,
                            string.format("burst=%.0f/%.0f pressure=%.0f/%.0f/%.0f cast=%s", battle.burst(long),
                                battle.burst(bare), held, closing, open, tostring(guard.cast(long, bound) ~= nil))
                    end),
                    case("a 공력증강 under a 금강불체 about to run out is as exposed to the mobs beside the poet as with none, and not under one that outlasts the hp coming back", function()
                        local recovery = require("brain.policies.recovery")
                        local function poet(left)
                            local snap, bound = state("poet99")
                            surround(snap, "도깨비", 4)
                            snap.buff_left = left ~= nil and { ["금강불체"] = left } or {}
                            return recovery.exposure(snap, bound)
                        end
                        local none, ending, long = poet(nil), poet(300), poet(600000)
                        return none > 0 and ending > 0 and long == 0,
                            string.format("none=%.3f ending=%.3f long=%.3f", none, ending, long)
                    end),
                    case("a rogue seizes a pile a mob stands on beside it, facing the pile, and not without the mana", function()
                        local loot = require("brain.tasks.loot")
                        local function rogue(mp)
                            local snap, bound = state("rogue99", { mp = mp })
                            snap.world.items  = { { oid = 901, x = 11, y = 10, names = { "환두대도" } } }
                            table.insert(snap.world.mobs, mob_named("도깨비", 11, 10, 902))
                            return snap, bound
                        end
                        local snap, bound = rogue(2456)
                        local pile        = loot.pile(snap, bound)
                        local seize       = pile ~= nil and loot.seize(snap, bound) or nil
                        local seized      = seize ~= nil and loot.seized(snap, bound, seize) or nil
                        local walked      = pile ~= nil and loot.walked(snap, bound) or nil
                        local dry, plain  = rogue(0)
                        local none        = loot.pile(dry, plain)
                        return pile ~= nil and seize ~= nil and seize.face.x == 11 and seize.face.y == 10 and seize.looted == 1 and seized ~= nil and seized > 0 and
                            walked == -math.huge and none == nil,
                            string.format("pile=%s seize=%s seized=%s walked=%s dry=%s", tostring(pile ~= nil),
                                tostring(seize ~= nil), tostring(seized), tostring(walked), tostring(none ~= nil))
                    end),
                    case("a poet raises a fallen crewmate on its corpse when the tile is clear, and weighs it less with mobs on it", function()
                        local raise = require("brain.policies.raise")
                        local function scene(mobs)
                            local snap, bound                          = state("poet99")
                            local mate                                 = state("warrior99")
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            mate.world.map, mate.world.x, mate.world.y = 494, 12, 10
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost                         = true
                            profile.fallen                             = { map = 494, at = snap.now - 1000 }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9100, x = 12, y = 10, percent = 0 } or nil
                            end
                            for index, spot in ipairs(mobs and { { 13, 10 }, { 12, 11 }, { 12, 9 } } or {}) do
                                table.insert(snap.world.mobs, mob_named("도깨비", spot[1], spot[2], 9200 + index))
                            end
                            return snap, bound
                        end
                        local clear, open = scene(false)
                        local cast        = raise.cast(clear, open)
                        local worth       = cast ~= nil and raise.raised(clear, open, cast) or nil
                        local crowd, held = scene(true)
                        local risky       = raise.cast(crowd, held)
                        local peril       = risky ~= nil and raise.raised(crowd, held, risky) or nil
                        return cast ~= nil and cast.oid == 9100 and worth ~= nil and worth > 0 and peril ~= nil and peril < worth,
                            string.format("cast=%s worth=%s crowded=%s", tostring(cast and cast.oid), tostring(worth),
                                tostring(peril))
                    end),
                    case("a 진선 seven tiles from its 검성's corpse with a 흉노 in its sight holds the raise for the tiles about the corpse it cannot see and walks nearer, and raises from three tiles off", function()
                        local raise = require("brain.policies.raise")
                        local function scene(gap)
                            local snap, bound                          = state("poet4")
                            local mate                                 = state("warrior4")
                            snap.world.map, snap.world.x, snap.world.y = 1576, 14, 17 + gap
                            mate.world.map, mate.world.x, mate.world.y = 1576, 14, 17
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost                         = true
                            profile.fallen                             = {
                                map = 1576,
                                x = 14,
                                y = 17,
                                at = snap.now - 1000
                            }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9100, x = 14, y = 17, percent = 0 } or nil
                            end
                            snap.world.mobs                            = { mob_named("흉노전사", 14 + 6, 17 + gap + 5, 9201) }
                            local cast                                 = raise.cast(snap, bound)
                            local walk                                 = raise.approach(snap, bound)
                            return cast ~= nil and raise.raised(snap, bound, cast) or -1, walk ~= nil,
                                walk ~= nil and raise.approached(snap, bound) or -1
                        end
                        local far, nearer, walked = scene(7)
                        local close, stay         = scene(3)
                        return far <= 0 and nearer and walked > 0 and close > 0 and stay == false,
                            string.format("far=%.0f nearer=%s walked=%.0f close=%.0f stay=%s", far, tostring(nearer),
                                walked, close,
                                tostring(stay))
                    end),
                    case("a 진선 raises its 검성 with the 흉노 beside the corpse all struck by the 진선 and standing beside it, as each strikes its own, and holds the raise with one of them unstruck or with the 진선 three tiles off them", function()
                        local raise = require("brain.policies.raise")
                        local function scene(struck, gap)
                            local snap, bound                          = state("poet4")
                            local mate                                 = state("warrior4")
                            snap.world.map, snap.world.x, snap.world.y = 1576, 30, 30 + gap
                            mate.world.map, mate.world.x, mate.world.y = 1576, 30, 30
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost                         = true
                            profile.fallen                             = {
                                map = 1576,
                                x = 30,
                                y = 30,
                                at = snap.now - 1000
                            }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9100, x = 30, y = 30, percent = 0 } or nil
                            end
                            snap.world.mobs                            = { mob_named("흉노전사", 31, 30, 9201), mob_named("흉노평민", 30, 29, 9202) }
                            snap.record.memory.dealt                   = {}
                            for index = 1, struck do
                                snap.record.memory.dealt[tostring(9200 + index)] = { damage = 50000, map = 1576, at = snap.now, since = snap.now - 5000 }
                            end
                            local cast = raise.cast(snap, bound)
                            return cast ~= nil and raise.raised(snap, bound, cast) or -1
                        end
                        local all, one, off = scene(2, 0), scene(1, 0), scene(2, 3)
                        return all > 0 and one <= 0 and off <= 0,
                            string.format("all=%.0f one=%.0f off=%.0f", all, one, off)
                    end),
                    case("a 진선 two tiles from its 검성's corpse strikes the 흉노 beside the corpse that none of the crew has struck, steps out to three tiles from it once each is the crew's, and does neither from three tiles off", function()
                        local function scene(struck, gap)
                            local snap, bound                                    = state("poet4")
                            local mate                                           = state("warrior4")
                            local ox, oy                                         = open_ground(bound, 1575)
                            snap.world.map, snap.world.x, snap.world.y           = 1575, ox, oy + gap
                            mate.world.map, mate.world.x, mate.world.y           = 1575, ox, oy
                            local profile                                        = party.profile(mate, bound, nil)
                            profile.self.ghost                                   = true
                            profile.fallen                                       = {
                                map = 1575,
                                x = ox,
                                y = oy,
                                at = snap.now - 1000
                            }
                            snap.party                                           = { profile }
                            snap.group, snap.leader                              = { snap.self.name, mate.self.name },
                                mate.self.name
                            snap.record.memory.ground, snap.record.memory.commit = "흉노족5-", "흉노족5-"
                            bound.ally                                           = function(name)
                                return name == mate.self.name and { oid = 9100, x = ox, y = oy, percent = 0 } or nil
                            end
                            snap.world.mobs                                      = { mob_named("흉노전사", ox + 1, oy, 9201),
                                mob_named("흉노평민", ox - 1, oy, 9202) }
                            snap.record.memory.dealt                             = {}
                            for index = 1, struck do
                                snap.record.memory.dealt[tostring(9200 + index)] = { damage = 50000, map = 1575, at = snap.now, since = snap.now - 5000 }
                            end
                            local found, walked = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            local raise         = require("brain.policies.raise")
                            local cast          = raise.cast(snap, bound)
                            return table.concat(walked or {}, ">"), found and found.action or {},
                                cast ~= nil and raise.raised(snap, bound, cast) or -1, ox, oy
                        end
                        local one, strike, held     = scene(1, 2)
                        local near, step, _, ox, oy = scene(2, 2)
                        local all                   = scene(2, 3)
                        local off                   = step.dest ~= nil and math.abs(step.dest.x - ox) + math.abs(step.dest.y - oy) or -1
                        return
                            string.find(one, "claim_corpse", 1, true) ~= nil and strike.oid == 9202 and held <= 0 and string.find(near, "make_room", 1, true) ~= nil and
                            step.kind == ACTION.MOVE and off >= 3 and string.find(all, "claim_corpse", 1, true) == nil and string.find(all, "make_room", 1, true) == nil,
                            string.format("one=%s oid=%s held=%.0f near=%s off=%d all=%s", one, tostring(strike.oid),
                                held, near, off, all)
                    end),
                    case("a crew holds its ground for a raise promised or yet to be answered, and leaves on a refusal or with no poet", function()
                        local raise = require("brain.policies.raise")
                        local function scene(answer, poet)
                            local snap, bound                                = state("warrior99")
                            local fallen                                     = state("rogue99")
                            snap.world.map, snap.world.x, snap.world.y       = 494, 10, 10
                            fallen.world.map, fallen.world.x, fallen.world.y = 494, 11, 10
                            local ghost                                      = party.profile(fallen, bound, nil)
                            ghost.self.ghost                                 = true
                            ghost.fallen                                     = { map = 494, at = snap.now - 1000 }
                            snap.party                                       = { ghost }
                            local names                                      = { snap.self.name, fallen.self.name }
                            if poet then
                                local mate = state("poet99")
                                mate.world.map, mate.world.x, mate.world.y = 494, 10, 11
                                local profile = party.profile(mate, bound, nil)
                                profile.raising = answer ~= nil and answer(fallen.self.name, snap.now) or nil
                                table.insert(snap.party, profile)
                                table.insert(names, mate.self.name)
                            end
                            snap.group, snap.leader = names, snap.self.name
                            return raise.abandoned(snap, party.members(snap)[1], ghost.fallen)
                        end
                        local promised = scene(function(name, now)
                            return { name = name, at = now, eta = 2000 }
                        end, true)
                        local refused  = scene(function(name, now)
                            return { name = name, at = now, refused = true }
                        end, true)
                        local waiting  = scene(nil, true)
                        local alone    = scene(nil, false)
                        return promised == false and refused == true and waiting == false and alone == true,
                            string.format("promised=%s refused=%s waiting=%s alone=%s", tostring(promised),
                                tostring(refused), tostring(waiting), tostring(alone))
                    end),
                    case("a fallen bot waits on its corpse for a promised raise past the walk from the shrine, and walks once the raiser refuses", function()
                        local raise  = require("brain.policies.raise")
                        local danger = require("brain.policies.danger")
                        local function ghost(waited, refused)
                            local snap, bound                          = state("warrior99")
                            local mate                                 = state("poet99")
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            mate.world.map, mate.world.x, mate.world.y = 494, 11, 10
                            snap.self.ghost                            = true
                            snap.record.death                          = { map = 494, x = 10, y = 10, age = waited, left = 1000, money = 0, items = {} }
                            local profile                              = party.profile(mate, bound, nil)
                            profile.raising                            = refused and { name = snap.self.name, at = snap.now, refused = true } or
                                { name = snap.self.name, at = snap.now, eta = 2000 }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                mate.self.name
                            return raise.wait(snap, bound), danger.revival(snap, bound)
                        end
                        local early, shrine = ghost(1, false)
                        local late          = ghost(shrine + 10, false)
                        local refused       = ghost(1, true)
                        return shrine > 3 and early ~= nil and early.kind == ACTION.HOLD and late ~= nil and late.kind == ACTION.HOLD and refused == nil,
                            string.format("shrine=%.1f early=%s late=%s refused=%s", shrine,
                                tostring(early and early.kind),
                                tostring(late and late.kind), tostring(refused and refused.kind))
                    end),
                    case("a poet promises to raise its fallen warrior while the fall and its way there beat the walk back from the shrine, and refuses after", function()
                        local raise  = require("brain.policies.raise")
                        local danger = require("brain.policies.danger")
                        local function answer(age)
                            local snap, bound                          = state("poet99")
                            local mate                                 = state("warrior99")
                            mate.self.name                             = "fallen"
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            mate.world.map, mate.world.x, mate.world.y = 494, 12, 10
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost                         = true
                            profile.fallen                             = { map = 494, at = snap.now - age * 1000 }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                snap.self.name
                            return raise.promise(snap, bound), danger.revival(snap, bound, 494)
                        end
                        local _, back = answer(1)
                        local early   = answer(1)
                        local late    = answer(back + 10)
                        return back > 3 and early ~= nil and early.refused == nil and early.eta ~= nil and late ~= nil and late.refused == true and late.eta == nil,
                            string.format("back=%.1f early=%s/%s late=%s/%s", back, tostring(early and early.eta),
                                tostring(early and early.refused), tostring(late and late.eta),
                                tostring(late and late.refused))
                    end),
                    case("a fallen warrior its poet has not refused is offered no 성황령 on its way, and is once the poet refuses", function()
                        local go = require("brain.trees.go")
                        local function offered(refused)
                            local snap, bound                          = state("warrior99")
                            local mate                                 = state("poet99")
                            mate.self.name                             = "mate"
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            mate.world.map, mate.world.x, mate.world.y = 494, 11, 10
                            snap.self.ghost                            = true
                            snap.self.hp                               = 0
                            snap.record.death                          = { map = 494, x = 10, y = 10, age = 0.1, left = 1000, money = 0, items = {} }
                            local profile                              = party.profile(mate, bound, nil)
                            profile.raising                            = refused and { name = snap.self.name, at = snap.now, refused = true } or nil
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                mate.self.name
                            for _, jump in ipairs(go.jumps(snap, true, nil, bound)) do
                                if jump.spell == "성황령" then
                                    return true
                                end
                            end
                            return false
                        end
                        local pending, refused = offered(false), offered(true)
                        return pending == false and refused == true,
                            string.format("pending=%s refused=%s", tostring(pending), tostring(refused))
                    end),
                    case("a warrior shut in by 일본밀정 at 13% of its bar does not flee for its life beside a poet that can cast 부활 now or with one a floor behind it, and may beside one out of mana for it or with one in town", function()
                        local spots = { { "검", 12, 16 }, { "유", 11, 16 }, { "유", 2, 17 }, { "검", 3, 18 }, { "유", 2, 18 }, { "검", 0, 16 }, { "수", 13, 23 }, { "검", 1, 18 }, { "검", 4, 16 }, { "검", 2, 16 }, { "수", 17, 19 }, { "검", 3, 14 }, { "검", 3, 16 }, { "수", 2, 15 }, { "수", 3, 17 }, { "유", 16, 18 }, { "수", 1, 15 }, { "수", 3, 15 }, { "유", 1, 17 }, { "유", 4, 15 }, { "유", 16, 21 }, { "유", 6, 15 }, { "검", 6, 16 }, { "검", 2, 13 }, { "수", 7, 13 }, { "유", 16, 16 } }
                        local function path(mate, mana, floor)
                            local snap, bound                             = state("warrior99")
                            local other                                   = state(mate or "poet99")
                            other.self.name                               = "mate"
                            snap.world.map, snap.world.x, snap.world.y    = 243, 1, 16
                            other.world.map, other.world.x, other.world.y = floor or 243, 4, 17
                            snap.self.hp                                  = math.floor(snap.self.max_hp * 0.13)
                            snap.self.mp                                  = 0
                            other.self.mp                                 = mana or 0
                            snap.self.struck                              = 100
                            snap.world.mobs                               = {}
                            for index, spot in ipairs(spots) do
                                table.insert(snap.world.mobs,
                                    mob_named("일본밀정'" .. spot[1], spot[2], spot[3], 500 + index))
                            end
                            snap.group, snap.leader                              = { snap.self.name, other.self.name },
                                snap.self.name
                            other.group, other.leader                            = snap.group, snap.leader
                            snap.record.memory.ground, snap.record.memory.commit = "부여비밀세작의집", "부여비밀세작의집"
                            snap.party                                           = mate ~= nil and { party.profile(other, bound, nil) } or {}
                            if mate == nil then
                                snap.group, snap.leader = {}, nil
                            end
                            local found, walked = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            return table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via) .. ":" .. tostring(found and found.name),
                                require("brain.policies.raise").covered(snap, bound)
                        end
                        local poet, dry    = path("poet99", 300), path("poet99", 299)
                        local behind, near = path("poet99", 300, 242)
                        local _, away      = path("poet99", 300, 3)
                        return string.find(poet, "flee", 1, true) == nil and string.find(dry, "flee", 1, true) ~= nil and string.find(behind, "flee", 1, true) == nil and
                            near == true and away == false,
                            string.format("poet=%s dry=%s behind=%s near=%s away=%s", poet, dry, behind, tostring(near),
                                tostring(away))
                    end),
                    case("a 검성 raised on its pile among 흉노 picks it up before anything, then with no 흉노 beside it puts its gear back on the highest defense first, and beside one puts it on in the cooldown gap", function()
                        local function raised(spots, onpile)
                            local snap, bound                          = state("warrior4")
                            local p1                                   = state("poet4")
                            snap.world.map, snap.world.x, snap.world.y = 1575, 22, 18
                            p1.world.map, p1.world.x, p1.world.y       = 1575, 19, 21
                            snap.self.hp                               = 50
                            snap.record.death                          = { map = 1575, x = 22, y = 18, age = 20, left = 1000, money = 0, items = {} }
                            snap.record.memory.rising                  = true
                            local worn                                 = {}
                            for _, slot in ipairs(snap.gear or {}) do
                                for _, name in ipairs(slot.names) do
                                    table.insert(worn, name)
                                end
                                slot.names = {}
                            end
                            for index, name in ipairs(worn) do
                                local data = bound.item(name)
                                table.insert(snap.bag.items,
                                    { name = name, count = 1, slot = 40 + index, type = data and data.type })
                            end
                            snap.bag.used = (snap.bag.used or 0) + #worn
                            snap.world.items = onpile and { { oid = 8801, name = "돈", x = 22, y = 18 } } or {}
                            snap.world.mobs = {}
                            for index, spot in ipairs(spots) do
                                table.insert(snap.world.mobs, mob_named(spot[1], spot[2], spot[3], 980 + index))
                            end
                            snap.group, snap.leader                              = { snap.self.name, p1.self.name },
                                snap.self.name
                            p1.group, p1.leader                                  = snap.group, snap.leader
                            snap.record.memory.ground, snap.record.memory.commit = "흉노족5-", "흉노족5-"
                            snap.party                                           = { party.profile(p1, bound, nil) }
                            local found, walked                                  = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            snap.gap                                             = { span = 1000, casting = true }
                            local spare                                          = require("brain.tree").run(require("brain.trees.gap"), snap, bound)
                            snap.gap                                             = nil
                            local best, guard                                    = nil, -math.huge
                            for _, name in ipairs(worn) do
                                local data = bound.item(name)
                                if data ~= nil and (data.defense or 0) > guard then
                                    best, guard = name, data.defense or 0
                                end
                            end
                            return table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via),
                                found and found.action or {},
                                spare and spare.action or {}, best
                        end
                        local near                 = { { "흉노전사", 22, 19 }, { "흉노평민", 21, 18 }, { "흉노전사", 24, 20 } }
                        local far                  = { { "흉노전사", 25, 22 }, { "흉노평민", 26, 18 } }
                        local first, picked        = raised(near, true)
                        local clear, worn, _, best = raised(far, false)
                        local beset, held, gapped  = raised(near, false)
                        return
                            string.find(first, "pick_corpse", 1, true) ~= nil and picked.kind == ACTION.PICK and string.find(clear, "wear_lost", 1, true) ~= nil and
                            worn.item == best and string.find(beset, "wear_lost", 1, true) == nil and gapped.kind == ACTION.EQUIP,
                            string.format("first=%s clear=%s/%s best=%s beset=%s gap=%s/%s", first, clear,
                                tostring(worn.item), tostring(best),
                                beset, tostring(gapped.kind), tostring(gapped.item))
                    end),
                    case("a 검성 raised with 50 hp beside a 흉노 strikes nothing until its 진선's heals have it stand a blow, its pile forgotten or not, and is weighed as ever once it does", function()
                        local function raised(hp, death)
                            local snap, bound                                    = state("warrior4")
                            local p1                                             = state("poet4")
                            snap.world.map, snap.world.x, snap.world.y           = 1576, 16, 34
                            p1.world.map, p1.world.x, p1.world.y                 = 1576, 20, 34
                            snap.self.hp                                         = hp
                            snap.record.death                                    = death and { map = 1576, x = 16, y = 34, age = 20, left = 1000, money = 0, items = {} } or nil
                            snap.record.memory.rising                            = true
                            snap.world.mobs                                      = { mob_named("흉노전사", 17, 34, 981),
                                mob_named("흉노평민", 18, 36, 982) }
                            snap.group, snap.leader                              = { snap.self.name, p1.self.name },
                                snap.self.name
                            p1.group, p1.leader                                  = snap.group, snap.leader
                            snap.record.memory.ground, snap.record.memory.commit = "흉노족5-", "흉노족5-"
                            snap.party                                           = { party.profile(p1, bound, nil) }
                            local raise                                          = require("brain.policies.raise")
                            local rising                                         = raise.rising(snap, bound)
                            snap.record.memory.rising                            = rising
                            local found, walked                                  = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            return table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via),
                                found and found.action or {}
                        end
                        local fresh, held   = raised(50, true)
                        local picked, still = raised(50, false)
                        local hale, struck  = raised(1300000, false)
                        return
                            held.kind ~= ACTION.ATTACK and still.kind ~= ACTION.ATTACK and
                            (string.find(picked, "risen", 1, true) ~= nil or string.find(picked, "frail", 1, true) ~= nil) and string.find(hale, "risen", 1, true) == nil and
                            string.find(hale, "frail", 1, true) == nil,
                            string.format("fresh=%s/%s picked=%s/%s hale=%s/%s", fresh, tostring(held.kind), picked,
                                tostring(still.kind), hale,
                                tostring(struck.kind))
                    end),
                    case("a 검성 whose two 진선 lie fallen and raise themselves strikes nothing: it steps off the 흉노 on it, waits where none strikes it, and fights as ever once a 진선 stands", function()
                        local function scene(beside, stands)
                            local snap, bound                          = state("warrior4")
                            local ox, oy                               = open_ground(bound, 1575)
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox, oy
                            snap.self.hp                               = math.floor(snap.self.max_hp * 0.6)
                            snap.party                                 = {}
                            local names                                = { snap.self.name }
                            for index, name in ipairs({ "poet4", "poet4b" }) do
                                local mate = state(name)
                                mate.self.name = "t_orphan_" .. index
                                mate.world.map, mate.world.x, mate.world.y = 1575, ox + 3 * index, oy + 3
                                local profile = party.profile(mate, bound, nil)
                                if stands == false or index == 2 then
                                    profile.self.ghost = true
                                    profile.self.hp    = 0
                                    profile.fallen     = {
                                        map = 1575,
                                        x = ox + 3 * index,
                                        y = oy + 3,
                                        at = snap.now - 1000
                                    }
                                end
                                table.insert(snap.party, profile)
                                table.insert(names, mate.self.name)
                            end
                            snap.group, snap.leader = names, snap.self.name
                            snap.record.memory.ground, snap.record.memory.commit = "흉노족5-", "흉노족5-"
                            snap.world.mobs = beside and { mob_named("흉노전사", ox + 1, oy, 961), mob_named("흉노평민", ox, oy + 1, 962) } or { mob_named("흉노전사", ox + 6, oy, 961) }
                            if beside then
                                snap.self.struck = 100
                                snap.record.memory.struck = { ["961"] = snap.now, ["962"] = snap.now }
                            end
                            local found, walked = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            return table.concat(walked or {}, ">"), found and found.action or {}
                        end
                        local beset, step  = scene(true, false)
                        local quiet, hold  = scene(false, false)
                        local helped, with = scene(true, true)
                        return
                            string.find(beset, "orphaned", 1, true) ~= nil and step.kind ~= ACTION.ATTACK and string.find(quiet, "await_healers", 1, true) ~= nil and
                            hold.kind == ACTION.HOLD and string.find(helped, "orphaned", 1, true) == nil,
                            string.format("beset=%s/%s quiet=%s/%s helped=%s/%s", beset, tostring(step.kind), quiet,
                                tostring(hold.kind), helped,
                                tostring(with.kind))
                    end),
                    case("a 검성 leads its crew to the pile its 진선 left on 흉노족5-3 once the crew is about it, and a 진선 walks to its own pile only with the crew about it and the pile in its sight", function()
                        local tree  = require("brain.tree")
                        local names = { "warrior4", "poet4", "poet4b" }
                        local function scene(spots, pile, who)
                            local group, allies = {}, {}
                            for index, name in ipairs(names) do
                                group[index] = state(name).self.name
                                allies[group[index]] = { oid = 9100 + index, x = spots[index][1], y = spots[index][2] }
                            end
                            local function placed(index, posted)
                                local snap                                 = state(names[index])
                                snap.world.map, snap.world.x, snap.world.y = 1576, spots[index][1], spots[index][2]
                                snap.world.mobs                            = {}
                                snap.group, snap.leader                    = group, group[1]
                                snap.record.memory.ground                  = "흉노족5-"
                                snap.record.memory.commit                  = "흉노족5-"
                                if index == 2 then
                                    snap.record.death = { map = 1576, x = pile[1], y = pile[2], age = 60, left = 1000, money = 0, items = { ["돈"] = 1 } }
                                end
                                snap.party = {}
                                for other, profile in ipairs(posted) do
                                    if other ~= index then
                                        table.insert(snap.party, profile)
                                    end
                                end
                                local bound = facts.bind(select(2, shared()), snap)
                                bound.ally  = function(name)
                                    return allies[name]
                                end
                                return snap, bound
                            end
                            local posted = {}
                            for _ = 1, 2 do
                                local next = {}
                                for index in ipairs(names) do
                                    next[index] = party.profile(placed(index, posted))
                                end
                                posted = next
                            end
                            local snap, bound   = placed(who, posted)
                            local found, walked = tree.run(require("brain.trees.main"), snap, bound)
                            local action        = found ~= nil and found.action or {}
                            local dest          = action.dest or {}
                            return table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via), dest
                        end
                        local seen      = facts.bind(select(2, shared()), state("warrior4"))
                        local ox, oy    = open_ground(seen, 1576)
                        local near      = { { ox + 1, oy }, { ox + 2, oy }, { ox + 1, oy + 1 } }
                        local apart     = { { ox + 1, oy }, { ox + 30, oy + 20 }, { ox + 1, oy + 1 } }
                        local far       = { 32, 34 }
                        local led, dest = scene(near, far, 1)
                        local alone     = scene(apart, far, 1)
                        local behind    = scene(near, far, 2)
                        local close     = scene(near, { ox + 4, oy }, 2)
                        return
                            string.find(led, "to_corpse", 1, true) ~= nil and dest.x == far[1] and dest.y == far[2] and string.find(alone, "to_corpse", 1, true) == nil and
                            string.find(behind, "go_back", 1, true) == nil and string.find(close, "go_back", 1, true) ~= nil,
                            string.format("led=%s dest=%s,%s alone=%s behind=%s close=%s", led, tostring(dest.x),
                                tostring(dest.y), alone, behind, close)
                    end),
                    case("a 진선 left alone among 흉노 with its 검성 fallen flees no fight it cannot win while it can cast 부활, and does without 부활", function()
                        local function path(mana, learned)
                            local snap, bound                          = state("poet4b")
                            local w                                    = state("warrior4")
                            snap.self.max_hp, snap.self.max_mp         = 752400, 1172808
                            snap.world.map, snap.world.x, snap.world.y = 1575, 19, 21
                            w.world.map, w.world.x, w.world.y          = 1575, 22, 18
                            snap.self.hp, snap.self.mp                 = 437264, mana
                            w.self.ghost, w.self.hp                    = true, 0
                            if learned == false then
                                local kept = {}
                                for _, spell in ipairs(snap.spells or {}) do
                                    if spell.name ~= "부활" then
                                        table.insert(kept, spell)
                                    end
                                end
                                snap.spells = kept
                            end
                            local spots = { { "흉노전사", 22, 20 }, { "흉노평민", 19, 17 }, { "흉노평민", 22, 22 }, { "흉노평민", 20, 20 }, { "흉노전사", 20, 21 }, { "흉노전사", 22, 19 }, { "흉노전사", 19, 28 } }
                            snap.world.mobs = {}
                            for index, spot in ipairs(spots) do
                                table.insert(snap.world.mobs, mob_named(spot[1], spot[2], spot[3], 970 + index))
                            end
                            snap.self.struck                                     = 100
                            snap.group, snap.leader                              = { w.self.name, snap.self.name },
                                w.self.name
                            w.group, w.leader                                    = snap.group, snap.leader
                            snap.record.memory.ground, snap.record.memory.commit = "흉노족5-", "흉노족5-"
                            w.record.memory.ground, w.record.memory.commit       = "흉노족5-", "흉노족5-"
                            snap.party                                           = { party.profile(w, bound, nil) }
                            local found, walked                                  = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            return table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via)
                        end
                        local able, none = path(339780), path(339780, false)
                        return string.find(able, "flee", 1, true) == nil and string.find(none, "FATAL", 1, true) ~= nil,
                            string.format("able=%s none=%s", able, none)
                    end),
                    case("a poet raised with 50 hp beside its rogue at a tenth of its bar among 일본밀정 makes itself safe first, by 공력증강 first where its bar is short of the rest, and is weighed as ever once it stood steady or, its pile picked up, once it stands a blow", function()
                        local raise = require("brain.policies.raise")
                        local function raised(mana, rising)
                            local snap, bound                                    = state("poet99")
                            local mate                                           = state("rogue99")
                            snap.world.map, snap.world.x, snap.world.y           = 243, 1, 10
                            mate.world.map, mate.world.x, mate.world.y           = 243, 3, 13
                            snap.self.hp                                         = 50
                            snap.self.mp                                         = mana
                            mate.self.hp                                         = math.floor(mate.self.max_hp * 0.1)
                            snap.record.death                                    = { map = 243, x = 1, y = 10, age = 5, left = 1000, money = 0, items = {} }
                            snap.record.memory.rising                            = rising
                            snap.world.mobs                                      = {
                                mob_named("일본밀정'검", 3, 10, 501),
                                mob_named("일본밀정'수", 1, 12, 502),
                                mob_named("일본밀정'유", 3, 14, 503),
                                mob_named("일본밀정'검", 4, 13, 504),
                            }
                            snap.group, snap.leader                              = { mate.self.name, snap.self.name },
                                mate.self.name
                            mate.group, mate.leader                              = snap.group, snap.leader
                            snap.record.memory.ground, snap.record.memory.commit = "부여비밀세작의집", "부여비밀세작의집"
                            snap.party                                           = { party.profile(mate, bound, nil) }
                            bound.ally                                           = function(name)
                                return name == mate.self.name and { oid = 9001, x = 3, y = 13, percent = 10 } or nil
                            end
                            local found, walked                                  = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                            local action                                         = found ~= nil and found.action or {}
                            local path                                           = table.concat(walked or {}, ">") .. ">" .. tostring(found and found.via)
                            return path, action, snap, bound
                        end
                        local full, act            = raised(math.floor(state("poet99").self.max_mp * 0.76), true)
                        local short, shorted       = raised(60, true)
                        local steady, settled      = raised(math.floor(state("poet99").self.max_mp * 0.76), nil)
                        local ghost, bound         = select(3, raised(60, nil))
                        ghost.self.ghost           = true
                        local fell                 = raise.rising(ghost, bound)
                        ghost.self.ghost           = false
                        ghost.record.memory.rising = true
                        local low                  = raise.rising(ghost, bound)
                        ghost.self.hp              = ghost.self.max_hp
                        local up                   = raise.rising(ghost, bound)
                        ghost.self.hp              = 50
                        ghost.record.death         = nil
                        local buried               = raise.rising(ghost, bound)
                        ghost.self.hp              = math.floor(ghost.self.max_hp * 0.9)
                        local stood                = raise.rising(ghost, bound)
                        return
                            string.find(full, "risen", 1, true) ~= nil and act.oid ~= 9001 and string.find(short, "risen", 1, true) ~= nil and
                            string.find(short, "charge", 1, true) ~= nil and string.find(steady, "risen", 1, true) == nil and fell == true and low == true and up == nil and
                            buried == true and stood == nil,
                            string.format("full=%s oid=%s | short=%s | steady=%s oid=%s | fell=%s low=%s up=%s buried=%s stood=%s",
                                full, tostring(act.oid), short, steady, tostring(settled.oid), tostring(fell),
                                tostring(low),
                                tostring(up), tostring(buried), tostring(stood))
                    end),
                    case("a poet with 49 mana beside three 일본밀정 charges its bar back where they stand", function()
                        local snap, bound                                    = state("poet99")
                        local mate                                           = state("rogue99")
                        snap.world.map, snap.world.x, snap.world.y           = 243, 1, 15
                        mate.world.map, mate.world.x, mate.world.y           = 243, 4, 16
                        snap.self.hp                                         = math.floor(snap.self.max_hp * 0.79)
                        snap.self.mp                                         = 49
                        mate.self.hp                                         = math.floor(mate.self.max_hp * 0.5)
                        snap.self.struck                                     = 100
                        snap.world.mobs                                      = {
                            mob_named("일본밀정'검", 0, 15, 501),
                            mob_named("일본밀정'수", 1, 14, 502),
                            mob_named("일본밀정'유", 2, 15, 503),
                            mob_named("일본밀정'검", 1, 17, 504),
                            mob_named("일본밀정'수", 3, 15, 505),
                        }
                        snap.group, snap.leader                              = { mate.self.name, snap.self.name },
                            mate.self.name
                        mate.group, mate.leader                              = snap.group, snap.leader
                        snap.record.memory.ground, snap.record.memory.commit = "부여비밀세작의집", "부여비밀세작의집"
                        snap.party                                           = { party.profile(mate, bound, nil) }
                        bound.ally                                           = function(name)
                            return name == mate.self.name and { oid = 9001, x = 4, y = 16, percent = 50 } or nil
                        end
                        local found, walked                                  = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                        local path                                           = table.concat(walked or {}, ">") ..
                            ">" .. tostring(found and found.via) .. ":" .. tostring(found and found.name)
                        return string.find(path, "charge", 1, true) ~= nil and string.find(path, "flee", 1, true) == nil,
                            string.format("path=%s key=%s", path, tostring(found and found.action and found.action.key))
                    end),
                    case("a fallen poet does not raise itself beside mobs that strike before its heal lands, and waits on its corpse while it has the mana for its raise", function()
                        local raise  = require("brain.policies.raise")
                        local danger = require("brain.policies.danger")
                        local function ghost(mobs, waited, mana)
                            local snap, bound                          = state("poet99")
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            snap.self.ghost                            = true
                            snap.self.hp                               = 0
                            snap.self.mp                               = math.floor(snap.self.max_mp * mana)
                            snap.record.death                          = { map = 494, x = 10, y = 10, age = waited, left = 1000, money = 0, items = {} }
                            for index, spot in ipairs(mobs and { { 11, 10 }, { 10, 11 }, { 10, 9 } } or {}) do
                                table.insert(snap.world.mobs, mob_named("도깨비", spot[1], spot[2], 9200 + index))
                            end
                            return raise.self_cast(snap, bound), raise.wait(snap, bound), danger.revival(snap, bound)
                        end
                        local clear, idle          = ghost(false, 1, 1)
                        local beside, held, shrine = ghost(true, 1, 1)
                        local _, late              = ghost(true, shrine + 10, 1)
                        local _, dry               = ghost(true, 1, 0)
                        return clear ~= nil and beside == nil and held ~= nil and held.kind == ACTION.HOLD and late ~= nil and late.kind == ACTION.HOLD and dry == nil,
                            string.format("clear=%s idle=%s beside=%s held=%s late=%s dry=%s shrine=%.1f",
                                tostring(clear ~= nil),
                                tostring(idle ~= nil), tostring(beside ~= nil), tostring(held and held.kind),
                                tostring(late and late.kind), tostring(dry and dry.kind), shrine)
                    end),
                    case("a poet raises a fallen crewmate that cannot raise itself and leaves one that can to its own raise", function()
                        local raise = require("brain.policies.raise")
                        local function scene(name, mana)
                            local snap, bound                          = state("poet99")
                            local mate                                 = state(name)
                            mate.self.name                             = "fallen"
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            mate.world.map, mate.world.x, mate.world.y = 494, 12, 10
                            mate.self.mp                               = math.floor(mate.self.max_mp * mana)
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost                         = true
                            profile.fallen                             = { map = 494, at = snap.now - 1000 }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                snap.self.name
                            bound.ally                                 = function(who)
                                return who == mate.self.name and { oid = 9100, x = 12, y = 10, percent = 0 } or nil
                            end
                            return raise.cast(snap, bound) ~= nil, raise.promise(snap, bound) ~= nil
                        end
                        local striker, sworn = scene("warrior99", 1)
                        local poet, pledged  = scene("poet99", 1)
                        local dry, owed      = scene("poet99", 0)
                        return striker and sworn and poet == false and pledged == false and dry and owed,
                            string.format("striker=%s/%s poet=%s/%s dry=%s/%s", tostring(striker), tostring(sworn),
                                tostring(poet), tostring(pledged), tostring(dry), tostring(owed))
                    end),
                    case("a crew holds its ground for a fallen poet that raises itself, and leaves one out of mana or off the floor", function()
                        local raise = require("brain.policies.raise")
                        local function scene(mana, map)
                            local snap, bound                                = state("warrior99")
                            local fallen                                     = state("poet99")
                            snap.world.map, snap.world.x, snap.world.y       = 494, 10, 10
                            fallen.world.map, fallen.world.x, fallen.world.y = map, 11, 10
                            fallen.self.mp                                   = math.floor(fallen.self.max_mp * mana)
                            local ghost                                      = party.profile(fallen, bound, nil)
                            ghost.self.ghost                                 = true
                            ghost.fallen                                     = { map = 494, at = snap.now - 1000 }
                            snap.party                                       = { ghost }
                            snap.group, snap.leader                          = { snap.self.name, fallen.self.name },
                                snap.self.name
                            return raise.abandoned(snap, party.members(snap)[1], ghost.fallen)
                        end
                        local able = scene(1, 494)
                        local dry  = scene(0, 494)
                        local gone = scene(1, 493)
                        return able == false and dry == true and gone == true,
                            string.format("able=%s dry=%s gone=%s", tostring(able), tostring(dry), tostring(gone))
                    end),
                    case("a fallen 검성 waits on its corpse for the answer its 진선 has yet to give, and walks once it refuses or with no raiser", function()
                        local raise = require("brain.policies.raise")
                        local function ghost(answer, poet)
                            local snap, bound                          = state("warrior99")
                            local mate                                 = state(poet and "poet99" or "warrior99")
                            mate.self.name                             = "mate"
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            mate.world.map, mate.world.x, mate.world.y = 494, 11, 10
                            snap.self.ghost                            = true
                            snap.record.death                          = { map = 494, x = 10, y = 10, age = 0.1, left = 1000, money = 0, items = {} }
                            local profile                              = party.profile(mate, bound, nil)
                            profile.raising                            = answer ~= nil and answer(snap.self.name, snap.now) or nil
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { snap.self.name, mate.self.name },
                                mate.self.name
                            return raise.wait(snap, bound)
                        end
                        local pending = ghost(nil, true)
                        local refused = ghost(function(name, now)
                            return { name = name, at = now, refused = true }
                        end, true)
                        local none    = ghost(nil, false)
                        return pending ~= nil and pending.kind == ACTION.HOLD and refused == nil and none == nil,
                            string.format("pending=%s refused=%s none=%s", tostring(pending and pending.kind),
                                tostring(refused and refused.kind), tostring(none and none.kind))
                    end),
                    case("a crew holds its ground for a fallen 검성 beside a fallen 진선 that raises itself, and leaves one beside a 진선 out of mana", function()
                        local raise = require("brain.policies.raise")
                        local function scene(mana)
                            local snap, bound                          = state("rogue99")
                            local lead                                 = state("warrior99")
                            local poet                                 = state("poet99")
                            snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                            lead.world.map, lead.world.x, lead.world.y = 494, 11, 10
                            poet.world.map, poet.world.x, poet.world.y = 494, 12, 10
                            poet.self.mp                               = math.floor(poet.self.max_mp * mana)
                            local fallen                               = party.profile(lead, bound, nil)
                            fallen.self.ghost                          = true
                            fallen.fallen                              = { map = 494, at = snap.now - 1000 }
                            local down                                 = party.profile(poet, bound, nil)
                            down.self.ghost                            = true
                            down.fallen                                = { map = 494, at = snap.now - 1000 }
                            snap.party                                 = { fallen, down }
                            snap.group, snap.leader                    = { snap.self.name, lead.self.name, poet.self
                                .name }, lead.self.name
                            return raise.abandoned(snap, party.members(snap)[1], fallen.fallen)
                        end
                        local rising, dry = scene(1), scene(0)
                        return rising == false and dry == true,
                            string.format("rising=%s dry=%s", tostring(rising), tostring(dry))
                    end),
                    case("a fallen 검성 waits for a 진선 that promised without a time yet, as for one that has not answered", function()
                        local raise                                = require("brain.policies.raise")
                        local snap, bound                          = state("warrior99")
                        local mate                                 = state("poet99")
                        mate.self.name                             = "mate"
                        snap.world.map, snap.world.x, snap.world.y = 494, 10, 10
                        mate.world.map, mate.world.x, mate.world.y = 494, 11, 10
                        snap.self.ghost                            = true
                        snap.record.death                          = { map = 494, x = 10, y = 10, age = 0.1, left = 1000, money = 0, items = {} }
                        local profile                              = party.profile(mate, bound, nil)
                        profile.raising                            = { name = snap.self.name, at = snap.now }
                        snap.party                                 = { profile }
                        snap.group, snap.leader                    = { snap.self.name, mate.self.name }, mate.self.name
                        local held                                 = raise.wait(snap, bound)
                        return held ~= nil and held.kind == ACTION.HOLD,
                            string.format("held=%s", tostring(held and held.kind))
                    end),
                    case("a fallen 진선 beside its 검성 whose 백호의희원 is cooling down does not raise itself with 흉노무사 two tiles off that strike before its heals let it stand a blow, and raises with them far off", function()
                        local raise = require("brain.policies.raise")
                        local function ghost(gap)
                            battle.forget()
                            party.forget()
                            local snap, bound                          = state("poet4b")
                            local x, y                                 = open_ground(bound, 1576)
                            snap.world.map, snap.world.x, snap.world.y = 1576, x, y
                            snap.self.ghost                            = true
                            snap.self.hp                               = 0
                            snap.self.mp                               = 285000
                            snap.buff_left                             = { ["백호의희원"] = 100000, ["백호의희원'첨"] = 100000 }
                            snap.record.death                          = { map = 1576, x = x, y = y, age = 1, left = 1000, money = 0, items = {} }
                            local mate                                 = state("warrior4")
                            mate.world.map, mate.world.x, mate.world.y = 1576, x - 3, y
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.group, snap.leader                    = { mate.self.name, snap.self.name },
                                mate.self.name
                            for index, spot in ipairs({ { gap, 0 }, { 0, gap } }) do
                                local mob  = mob_named("흉노무사", x + spot[1], y + spot[2], 600 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, mob)
                            end
                            return raise.self_cast(snap, bound)
                        end
                        local near, far = ghost(2), ghost(7)
                        return near == nil and far ~= nil,
                            string.format("near=%s far=%s", tostring(near and near.kind), tostring(far and far.kind))
                    end),
                    case("a 진선 holds the raise of its 검성 while a 흉노 beside the corpse may strike before its heal, and raises once none is", function()
                        local raise = require("brain.policies.raise")
                        local function scene(beside)
                            battle.forget()
                            party.forget()
                            local snap, bound                          = state("poet4")
                            local mate                                 = state("warrior4")
                            local x, y                                 = open_ground(bound, 1576)
                            snap.world.map, snap.world.x, snap.world.y = 1576, x - 2, y
                            mate.world.map, mate.world.x, mate.world.y = 1576, x, y
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost, profile.self.hp        = true, 0
                            profile.fallen                             = { map = 1576, at = snap.now - 1000 }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { mate.self.name, snap.self.name },
                                mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9100, x = x, y = y, percent = 0 } or nil
                            end
                            if beside then
                                local mob  = mob_named("흉노평민", x + 1, y, 501)
                                mob.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, mob)
                            end
                            local cast = raise.cast(snap, bound)
                            return cast ~= nil and raise.raised(snap, bound, cast) or nil
                        end
                        local held, clear = scene(true), scene(false)
                        return held ~= nil and held < 0 and clear ~= nil and clear > 0,
                            string.format("held=%s clear=%s", tostring(held), tostring(clear))
                    end),
                    case("a ward a crewmate keeps up on me is planned on me on or off and leaves my build as it is, a stranger's is not planned", function()
                        local score = require("brain.policies.score")
                        local stats = spells.spells["무장"].stats.buff_phydef
                        local function warrior(on, crewed)
                            local snap, bound = state("warrior99")
                            if crewed then
                                local mate = state("poet99")
                                snap.party = { party.profile(mate, bound, nil) }
                                snap.group, snap.leader = { snap.self.name, mate.self.name }, snap.self.name
                            end
                            if on then
                                snap.buffs       = { "무장" }
                                snap.self.phydef = (snap.self.phydef or 0) + stats
                            end
                            return snap
                        end
                        local function defence(snap)
                            local rested = score.rested(snap)
                            return (rested.self.phydef or 0) - combat.buffs(rested).phydef
                        end
                        local bare, warded = warrior(false, true), warrior(true, true)
                        local alone, aided = warrior(false, false), warrior(true, false)
                        local kept         = score.signature(bare, "") == score.signature(warded, "") and defence(bare) == defence(warded)
                        local stranger     = score.signature(alone, "") == score.signature(aided, "") and defence(alone) == defence(aided)
                        local planned      = defence(bare) < defence(alone) and score.signature(bare, "") ~= score.signature(alone, "")
                        return kept and stranger and planned,
                            string.format("kept=%s stranger=%s planned=%s defence=%s/%s/%s/%s", tostring(kept),
                                tostring(stranger), tostring(planned), tostring(defence(bare)), tostring(defence(warded)),
                                tostring(defence(alone)), tostring(defence(aided)))
                    end),
                    case("a ward told before or after the numbers that count it leaves my plan as it is", function()
                        local snapshot = require("brain.snapshot")
                        local score    = require("brain.policies.score")
                        local stats    = spells.spells["무장"].stats.buff_phydef
                        local mate     = state("poet99")
                        local function warrior(list, counted, phydef)
                            local snap, bound = state("warrior99")
                            snap.party = { party.profile(mate, bound, nil) }
                            snap.group, snap.leader = { snap.self.name, mate.self.name }, snap.self.name
                            snap.buffs = list
                            snap.self.phydef = snapshot.prowess({
                                phydef = (snap.self.phydef or 0) + phydef,
                                hit = snap.self.hit,
                                dam = snap.self.dam,
                                buffs = list,
                                prowess_buffs = counted
                            }).phydef
                            local rested = score.rested(snap)
                            return (rested.self.phydef or 0) - combat.buffs(rested).phydef
                        end
                        local bare   = warrior({}, {}, 0)
                        local held   = warrior({ "무장" }, { "무장" }, stats)
                        local landed = warrior({ "무장" }, {}, 0)
                        local ended  = warrior({}, { "무장" }, stats)
                        return bare == held and bare == landed and bare == ended,
                            string.format("bare=%s held=%s landed=%s ended=%s", tostring(bare), tostring(held),
                                tostring(landed), tostring(ended))
                    end),
                    case("the 보호 my crew keeps up is on in my plan whether it is on me or not, a stranger's is not", function()
                        local score = require("brain.policies.score")
                        local function warrior(on, crewed)
                            local snap, bound = state("warrior99")
                            if crewed then
                                local mate = state("poet99")
                                snap.party = { party.profile(mate, bound, nil) }
                                snap.group, snap.leader = { snap.self.name, mate.self.name }, snap.self.name
                            end
                            snap.buffs = on and { "보호" } or {}
                            return snap
                        end
                        local function plan(snap)
                            local rested = score.rested(snap)
                            local buffs  = combat.buffs(rested)
                            return string.format("%s/%.1f/%.1f", table.concat(rested.buffs or {}, "+"), buffs.derate,
                                buffs.worn)
                        end
                        local off, on      = plan(warrior(false, true)), plan(warrior(true, true))
                        local alone, aided = plan(warrior(false, false)), plan(warrior(true, false))
                        return off == on and alone == aided and on ~= alone,
                            string.format("off=%s on=%s alone=%s aided=%s", off, on, alone, aided)
                    end),
                    case("what is on me this moment alone is no part of my plan: a guard, a cover, an aura", function()
                        local score = require("brain.policies.score")
                        local function plan(buffs, left)
                            local snap                 = state("poet99")
                            snap.buffs, snap.buff_left = buffs, left
                            local rested               = score.rested(snap)
                            local model                = combat.buffs(rested)
                            return string.format("%s/%.0f/%.0f/%.1f/%.1f/%.1f", table.concat(rested.buffs or {}, "+"),
                                combat.invincible(rested), combat.covered(rested), model.rate, model.skill, model.derate)
                        end
                        local bare  = plan({}, {})
                        local guard = plan({ "금강불체" }, { ["금강불체"] = 8000 })
                        local cover = plan({ "차폐" }, { ["차폐"] = 15000 })
                        local aura  = plan({ "신령지익진", "파력무참진" }, { ["신령지익진"] = 1400, ["파력무참진"] = 1400 })
                        return bare == guard and bare == cover and bare == aura,
                            string.format("bare=%s guard=%s cover=%s aura=%s", bare, guard, cover, aura)
                    end),
                    case("a mage leaves its warrior's wound to the poet beside it, two poets heal it, a mage alone heals it", function()
                        local aid = require("brain.tasks.aid")
                        local function worth(healer, others)
                            local snap, bound                                   = state(healer)
                            local warrior                                       = state("warrior99")
                            snap.world.map, snap.world.x, snap.world.y          = 5375, 9, 6
                            warrior.world.map, warrior.world.x, warrior.world.y = 5375, 9, 4
                            warrior.self.hp                                     = warrior.self.max_hp // 2
                            snap.world.mobs                                     = {}
                            local mates                                         = { warrior }
                            for index, name in ipairs(others) do
                                local mate                                 = state(name)
                                mate.world.map, mate.world.x, mate.world.y = 5375, 8 + index, 5
                                table.insert(mates, mate)
                            end
                            local allies = {}
                            snap.party   = {}
                            snap.group   = { snap.self.name }
                            for index, mate in ipairs(mates) do
                                table.insert(snap.party, party.profile(mate, bound, nil))
                                table.insert(snap.group, mate.self.name)
                                allies[mate.self.name] = {
                                    oid = 9000 + index,
                                    x = mate.world.x,
                                    y = mate.world.y,
                                    percent = 100 * mate.self.hp / mate.self.max_hp
                                }
                            end
                            snap.leader = warrior.self.name
                            bound.ally  = function(name)
                                return allies[name]
                            end
                            return aid.worth("heal")(snap, bound) or 0
                        end
                        local alone  = worth("mage99", {})
                        local beside = worth("mage99", { "poet99" })
                        local poet   = worth("poet99", {})
                        local pair   = worth("poet99", { "poet99b" })
                        return alone > 0 and beside < alone / 2 and pair > poet / 2,
                            string.format("mage alone=%.0f beside poet=%.0f poet alone=%.0f beside poet=%.0f", alone,
                                beside, poet, pair)
                    end),
                    case("a vanguard strikes the mob beside it before the one its mage fights", function()
                        local field                                = require("brain.tasks.field")
                        local snap, bound                          = state("warrior99")
                        local mate                                 = state("mage99")
                        snap.world.map, snap.world.x, snap.world.y = 5375, 9, 4
                        mate.world.map, mate.world.x, mate.world.y = 5375, 10, 5
                        local beside                               = mob_named("흑해골", 9, 3, 901)
                        local fought                               = mob_named("흑해골", 9, 6, 902)
                        beside.attack, fought.attack               = "AGGRESSIVE", "AGGRESSIVE"
                        snap.world.mobs                            = { beside, fought }
                        mate.world.mobs                            = { beside, fought }
                        snap.party                                 = { party.profile(mate, bound, nil) }
                        snap.party[1].task                         = "AID"
                        snap.party[1].battle                       = { map = 5375, oid = 902 }
                        snap.party[1].dealt                        = { ["902"] = { damage = 100000, map = 5375, at = 0, since = 0 } }
                        snap.group                                 = { snap.self.name, mate.self.name }
                        snap.leader                                = snap.self.name
                        bound.ally                                 = function(name)
                            return name == mate.self.name and { oid = 9001, x = 10, y = 5, percent = 100 } or nil
                        end
                        local found                                = field.target(snap, bound, { "흑해골" })
                        return found ~= nil and found.mob.oid == 901,
                            string.format("prey=%s", tostring(found and found.mob.oid))
                    end),
                    case("a mage's poison posts as threat the hp its ticks will take", function()
                        local aid         = require("brain.tasks.aid")
                        local snap, bound = state("mage99")
                        local mate        = state("warrior99")
                        local kept        = {}
                        for _, learned in ipairs(snap.spells) do
                            if learned.name == "중독" then
                                table.insert(kept, learned)
                            end
                        end
                        snap.spells                                = kept
                        snap.world.map, snap.world.x, snap.world.y = 5375, 9, 6
                        mate.world.map, mate.world.x, mate.world.y = 5375, 9, 4
                        local mob                                  = mob_named("흑해골", 9, 5, 901)
                        mob.attack                                 = "AGGRESSIVE"
                        snap.world.mobs                            = { mob }
                        mate.world.mobs                            = { mob }
                        snap.party                                 = { party.profile(mate, bound, nil) }
                        snap.party[1].task                         = "FIELD"
                        snap.party[1].battle                       = { map = 5375, oid = 901 }
                        snap.group                                 = { snap.self.name, mate.self.name }
                        snap.leader                                = mate.self.name
                        bound.ally                                 = function(name)
                            return name == mate.self.name and { oid = 9001, x = 9, y = 4, percent = 100 } or nil
                        end
                        local found                                = aid.offer("debuff")(snap, bound)
                        local kept_                                = found ~= nil and require("brain.policies.battle").tally({}, found.oid, found, "DONE", 0, 5375) or {}
                        local entry                                = kept_[tostring(found ~= nil and found.oid or 0)]
                        return found ~= nil and (found.ticks or 0) > 0 and entry ~= nil and entry.damage == found.ticks,
                            string.format("key=%s ticks=%s posted=%s", tostring(found and found.key),
                                tostring(found and found.ticks), tostring(entry and entry.damage))
                    end),
                    case("a member making way off its crewmate's landing never steps onto a door", function()
                        local together                             = require("brain.trees.together")
                        local snap, bound                          = state("rogue99")
                        local mate                                 = state("mage99")
                        snap.world.map, snap.world.x, snap.world.y = 30, 3, 12
                        mate.world.map, mate.world.x, mate.world.y = 22, 47, 150
                        local profile                              = party.profile(mate, bound, nil)
                        profile.heading                            = { 30 }
                        profile.task                               = "FIELD"
                        snap.party                                 = { profile }
                        snap.group, snap.leader                    = { snap.self.name, mate.self.name }, snap.self.name
                        local found                                = require("brain.tree").run(together.make_way, snap,
                            bound)
                        local dest                                 = found ~= nil and found.action ~= nil and found.action.dest or nil
                        local door                                 = dest ~= nil and bound.warp(30, dest.x, dest.y) == true
                        return dest ~= nil and door == false,
                            string.format("dest=%s,%s door=%s", tostring(dest and dest.x), tostring(dest and dest.y),
                                tostring(door))
                    end),
                    case("the regroup after a flight ends once any crewmate is back in, the vanguard as much as the leader", function()
                        local function leader(back)
                            local snap, bound          = state("mage99")
                            local mate                 = state("mage99b")
                            local profile              = party.profile(mate, bound, nil)
                            profile.joined             = back and snap.now or snap.now - 60000
                            snap.party                 = { profile }
                            snap.group, snap.leader    = { snap.self.name, mate.self.name }, snap.self.name
                            snap.record.memory.fleeing = { at = snap.now - 30000, map = 5235 }
                            snap.record.memory.joined  = snap.now - 60000
                            return party.regrouping(snap)
                        end
                        local waiting, over = leader(false), leader(true)
                        return waiting == true and over == false,
                            string.format("waiting=%s over=%s", tostring(waiting), tostring(over))
                    end),
                    case("a die roll is counted at the odds seen from the data's odds as one first try", function()
                        local snap               = state("poet99")
                        local first              = combat.rolled(snap, "금강불체", 0.3)
                        local rolls              = combat.tallied(nil, "금강불체", true)
                        rolls                    = combat.tallied(rolls, "금강불체", false)
                        snap.record.memory.rolls = rolls
                        local seen               = combat.rolled(snap, "금강불체", 0.3)
                        return math.abs(first - 0.3) < 1e-9 and math.abs(seen - 1.3 / 3) < 1e-9 and rolls["금강불체"].tries == 2 and rolls["금강불체"].hits == 1,
                            string.format("first=%.3f seen=%.3f", first, seen)
                    end),
                    case("at 99 gear has a worth to read and is pending only while it would be walked for", function()
                        local outfit = require("brain.tasks.outfit")
                        local learn  = require("brain.tasks.learn")
                        local rows   = {}
                        local passed = true
                        for _, name in ipairs({ "warrior99", "rogue99", "poet99", "warrior93" }) do
                            local snap, bound = state(name)
                            snap.world.map, snap.world.x, snap.world.y = 22, 16, 103
                            if outfit.has_plan(snap, bound) then
                                local worth = outfit.value(snap, bound)
                                passed      = passed and worth == worth and worth > -math.huge and worth < math.huge
                                table.insert(rows, string.format("%s=%s", name, tostring(worth)))
                            end
                            passed = passed and (outfit.pending(snap, bound) == nil or outfit.ready(snap, bound))
                            passed = passed and (learn.pending(snap, bound) == nil or learn.ready(snap, bound))
                        end
                        return passed, table.concat(rows, ",")
                    end),
                    case("a group is judged only at the servicing of a lap it walked whole, and breaks up when one of it is gone", function()
                        local part                        = require("brain.tasks.part")
                        local snap, bound                 = state("warrior99")
                        local names                       = { snap.self.name, "poet", "rogue" }
                        snap.group                        = { table.unpack(names) }
                        snap.leader                       = snap.self.name
                        local memory                      = snap.record.memory
                        memory.joined, memory.joined_crew = 100, { table.unpack(names) }
                        memory.servicing                  = { at = 200, leave = true, group = { table.unpack(names) } }
                        local errand                      = part.lapped(snap)
                        memory.servicing.lapped           = true
                        local lapped                      = part.lapped(snap)
                        local whole                       = part.dissolved(snap)
                        snap.group                        = { snap.self.name, "poet" }
                        local broken                      = part.dissolved(snap)
                        memory.joined_crew                = { snap.self.name, "poet" }
                        local joined_late                 = part.lapped(snap)
                        memory.joined_crew                = { table.unpack(names) }
                        memory.joined                     = 300
                        local before                      = part.lapped(snap)
                        local detail                      = string.format("errand=%s lapped=%s whole=%s broken=%s late=%s before=%s",
                            tostring(errand), tostring(lapped), tostring(whole), tostring(broken), tostring(joined_late),
                            tostring(before))
                        return errand == false and lapped and whole == false and broken and joined_late == false and before == false, detail
                    end),
                    case("promo3 crews pick grounds and report top ranks", function()
                        local score = require("brain.policies.score")
                        local function crew_of(names)
                            local lead, bound = state(names[1])
                            lead.world.map, lead.world.x, lead.world.y = 22, 16, 103
                            lead.party, lead.group = {}, { lead.self.name }
                            local members = { lead }
                            for i = 2, #names do
                                local mate = state(names[i])
                                mate.world.map, mate.world.x, mate.world.y = 22, 16, 103
                                table.insert(lead.party, party.profile(mate, bound, nil))
                                table.insert(lead.group, mate.self.name)
                                table.insert(members, mate)
                            end
                            lead.leader = lead.self.name
                            return members, bound
                        end
                        local crews = {
                            { "wrpp", { "warrior3", "rogue3", "poet3", "poet3b" } },
                            { "wpm", { "warrior3", "poet3", "mage3" } },
                            { "trio", { "warrior3", "rogue3", "poet3" } },
                            { "wm", { "warrior3", "mage3b" } },
                            { "rm", { "rogue3", "mage3" } },
                            { "mm", { "mage3", "mage3b" } },
                        }
                        local watch = {
                            "부여비밀세작의집", "동부여물망동", "평양성흉가", "흉노족5-", "흉노족", "흑해골굴",
                        }
                        local lines = {}
                        local ok = true
                        for _, crew in ipairs(crews) do
                            local members, bound = crew_of(crew[2])
                            local plan = ground.party(members, bound, "REFILL")
                            local ranked = ground.ranked(members[1], bound)
                            local tops = {}
                            for rank, entry in ipairs(ranked) do
                                if rank > 8 then
                                    break
                                end
                                local name = entry.candidate ~= nil and entry.candidate.bundle ~= nil and entry.candidate.bundle.name or "?"
                                table.insert(tops, string.format("%d:%s:%.0f/%d", rank, name, entry.rate or 0,
                                    entry.finish or 0))
                            end
                            ok = ok and plan ~= nil
                            local able = score.capability(score.rested(members[1]), bound)
                            log("debug", string.format("[unit] promo3 ground %s pick=%s rate=%.0f floors=%s dens=%.3f dps=%.0f/%.0f burst=%.0f heal=%.0f top=%s",
                                crew[1], tostring(plan and plan.name), plan and plan.rate or -1,
                                tostring(plan and #plan.floors), plan and plan.density or -1, able.dps.single,
                                able.dps.melee, able.burst, able.hps.others, table.concat(tops, ",")))
                            local watched = {}
                            for _, name in ipairs(watch) do
                                local held = ground.hold(members, bound, name)
                                local forced = ground.force(members, bound, name)
                                if held ~= nil then
                                    table.insert(watched, string.format("%s:hold=%.0f/%df:force=%.0f/%df:peak=%.0f",
                                        name, held.rate or 0, #held.floors,
                                        forced ~= nil and forced.rate or -1,
                                        forced ~= nil and #forced.floors or 0, held.peak or 0))
                                else
                                    table.insert(watched, string.format("%s:hold=nil:force=%s", name,
                                        forced ~= nil and string.format("%.0f/%df", forced.rate, #forced.floors) or "nil"))
                                end
                            end
                            log("debug", string.format("[unit] promo3 hold %s %s", crew[1],
                                table.concat(watched, " | ")))
                            if plan ~= nil and plan.options ~= nil then
                                local opts = {}
                                for index, option in ipairs(plan.options) do
                                    if index > 12 then
                                        break
                                    end
                                    table.insert(opts, string.format("%s:%.0f/d%.3f/%df", option.name, option.rate,
                                        option.density or 0, #option.floors))
                                end
                                log("debug", string.format("[unit] promo3 options %s %s", crew[1],
                                    table.concat(opts, ",")))
                            end
                            table.insert(lines, string.format("%s=%s/%df", crew[1], tostring(plan and plan.name),
                                plan and #plan.floors or 0))
                        end
                        return ok, table.concat(lines, " ")
                    end),
                    case("초혼비무 and 쇄혼비무 need a clear four-tile lane, not a mob beside me", function()
                        local battle = require("brain.policies.battle")
                        local function aimed(dx, dy, decoy)
                            local snap, bound = state("warrior3")
                            local ox, oy      = open_ground(bound, 1575)
                            local kept        = {}
                            for _, learned in ipairs(snap.spells) do
                                if learned.name == "초혼비무" or learned.name == "쇄혼비무" or learned.name == "어검술" then
                                    table.insert(kept, learned)
                                end
                            end
                            snap.spells                                = kept
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox - 1, oy
                            snap.record.memory.commit                  = "흉노족5-"
                            local poet                                 = state("poet3")
                            poet.world.map, poet.world.x, poet.world.y = 1575, ox - 1, oy - 2
                            snap.party                                 = { party.profile(poet, bound, nil) }
                            snap.group                                 = { snap.self.name, poet.self.name }
                            snap.leader                                = snap.self.name
                            bound.ally                                 = function(name)
                                if name == poet.self.name then
                                    return { oid = 9001, x = ox - 1, y = oy - 2, percent = 100 }
                                end
                                return nil
                            end
                            snap.world.mobs                            = {
                                mob_named("흉노전사", snap.world.x + dx, snap.world.y + dy, 501),
                            }
                            if decoy then
                                table.insert(snap.world.mobs, 1,
                                    mob_named("흉노전사", snap.world.x + 2, snap.world.y + 2, 502))
                            end
                            cursed()(snap)
                            local found = battle.choose(snap, bound, snap.world.mobs[#snap.world.mobs],
                                true)
                            return tostring(found and found.key)
                        end
                        local near   = aimed(1, 0)
                        local far    = aimed(4, 0)
                        local beside = aimed(4, 0, true)
                        return near ~= "초혼비무" and near ~= "쇄혼비무" and (far == "초혼비무" or far == "쇄혼비무") and (beside == "초혼비무" or beside == "쇄혼비무"),
                            string.format("near=%s far=%s beside=%s", near, far, beside)
                    end),
                    case("a warrior goes by the nearest 초혼비무 tile when the strike there beats walking up", function()
                        local battle = require("brain.policies.battle")
                        local function strip(bound)
                            for y = 3, 80 do
                                for x = 3, 80 do
                                    local open = true
                                    for tx = x - 2, x + 6 do
                                        for ty = y - 2, y + 2 do
                                            open = open and bound.floor(1575, tx, ty) ~= false
                                        end
                                    end
                                    if open then
                                        return x, y
                                    end
                                end
                            end
                            return nil, nil
                        end
                        local function via(dx, dy, learned)
                            local snap, bound = state("warrior3")
                            local ox, oy      = strip(bound)
                            local kept        = {}
                            for _, spell in ipairs(snap.spells) do
                                if learned and (spell.name == "초혼비무" or spell.name == "쇄혼비무") or spell.name == "어검술" then
                                    table.insert(kept, spell)
                                end
                            end
                            snap.spells                                = kept
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox, oy
                            snap.record.memory.commit                  = "흉노족5-"
                            local poet                                 = state("poet3")
                            poet.world.map, poet.world.x, poet.world.y = 1575, ox, oy - 2
                            snap.party                                 = { party.profile(poet, bound, nil) }
                            snap.group                                 = { snap.self.name, poet.self.name }
                            snap.leader                                = snap.self.name
                            bound.ally                                 = function(name)
                                if name == poet.self.name then
                                    return { oid = 9001, x = ox, y = oy - 2, percent = 100 }
                                end
                                return nil
                            end
                            snap.world.mobs                            = { mob_named("흉노전사", ox + dx, oy + dy, 501) }
                            cursed()(snap)
                            local found    = battle.target(snap, bound, function()
                                return true
                            end)
                            local tile     = found ~= nil and found.via or nil
                            local approach = found ~= nil and found.choice.approach == true
                            return tile ~= nil and string.format("%d,%d", tile.x - ox, tile.y - oy) or (approach and "walk" or tostring(found and found.choice.key))
                        end
                        local straight = via(6, 0, true)
                        local aside    = via(5, 1, true)
                        local behind   = via(2, 0, true)
                        local corner   = via(3, 2, true)
                        local without  = via(6, 0, false)
                        return straight == "2,0" and aside == "1,1" and behind == "walk" and corner == "-1,2" and without == "walk",
                            string.format("straight=%s aside=%s behind=%s corner=%s without=%s", straight, aside, behind,
                                corner, without)
                    end),
                    case("promo3 battle and heal picks for 3rd profiles", function()
                        local score = require("brain.policies.score")
                        local function pick(name, mob, count, mates)
                            local snap, bound = state(name)
                            snap.party, snap.group = {}, { snap.self.name }
                            for index, mate_name in ipairs(mates or {}) do
                                local mate = state(mate_name)
                                mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + index,
                                    snap.world.y
                                table.insert(snap.party, party.profile(mate, bound, nil))
                                table.insert(snap.group, mate.self.name)
                            end
                            snap.leader = snap.self.name
                            local found = battle.choose(snap, bound, surround(snap, mob, count), true)
                            local mob_model = nil
                            for _, entry in pairs(hunting.mobs) do
                                if entry.name == mob then
                                    mob_model = entry
                                end
                            end
                            local options = combat.options(snap, mob_model or { defense = 0, ward = 0, hp = 10000 })
                            local strikes, offense = {}, {}
                            for _, choice in ipairs(options.strike) do
                                table.insert(strikes, string.format("%s:%.0f", choice.name, choice.damage))
                            end
                            table.sort(strikes, function(a, b)
                                return tonumber(a:match(":(%d+)")) > tonumber(b:match(":(%d+)"))
                            end)
                            for _, choice in ipairs(options.offense) do
                                table.insert(offense, string.format("%s:%.0f", choice.name, choice.damage))
                            end
                            table.sort(offense, function(a, b)
                                return tonumber(a:match(":(%-?%d+)")) > tonumber(b:match(":(%-?%d+)"))
                            end)
                            local able = score.capability(score.rested(snap), bound)
                            local heals = {}
                            for _, choice in ipairs(options.heal) do
                                if choice.others then
                                    table.insert(heals, string.format("%s:%.0f@%d", choice.name, choice.hp, choice.mp))
                                end
                            end
                            table.sort(heals, function(a, b)
                                return tonumber(a:match(":(%d+)")) > tonumber(b:match(":(%d+)"))
                            end)
                            log("debug", string.format("[unit] promo3 skill %s mob=%sx%d pick=%s strike=%s offense=%s heal=%s burst=%.0f",
                                name, mob, count, tostring(found and found.key),
                                table.concat({ strikes[1], strikes[2], strikes[3] }, ","),
                                table.concat({ offense[1], offense[2], offense[3] }, ","),
                                table.concat({ heals[1], heals[2], heals[3] }, ","), able.burst))
                            return found and found.key or "nil"
                        end
                        local warrior = pick("warrior3", "흉노전사", 1, { "poet3" })
                        local rogue = pick("rogue3", "흉노전사", 1, { "poet3" })
                        local mage = pick("mage3", "흉노평민", 1, { "warrior3", "poet3" })
                        local mage_crowd = pick("mage3", "흉노평민", 4, { "mage3b" })
                        local poet = pick("poet3", "흉노전사", 1, { "warrior3" })
                        return warrior ~= "nil" and rogue ~= "nil" and mage ~= "nil",
                            string.format("wa=%s ro=%s ma=%s ma4=%s po=%s", warrior, rogue, mage, mage_crowd, poet)
                    end),
                    case("a 99 crew of four does not settle on a skull cave the respawn wait has capped below a stronger ground", function()
                        local function crew_of(names)
                            local lead, bound = state(names[1])
                            lead.world.map, lead.world.x, lead.world.y = 22, 16, 103
                            lead.party, lead.group = {}, { lead.self.name }
                            local members = { lead }
                            for i = 2, #names do
                                local mate = state(names[i])
                                mate.world.map, mate.world.x, mate.world.y = 22, 16, 103
                                table.insert(lead.party, party.profile(mate, bound, nil))
                                table.insert(lead.group, mate.self.name)
                                table.insert(members, mate)
                            end
                            lead.leader = lead.self.name
                            return members, bound
                        end
                        local members, bound = crew_of({ "warrior99", "rogue99", "poet99", "poet99b" })
                        local plan = ground.party(members, bound, "REFILL")
                        local ghost = ground.hold(members, bound, "흑령굴")
                        local clear = ghost ~= nil and ground.lap(ghost) or 0
                        local refill = 0
                        for _, floor in ipairs(ghost ~= nil and ghost.floors or {}) do
                            if (floor.supply or 0) > 0 and (floor.mobs or 0) > 0 then
                                refill = math.max(refill, floor.mobs / floor.supply)
                            end
                        end
                        local weak = plan ~= nil and (string.find(plan.name, "흑해골", 1, true) ~= nil or string.find(plan.name, "흑령", 1, true) ~= nil)
                        return plan ~= nil and weak ~= true and ghost ~= nil and clear > 0 and clear < refill,
                            string.format("pick=%s rate=%.0f ghost_floors=%s clear=%.1f refill=%.1f",
                                tostring(plan and plan.name),
                                plan and plan.rate or -1, tostring(ghost and #ghost.floors), clear, refill)
                    end),
                    case("a 99 crew of four stops a haunted house where a floor's rate falls to nothing, not where a mob is deadly", function()
                        local hunting = require("brain.data.hunting")
                        local danger  = require("brain.policies.danger")
                        local score   = require("brain.policies.score")
                        local function crew_of(names)
                            local lead, bound = state(names[1])
                            lead.world.map, lead.world.x, lead.world.y = 22, 16, 103
                            lead.party, lead.group = {}, { lead.self.name }
                            local members = { lead }
                            for i = 2, #names do
                                local mate = state(names[i])
                                mate.world.map, mate.world.x, mate.world.y = 22, 16, 103
                                table.insert(lead.party, party.profile(mate, bound, nil))
                                table.insert(lead.group, mate.self.name)
                                table.insert(members, mate)
                            end
                            lead.leader = lead.self.name
                            return members, bound
                        end
                        local members, bound = crew_of({ "warrior99", "rogue99", "poet99", "poet99b" })
                        local haunted = ground.hold(members, bound, "평양성흉가")
                        local bundle = nil
                        for _, entry in ipairs(hunting.bundles) do
                            if entry.name == "평양성흉가" then
                                bundle = entry
                            end
                        end
                        local rested = {}
                        for _, member in ipairs(members) do
                            table.insert(rested, score.rested(member, nil))
                        end
                        local others = {}
                        for i = 2, #rested do
                            table.insert(others, rested[i])
                        end
                        local crew = ground.crew(others, bound)
                        local ability = score.capability(rested[1], bound)
                        local cut = haunted ~= nil and #haunted.floors + 1 or 0
                        local floor = bundle ~= nil and bundle.floors[cut] or nil
                        local result = floor ~= nil and ground.evaluate(rested[1], bound, floor, ability, crew) or nil
                        local deadly = false
                        if floor ~= nil then
                            for _, entry in ipairs(floor.mobs) do
                                local mob = hunting.mobs[entry.id]
                                deadly = deadly or (mob ~= nil and danger.deadly(rested[1], bound, mob, crew or false))
                            end
                        end
                        return haunted ~= nil and #haunted.floors >= 1 and result ~= nil and result.rate <= 0 and deadly == false,
                            string.format("floors=%s cut_rate=%s deadly=%s", tostring(haunted and #haunted.floors),
                                tostring(result and result.rate), tostring(deadly))
                    end),
                    case("a refill plan for a 99 crew of four is the same length from town and from the shop", function()
                        local function crew_at(map, x, y)
                            local lead, bound = state("warrior99")
                            lead.world.map, lead.world.x, lead.world.y = map, x, y
                            lead.party, lead.group = {}, { lead.self.name }
                            local members = { lead }
                            for _, name in ipairs({ "rogue99", "poet99", "poet99b" }) do
                                local mate = state(name)
                                mate.world.map, mate.world.x, mate.world.y = map, x, y
                                table.insert(lead.party, party.profile(mate, bound, nil))
                                table.insert(lead.group, mate.self.name)
                                table.insert(members, mate)
                            end
                            lead.leader = lead.self.name
                            return ground.party(members, bound, "REFILL"), bound, members
                        end
                        local town = crew_at(22, 16, 103)
                        local shop = crew_at(30, 10, 10)
                        return
                            town ~= nil and shop ~= nil and town.name == shop.name and #town.floors == #shop.floors and math.abs(ground.lap(town) - ground.lap(shop)) < 1e-6 and
                            math.abs(town.rate - shop.rate) < 1e-6,
                            string.format("town=%s/%d/%.1f/%.0f shop=%s/%d/%.1f/%.0f", tostring(town and town.name),
                                town and #town.floors or 0, town and ground.lap(town) or -1, town and town.rate or -1,
                                tostring(shop and shop.name), shop and #shop.floors or 0, shop and ground.lap(shop) or -1,
                                shop and shop.rate or -1)
                    end),
                    case("a group keeps off a ground whose standing stock another group already takes, not off one with stock to spare", function()
                        local function planned(claim, claimed)
                            party.forget()
                            local snap, bound = state("warrior93")
                            snap.world.map, snap.world.x, snap.world.y = 22, 16, 103
                            snap.party, snap.group = {}, {}
                            for _, name in ipairs({ "poet94", "mage95" }) do
                                local mate = state(name)
                                mate.now = snap.now
                                mate.world.map, mate.world.x, mate.world.y = 22, 16, 103
                                table.insert(snap.party, party.profile(mate, bound, nil))
                                table.insert(snap.group, mate.self.name)
                            end
                            snap.leader   = snap.self.name
                            bound.demands = function()
                                local taken = {}
                                for map in pairs(claimed or {}) do
                                    taken[map] = claim
                                end
                                return taken
                            end
                            local plan    = party.plan(snap, bound)
                            local posted  = party.profile(snap, bound, nil).plan
                            local first   = posted ~= nil and posted.floors[1] or {}
                            local floors  = {}
                            for _, entry in ipairs(plan ~= nil and plan.floors or {}) do
                                floors[entry.map] = true
                            end
                            local stay = 0
                            local mobs = 0
                            for _, entry in ipairs(plan ~= nil and plan.floors or {}) do
                                stay = stay + ((entry.rate or 0) > 0 and (entry.stock or 0) / entry.rate or 0)
                                mobs = mobs + (entry.mobs or 0)
                            end
                            return plan ~= nil and plan.name or "nil", first.kills, floors,
                                plan ~= nil and plan.rate or 0, stay, mobs
                        end
                        local free, kills, floors, rate, stay, mobs = planned(0, nil)
                        local spare, _, _, kept                     = planned(0.005, floors)
                        local taken                                 = planned(0.3, floors)
                        local share                                 = mobs > 0 and math.min(1, 0.005 * stay / mobs) or 1
                        return free ~= "nil" and kept >= rate * (1 - share) and taken ~= free and type(kills) == "number" and kills > 0,
                            string.format("free=%s spare=%s taken=%s posted kills=%s rate=%.0f kept=%.0f stay=%.1f mobs=%s",
                                free, spare, taken, tostring(kills), rate, kept, stay, tostring(mobs))
                    end),
                    case("a plan made from a copied snapshot with fresh modules is the plan made in place", function()
                        local planner                              = require("brain.planner")
                        local _, mind                              = shared()
                        local snap, bound                          = state("warrior93")
                        snap.world.map, snap.world.x, snap.world.y = 22, 16, 103
                        snap.party, snap.group                     = {}, {}
                        for _, name in ipairs({ "poet94", "mage95" }) do
                            local mate = state(name)
                            mate.world.map, mate.world.x, mate.world.y = 22, 16, 103
                            table.insert(snap.party, party.profile(mate, bound, nil))
                            table.insert(snap.group, mate.self.name)
                        end
                        snap.leader   = snap.self.name
                        local request = planner.plain(snap)
                        local function fresh(body)
                            local kept = {}
                            for name, module in pairs(package.loaded) do
                                if name:sub(1, 6) == "brain." and name:sub(1, 11) ~= "brain.data." then
                                    kept[name]           = module
                                    package.loaded[name] = nil
                                end
                            end
                            local ok, found = pcall(body, require("brain.planner"))
                            for name in pairs(package.loaded) do
                                if name:sub(1, 6) == "brain." and name:sub(1, 11) ~= "brain.data." then
                                    package.loaded[name] = nil
                                end
                            end
                            for name, module in pairs(kept) do
                                package.loaded[name] = module
                            end
                            if ok == false then
                                error(found, 0)
                            end
                            return found
                        end
                        local ok, here, copied = pcall(function()
                            local made = fresh(function(module)
                                return module.plain(module.compute(snap, module.bind(mind, snap)))
                            end)
                            return made, fresh(function(module)
                                return module.run(mind, request)
                            end)
                        end)
                        if ok == false then
                            return false, tostring(here)
                        end
                        local function differ(left, right, path)
                            if type(left) ~= type(right) then
                                return path .. " " .. tostring(left) .. " ~= " .. tostring(right)
                            elseif type(left) ~= "table" then
                                return left ~= right and path .. " " .. tostring(left) .. " ~= " .. tostring(right) or nil
                            end
                            for key, entry in pairs(left) do
                                local found = differ(entry, right[key], path .. "." .. tostring(key))
                                if found ~= nil then
                                    return found
                                end
                            end
                            for key, entry in pairs(right) do
                                if left[key] == nil then
                                    return path .. "." .. tostring(key) .. " only in the copy " .. tostring(entry)
                                end
                            end
                            return nil
                        end
                        local found = differ(here, copied, "result")
                        return here.plan ~= nil and found == nil,
                            string.format("plan=%s difference=%s", tostring(here.plan and here.plan.name),
                                tostring(found))
                    end),
                    case("a bot leaves a ground somebody hunts for an empty one, and one far from town for one near it", function()
                        local ground        = require("brain.policies.ground")
                        local first, bound0 = state("warrior63")
                        local chosen        = ground.choose(first, bound0)
                        local held          = {}
                        for _, floor in ipairs(chosen ~= nil and chosen.floors or {}) do
                            held[floor.map] = true
                        end
                        local taken, bound1                     = state("warrior63")
                        bound1.demands                          = function()
                            local taken = {}
                            for map in pairs(held) do
                                taken[map] = 100
                            end
                            return taken
                        end
                        local other                             = ground.choose(taken, bound1)
                        local far, bound2                       = state("warrior63")
                        local measured                          = bound2.path
                        bound2.path                             = function(goal, perilous, shunned, from)
                            if from ~= nil and held[from.map] and from.x == 0 and from.y == 0 then
                                return { cost = 100000 }
                            end
                            return measured(goal, perilous, shunned, from)
                        end
                        local loaded                            = package.loaded["brain.policies.ground"]
                        package.loaded["brain.policies.ground"] = nil
                        local elsewhere                         = require("brain.policies.ground")
                        package.loaded["brain.policies.ground"] = loaded
                        local away                              = elsewhere.choose(far, bound2)
                        return chosen ~= nil and other ~= nil and away ~= nil and other.name ~= chosen.name and away.name ~= chosen.name,
                            string.format("chosen=%s held=%s far=%s", tostring(chosen and chosen.name),
                                tostring(other and other.name), tostring(away and away.name))
                    end),
                    case("a ground I emptied comes back as its floors regrow, from the same ranking", function()
                        local ground       = require("brain.policies.ground")
                        local fresh, bound = state("warrior63")
                        local chosen       = ground.choose(fresh, bound)
                        local dry          = {}
                        for _, bundle in ipairs(hunting.bundles) do
                            for _, floor in ipairs(chosen ~= nil and bundle.name == chosen.name and bundle.floors or {}) do
                                dry[tostring(floor.map)] = fresh.now
                            end
                        end
                        local function after(seconds)
                            local snap, query      = state("warrior63")
                            snap.now               = fresh.now + seconds * 1000
                            snap.record.memory.dry = dry
                            local found            = ground.choose(snap, query)
                            return found ~= nil and found.name or "nil", ground.ranked(snap, query)
                        end
                        local emptied, before = after(0)
                        local regrown, later  = after(36000)
                        return chosen ~= nil and emptied ~= chosen.name and regrown == chosen.name and before == later,
                            string.format("chosen=%s emptied=%s regrown=%s same=%s", tostring(chosen and chosen.name),
                                emptied, regrown, tostring(before == later))
                    end),
                    case("a bot's plan is kept over a plan made after it, and walked on under its own id", function()
                        local snap, bound = state("warrior93")
                        local me          = snap.self.name
                        local steps       = { { x = 30, y = 27 }, { x = 30, y = 28 } }
                        bound.direct(me,
                            { id = "early", map = 22, steps = steps, done = 1, made = 100, members = { me } })
                        bound.direct(me, { id = "late", map = 22, steps = steps, done = 1, made = 200, members = { me } })
                        local kept = (bound.directed(me) or {}).id
                        bound.direct(me,
                            { id = "early", map = 22, steps = steps, done = 2, made = 100, members = { me } })
                        local walked = (bound.directed(me) or {}).done
                        bound.direct(me, nil)
                        bound.direct(me, { id = "late", map = 22, steps = steps, done = 1, made = 200, members = { me } })
                        local fresh = (bound.directed(me) or {}).id
                        bound.direct(me, nil)
                        return kept == "early" and walked == 2 and fresh == "late",
                            string.format("kept=%s walked=%s fresh=%s", tostring(kept), tostring(walked), tostring(fresh))
                    end),
                    case("a walk stopped at a bot already moved by a plan waits for that plan instead of making another", function()
                        local traffic = require("brain.policies.traffic")
                        local function untangled(planned)
                            local snap, bound                          = state("warrior93")
                            local me                                   = snap.self.name
                            local other                                = "untangle-peer"
                            snap.world.map, snap.world.x, snap.world.y = 22, 30, 27
                            snap.world.mobs, snap.world.occupied       = {}, {}
                            bound.roster                               = function()
                                return { { name = other, profile = { self = { ghost = false }, world = { map = 22, x = 30, y = 28 } } } }
                            end
                            bound.ally                                 = function(name)
                                return name == other and { oid = 9002, x = 30, y = 28 } or nil
                            end
                            if planned then
                                bound.direct(other,
                                    {
                                        id = "first",
                                        map = 22,
                                        steps = { { x = 30, y = 28 }, { x = 31, y = 28 } },
                                        done = 1,
                                        made = snap.now,
                                        members = { other }
                                    })
                            end
                            local made   = traffic.untangle(nil, nil, snap, bound, { range = 0 },
                                { x = 30, y = 28, gx = 30, gy = 29 })
                            local theirs = (bound.directed(other) or {}).id
                            local mine   = bound.directed(me)
                            bound.direct(other, nil)
                            bound.direct(me, nil)
                            return made, theirs, mine ~= nil
                        end
                        local free, freed, joined  = untangled(false)
                        local held, kept, intruded = untangled(true)
                        return free == true and joined and held == false and kept == "first" and intruded == false,
                            string.format("free=%s freed=%s joined=%s held=%s kept=%s intruded=%s", tostring(free),
                                tostring(freed), tostring(joined), tostring(held), tostring(kept), tostring(intruded))
                    end),
                    case("the bot my walk stopped at joins the plan though a healer that stands, steps out and I step in, and any other standing healer is left", function()
                        local traffic = require("brain.policies.traffic")
                        local function untangled(mob)
                            local snap, bound                          = state("rogue99")
                            local me                                   = snap.self.name
                            local other, third                         = "untangle-peer", "untangle-third"
                            snap.world.map, snap.world.x, snap.world.y = 2367, 19, 25
                            snap.world.mobs                            = { mob_named("일본밀정'검", 17, 25, 9) }
                            snap.world.occupied                        = { { x = 17, y = 25 } }
                            local heals                                = { { slot = 1, name = "생명의기원" } }
                            bound.roster                               = function()
                                return {
                                    { name = other, profile = { self = { ghost = false }, world = { map = 2367, x = 18, y = 25 }, spells = heals } },
                                    { name = third, profile = { self = { ghost = false }, world = { map = 2367, x = 21, y = 25 }, spells = heals } },
                                }
                            end
                            bound.ally                                 = function(name)
                                return name == other and { oid = 9002, x = 18, y = 25 } or name == third and { oid = 9003, x = 21, y = 25 } or nil
                            end
                            local made                                 = traffic.untangle(nil, nil, snap, bound,
                                { range = 1, mob = mob },
                                { x = 18, y = 25, gx = 17, gy = 25 })
                            local theirs                               = bound.directed(other)
                            local mine                                 = bound.directed(me)
                            local left                                 = bound.directed(third) == nil
                            bound.direct(other, nil)
                            bound.direct(me, nil)
                            bound.direct(third, nil)
                            local out   = theirs ~= nil and theirs.steps[#theirs.steps] or {}
                            local reach = mine ~= nil and mine.steps[#mine.steps] or {}
                            return made, out.x, out.y, reach.x, reach.y, left, mine ~= nil and #mine.steps or 0
                        end
                        local made, x, y, mx, my, left, count = untangled(9)
                        local walked, wx, wy                  = untangled(nil)
                        return made == true and x >= 20 and y == 25 and mx == 18 and my == 25 and left and count == 4 and walked == true and wx >= 20 and wy == 25,
                            string.format("made=%s healer=%s,%s me=%s,%s left=%s steps=%d walked=%s healer=%s,%s",
                                tostring(made),
                                tostring(x), tostring(y), tostring(mx), tostring(my), tostring(left), count,
                                tostring(walked),
                                tostring(wx), tostring(wy))
                    end),
                    case("a 전사 whose walk at a 거미 stops at its 도사 at the mouth of a dead end has the 도사 come in behind it and its 도적 take the mouth", function()
                        local traffic = require("brain.policies.traffic")
                        party.forget()
                        local snap, bound                          = state("warrior63")
                        local rogue, rb                            = state("rogue50")
                        local poet, pb                             = state("poet65")
                        local spots                                = { [rogue.self.name] = { 15, 12 }, [poet.self.name] = { 16, 13 } }
                        snap.world.map, snap.world.x, snap.world.y = 416, 15, 13
                        for _, mate in ipairs({ rogue, poet }) do
                            mate.world.map, mate.world.x, mate.world.y = 416, spots[mate.self.name][1],
                                spots[mate.self.name][2]
                            mate.world.mobs, mate.world.occupied       = {}, {}
                        end
                        snap.world.mobs     = { mob_named("거미", 17, 13, 24), mob_named("사마귀랑", 16, 14, 60),
                            mob_named("사마귀", 16, 13, 49) }
                        snap.world.occupied = { { x = 17, y = 13 }, { x = 16, y = 14 }, { x = 16, y = 13 } }
                        snap.group          = { snap.self.name, rogue.self.name, poet.self.name }
                        snap.leader         = snap.self.name
                        snap.party          = { party.profile(rogue, rb, nil), party.profile(poet, pb, nil) }
                        bound.roster        = function()
                            return {
                                { name = rogue.self.name, profile = snap.party[1] },
                                { name = poet.self.name, profile = snap.party[2] },
                            }
                        end
                        bound.ally          = function(name)
                            local at = spots[name]
                            return at ~= nil and { oid = 9001, x = at[1], y = at[2], percent = 100 } or nil
                        end
                        local made          = traffic.untangle(nil, nil, snap, bound, { range = 1, mob = 24 },
                            { x = 16, y = 13, gx = 17, gy = 13 })
                        local function ends(name)
                            local plan = bound.directed(name)
                            local step = plan ~= nil and plan.steps[#plan.steps] or {}
                            bound.direct(name, nil)
                            return string.format("%s,%s", tostring(step.x), tostring(step.y))
                        end
                        local healer, striker, mine = ends(poet.self.name), ends(rogue.self.name), ends(snap.self.name)
                        return made == true and healer == "14,13" and striker == "15,13" and mine == "13,13",
                            string.format("made=%s 도사=%s 도적=%s 전사=%s", tostring(made), healer, striker, mine)
                    end),
                    case("a plan ends on the step that takes my walk onto the tile it stopped at, not at the end of the walk", function()
                        local traffic                              = require("brain.policies.traffic")
                        local snap, bound                          = state("warrior93")
                        local me                                   = snap.self.name
                        local other                                = "untangle-peer"
                        snap.world.map, snap.world.x, snap.world.y = 22, 30, 27
                        snap.world.mobs, snap.world.occupied       = {}, {}
                        bound.roster                               = function()
                            return { { name = other, profile = { self = { ghost = false }, world = { map = 22, x = 30, y = 28 } } } }
                        end
                        bound.ally                                 = function(name)
                            return name == other and { oid = 9002, x = 30, y = 28 } or nil
                        end
                        local made                                 = traffic.untangle(nil, nil, snap, bound,
                            { range = 0 },
                            { x = 30, y = 28, gx = 30, gy = 29 })
                        local mine                                 = bound.directed(me) or { steps = {} }
                        local theirs                               = bound.directed(other) or { steps = {} }
                        bound.direct(other, nil)
                        bound.direct(me, nil)
                        local last = mine.steps[#mine.steps] or {}
                        return made == true and last.x == 30 and last.y == 28 and #mine.steps == #theirs.steps and #mine.steps <= 3,
                            string.format("made=%s last=%s,%s mine=%d theirs=%d", tostring(made), tostring(last.x),
                                tostring(last.y),
                                #mine.steps, #theirs.steps)
                    end),
                    case("a plan is kept however long its steps take, and a step failed since it was made calls it off for every bot of it", function()
                        local traffic = require("brain.policies.traffic")
                        local function kept(age, failed)
                            local snap, bound                          = state("warrior93")
                            local me                                   = snap.self.name
                            local others                               = { "plan-second", "plan-third" }
                            snap.world.map, snap.world.x, snap.world.y = 22, 31, 28
                            snap.now                                   = 100000
                            local members                              = { me, others[1], others[2] }
                            for index, name in ipairs(members) do
                                bound.direct(name, {
                                    id = "t",
                                    map = 22,
                                    steps = { { x = 31, y = 27 + index }, { x = 30, y = 27 + index } },
                                    done = 1,
                                    made = math.floor(snap.now - age),
                                    members = members
                                })
                            end
                            bound.direct("plan-other",
                                {
                                    id = "u",
                                    map = 22,
                                    steps = { { x = 1, y = 1 } },
                                    done = 1,
                                    made = 0,
                                    members = { "plan-other" }
                                })
                            if failed then
                                snap.record.failures.TRAFFIC = {
                                    failures = 1,
                                    duration = 100,
                                    age = 500,
                                    level = snap.self.level,
                                    reason = "OCCUPIED",
                                    map = snap.world.map
                                }
                            end
                            local planned = traffic.planned(snap, bound)
                            local left    = 0
                            for _, name in ipairs(members) do
                                left = left + (bound.directed(name) ~= nil and 1 or 0)
                                bound.direct(name, nil)
                            end
                            local spared = bound.directed("plan-other") ~= nil
                            bound.direct("plan-other", nil)
                            return planned, left, spared
                        end
                        local long, all    = kept(60000, false)
                        local off, none, u = kept(60000, true)
                        return long == true and all == 3 and off == false and none == 0 and u == true,
                            string.format("long=%s kept=%d failed=%s kept=%d other=%s", tostring(long), all,
                                tostring(off), none,
                                tostring(u))
                    end),
                    case("a poet struck on its turn of a plan walks its step before it strikes back, and strikes back while it waits", function()
                        local main = require("brain.trees.main")
                        local function picked(struck, turn)
                            local snap, bound                          = state("poet99")
                            local mate                                 = state("rogue99")
                            local me                                   = snap.self.name
                            local other                                = mate.self.name
                            snap.world.map, snap.world.x, snap.world.y = 422, 14, 10
                            mate.world.map, mate.world.x, mate.world.y = 422, 13, turn and 11 or 10
                            local mob                                  = mob_named("칼든해골", 15, 10, 901)
                            mob.attack                                 = "AGGRESSIVE"
                            snap.world.mobs, snap.world.occupied       = { mob }, { { x = 15, y = 10 } }
                            mate.world.mobs, mate.world.occupied       = { mob }, { { x = 15, y = 10 } }
                            snap.self.struck                           = struck
                            snap.buffs, mate.buffs                     = { "무장", "보호" }, { "무장", "보호" }
                            mate.group, mate.leader                    = { other, me }, other
                            snap.group, snap.leader                    = { other, me }, other
                            mate.party                                 = { party.profile(snap, bound, nil) }
                            snap.party                                 = { party.profile(mate, bound,
                                { task = "FIELD", kind = ACTION.MOVE, dest = { map = 422, x = 15, y = 10, range = 1, mob = 901 } }) }
                            bound.ally                                 = function(name)
                                return name == other and { oid = 9001, x = mate.world.x, y = mate.world.y, percent = 100 } or nil
                            end
                            bound.direct(me, {
                                id = "p",
                                map = 422,
                                steps = { { x = 14, y = 10 }, { x = 13, y = 10 }, { x = 12, y = 10 }, { x = 12, y = 10 } },
                                done = 1,
                                made = snap.now,
                                members = { other, me }
                            })
                            bound.direct(other, {
                                id = "p",
                                map = 422,
                                steps = { { x = 13, y = 10 }, { x = 13, y = 11 }, { x = 13, y = 10 }, { x = 14, y = 10 } },
                                done = turn and 2 or 1,
                                made = snap.now,
                                members = { other, me }
                            })
                            local found = require("brain.tree").run(main, snap, bound)
                            bound.direct(me, nil)
                            bound.direct(other, nil)
                            local action = found ~= nil and found.action or {}
                            return found ~= nil and found.name or "nil", action.kind, (action.dest or {}).x
                        end
                        local calm, walked, to   = picked(nil, true)
                        local hit, stepped, onto = picked(100, true)
                        local held               = picked(100, false)
                        return calm == "TRAFFIC" and walked == ACTION.MOVE and to == 13 and hit == "TRAFFIC" and stepped == ACTION.MOVE and onto == 13 and held == "DEFEND",
                            string.format("calm=%s/%s>%s hit=%s/%s>%s held=%s", calm, tostring(walked), tostring(to), hit,
                                tostring(stepped), tostring(onto), held)
                    end),
                    case("a striker that has to back out of a one-tile way lets its healer out past it and steps back in beside its mob", function()
                        local _, bound = state("poet94")
                        local scenes   = {
                            { 10005, 11, 18, 11, 19, 12, 19, {} },
                            { 10005, 11, 18, 10, 18, 10, 17, { { x = 9, y = 18 } } },
                            { 10009, 13, 25, 14, 25, 15, 25, {} },
                        }
                        local out      = {}
                        local solved   = true
                        for _, scene in ipairs(scenes) do
                            local blocked = { { x = scene[6], y = scene[7] } }
                            for _, tile in ipairs(scene[8]) do
                                table.insert(blocked, tile)
                            end
                            local paths   = bound.untangle(scene[1], {
                                { x = scene[2], y = scene[3], gx = scene[6], gy = scene[7], range = 1, priority = 2 },
                                { x = scene[4], y = scene[5], range = 0, priority = 0 },
                            }, blocked, 64)
                            local striker = paths ~= nil and paths[1][#paths[1]] or {}
                            local healer  = paths ~= nil and paths[2][#paths[2]] or {}
                            local beside  = striker.x ~= nil and math.abs(striker.x - scene[6]) + math.abs(striker.y - scene[7]) == 1
                            local apart   = healer.x ~= nil and (healer.x ~= striker.x or healer.y ~= striker.y) and
                                math.abs(healer.x - scene[6]) + math.abs(healer.y - scene[7]) > 1
                            solved        = solved and beside and apart
                            table.insert(out,
                                string.format("%d: %s,%s %s,%s/%d", scene[1], tostring(striker.x), tostring(striker.y),
                                    tostring(healer.x), tostring(healer.y), paths ~= nil and #paths[1] - 1 or -1))
                        end
                        return solved, table.concat(out, " ")
                    end),
                    case("a walk set off while I was in a plan is not handed to it, a plan made since the walk set off is", function()
                        local traffic = require("brain.policies.traffic")
                        local function handed(made)
                            local snap, bound                          = state("warrior93")
                            local me                                   = snap.self.name
                            local other                                = "untangle-peer"
                            snap.world.map, snap.world.x, snap.world.y = 22, 30, 27
                            snap.world.mobs, snap.world.occupied       = {}, {}
                            bound.roster                               = function()
                                return { { name = other, profile = { self = { ghost = false }, world = { map = 22, x = 30, y = 28 } } } }
                            end
                            bound.ally                                 = function(name)
                                return name == other and { oid = 9002, x = 30, y = 28 } or nil
                            end
                            bound.direct(me, {
                                id = "mine",
                                map = 22,
                                steps = { { x = 30, y = 27 }, { x = 31, y = 27 } },
                                done = 1,
                                made = made,
                                members = { me, other }
                            })
                            local result = traffic.untangle(nil, nil, snap, bound, { range = 0 },
                                { x = 30, y = 28, gx = 30, gy = 29 }, 600)
                            local plan   = (bound.directed(me) or {}).id
                            bound.direct(me, nil)
                            return result, plan
                        end
                        local before, kept = handed(500)
                        local since, held  = handed(700)
                        return before == false and kept == "mine" and since == true and held == "mine",
                            string.format("before=%s kept=%s since=%s held=%s", tostring(before), tostring(kept),
                                tostring(since), tostring(held))
                    end),
                    case("a cast waits out what is left of its cooldown, however short, with a wait that ends", function()
                        local battle     = require("brain.policies.battle")
                        local combat     = require("brain.policies.combat")
                        local snapshot   = require("brain.snapshot")
                        local snap       = state("poet94")
                        local waits      = {}
                        local caster     = {
                            active = function() return true end,
                            watch = function(_, _, oid, timeout)
                                table.insert(waits, { oid = oid, timeout = timeout })
                                return false
                            end,
                        }
                        local take       = snapshot.take
                        snapshot.take    = function() return snap end
                        snap.self.casted = combat.interval() - 0.4
                        battle.cool(caster, {})
                        snap.self.casted = combat.interval()
                        battle.cool(caster, {})
                        snapshot.take = take
                        return #waits == 1 and waits[1].oid == 0 and waits[1].timeout > 0,
                            string.format("waits=%d timeout=%s", #waits, tostring(waits[1] and waits[1].timeout))
                    end),
                    case("a charge is priced on the mana it brings beyond what healing its hp back takes", function()
                        local thirst   = require("brain.policies.thirst")
                        local recovery = require("brain.policies.recovery")
                        local function priced(room)
                            local snap, bound = state("poet94")
                            local each        = math.huge
                            snap.self.mp      = snap.self.max_mp
                            snap.self.hp      = snap.self.max_hp
                            for _, heal in ipairs(combat.options(snap, {}).heal) do
                                each = heal.hp > 0 and math.min(each, heal.mp / heal.hp) or each
                            end
                            local back    = (snap.self.hp - recovery.charged(snap)) * each
                            local short   = state("poet94")
                            short.self.hp = short.self.max_hp
                            short.self.mp = short.self.max_mp - room(back)
                            return thirst.price(short, bound), back, short.self.max_mp
                        end
                        local short, back, bar = priced(function(mana) return mana / 2 end)
                        local wide             = priced(function(mana) return mana * 4 end)
                        return back > 0 and back * 4 < bar and short == math.huge and wide > 0 and wide < math.huge,
                            string.format("back=%.0f bar=%s short=%s wide=%s", back, tostring(bar), tostring(short),
                                tostring(wide))
                    end),
                    case("a hold on a cooldown runs from the look the cooldown was read in, and one already over decides again", function()
                        local decide = require("brain.decide")
                        local first  = decide.first
                        local tick   = clock
                        local now    = 5000000
                        local calls  = 0
                        local hold   = { kind = ACTION.HOLD, pause = 200, revisit = 200 }
                        local short  = { kind = ACTION.HOLD, pause = 20, revisit = 20 }
                        local cast   = { kind = ACTION.CAST, cooling = 5 }
                        local keeper = { stat = function() end }
                        local function named(name)
                            return {
                                name = function() return name end,
                                hp = function() return 100 end,
                                map = function() return 1 end,
                            }
                        end
                        clock        = function() return now end
                        decide.first = function()
                            now = now + 30000
                            return hold, nil
                        end
                        local held   = decide.decide(keeper, named("unit-holder")).revisit
                        now          = now + 70000
                        local woken  = decide.decide(keeper, named("unit-holder")).revisit
                        decide.first = function()
                            calls = calls + 1
                            now   = now + 30000
                            return calls == 1 and short or cast, nil
                        end
                        local again  = decide.decide(keeper, named("unit-hasty"))
                        decide.first = first
                        clock        = tick
                        return held == 170 and woken == 100 and again == cast and calls == 2,
                            string.format("held=%s woken=%s again=%s calls=%d", tostring(held), tostring(woken),
                                tostring(again == cast), calls)
                    end),
                    case("a bot struck strikes the mob in its way when that ends the one behind it sooner than from afar", function()
                        local defend      = require("brain.tasks.defend")
                        local battle      = require("brain.policies.battle")
                        local combat      = require("brain.policies.combat")
                        local aid         = require("brain.tasks.aid")
                        local snap, bound = state("rogue50")
                        local far         = { oid = 71, hp = 4500, ratio = 1 }
                        local near        = { oid = 72, hp = 4500, ratio = 1 }
                        local function struck(worth, damage)
                            local target, propose, outcome, net = battle.target, battle.propose, combat.outcome, aid.net
                            local calls                         = 0
                            battle.target                       = function()
                                calls = calls + 1
                                if calls == 1 then
                                    return { mob = far, distance = 2, choice = { value = worth, damage = damage, time = 333 } }
                                end
                                return { mob = near, distance = 1, choice = { value = 9000, damage = 4500, time = 333 } }
                            end
                            battle.propose                      = function(found) return found.mob.oid end
                            combat.outcome                      = function() return { time = 333 } end
                            aid.net                             = function() return 0 end
                            local ok, picked                    = pcall(defend.strike_back, snap, bound)
                            battle.target, battle.propose       = target, propose
                            combat.outcome, aid.net             = outcome, net
                            if ok == false then
                                error(picked)
                            end
                            return picked
                        end
                        local barred = struck(-100, 280)
                        local drawn  = struck(100, 280)
                        local quick  = struck(-100, 4500)
                        return barred == 72 and drawn == 71 and quick == 71,
                            string.format("barred=%s drawn=%s quick=%s", tostring(barred), tostring(drawn),
                                tostring(quick))
                    end),
                    case("a step of a plan waits for a mob on its tile and fails when it stays, never fighting through", function()
                        local travel                               = require("brain.policies.travel")
                        local battle                               = require("brain.policies.battle")
                        local snapshot                             = require("brain.snapshot")
                        local query                                = require("brain.query")
                        local snap, bound                          = state("poet94")
                        snap.world.map, snap.world.x, snap.world.y = 22, 31, 28
                        local mob                                  = mob_named("도깨비", 30, 28, 901)
                        mob.speed                                  = 600
                        snap.world.mobs, snap.world.occupied       = { mob }, {}
                        local walks, watched, chosen               = 0, 0, 0
                        local walker                               = {
                            active = function() return walks < 4 end,
                            mobs = function() return { mob } end,
                            observe = function() return { pace = snap.pace, now = snap.now } end,
                            expect = function() end,
                            trace = function() end,
                            recall = function() return nil end,
                            remember = function() end,
                            route = function() return nil end,
                            watch = function()
                                watched = watched + 1
                                return false
                            end,
                            walk = function()
                                walks = walks + 1
                                return { type = "OCCUPIED", detail = "MOB", oid = 901, map = 22, x = 30, y = 28, gx = 30, gy = 28 }
                            end,
                        }
                        local bot                                  = {
                            name = function() return snap.self.name end,
                            map = function() return 22 end,
                            position = function() return { 31, 28 } end,
                            hp = function() return snap.self.hp end,
                        }
                        local take, bind                           = snapshot.take, query.bind
                        local choose, vault                        = battle.choose, battle.vault_past
                        snapshot.take                              = function() return snap end
                        query.bind                                 = function() return bound end
                        battle.choose                              = function()
                            chosen = chosen + 1
                            return { survives = true, maneuver = {} }
                        end
                        battle.vault_past                          = function() return false end
                        local ok, arrived, event                   = pcall(travel.go, walker, bot, {
                            map = 22,
                            x = 30,
                            y = 28,
                            range = 0,
                            traffic = "p",
                            placed = true,
                            risky = false,
                            perilous = {},
                            shunned = {}
                        })
                        snapshot.take, query.bind                  = take, bind
                        battle.choose, battle.vault_past           = choose, vault
                        if ok == false then
                            error(arrived)
                        end
                        return arrived == false and event ~= nil and event.type == "OCCUPIED" and walks == 1 and watched == 1 and chosen == 0,
                            string.format("arrived=%s event=%s walks=%d watched=%d chosen=%d", tostring(arrived),
                                tostring(event and event.type), walks, watched, chosen)
                    end),
                    case("two bots heading for each other's tile on open ground get past each other in one plan", function()
                        local snap, bound = state("warrior93")
                        local paths       = bound.untangle(2377, {
                            { x = 7, y = 3, gx = 6, gy = 3, range = 0, priority = 2 },
                            { x = 6, y = 3, gx = 7, gy = 3, range = 0, priority = 1 },
                        }, {}, 64)
                        local lead        = paths ~= nil and paths[1][#paths[1]] or {}
                        local poet        = paths ~= nil and paths[2][#paths[2]] or {}
                        return lead.x == 6 and lead.y == 3 and poet.x == 7 and poet.y == 3,
                            string.format("plan=%s lead=%s,%s poet=%s,%s", tostring(paths ~= nil), tostring(lead.x),
                                tostring(lead.y), tostring(poet.x), tostring(poet.y))
                    end),
                    case("a walk counted to a mob does not cross a warp it is not going to", function()
                        local snap, bound = state("warrior93")
                        local beyond      = bound.steps(10071, 9, 14, { { x = 12, y = 11, range = 1 } })[1]
                        local onto        = bound.steps(10071, 9, 14, { { x = 13, y = 15, range = 0 } })[1]
                        return beyond == false and type(onto) == "number",
                            string.format("beyond=%s onto=%s", tostring(beyond), tostring(onto))
                    end),
                    case("a mob a walk found no way to is not walked at again while it stays on its tile", function()
                        local battle                               = require("brain.policies.battle")
                        local snap, bound                          = state("warrior93")
                        snap.world.map, snap.world.x, snap.world.y = 10071, 9, 14
                        local mob                                  = mob_named("도깨비", 12, 11, 901)
                        local visible                              = { ["901"] = mob }
                        snap.record.memory.unreachable             = battle.unreached(nil, 901, 10071, snap.now, visible)
                        local kept                                 = battle.blocked(snap, mob) ~= nil
                        local moved                                = mob_named("도깨비", 12, 12, 901)
                        local loose                                = battle.blocked(snap, moved) == nil
                        local left                                 = battle.unreached(snap.record.memory.unreachable, 902,
                            10071, snap.now,
                            { ["901"] = moved })
                        return kept and loose and left == nil,
                            string.format("kept=%s loose=%s left=%s", tostring(kept), tostring(loose), tostring(left))
                    end),
                    case("a striker shut in with its healer strikes from where it stands, and still does once a tile beside the healer is free", function()
                        local function picked(layout, struck)
                            return spy_house("W", layout, { 243, 1, 17 }, { 243, 1, 16 }, function(snap, mate)
                                without(snap, "백열장")
                                cursed()(snap)
                                if struck then
                                    snap.self.hp, snap.self.mp, snap.self.struck = 18263, 1196, 100
                                    mate.self.hp                                 = 5000
                                end
                                return { task = "AID", kind = ACTION.CAST }
                            end)
                        end
                        local open = { table.unpack(spy_layouts.sealed, 2) }
                        local out  = {}
                        local held = true
                        for _, struck in ipairs({ true, false }) do
                            local shut = picked(spy_layouts.sealed, struck)
                            local free = picked(open, struck)
                            held       = held and shut.kind ~= nil and shut.kind ~= ACTION.MOVE and free.kind ~= nil and free.kind ~= ACTION.MOVE
                            table.insert(out, string.format("struck=%s shut=%s/%s/%s free=%s/%s>%s,%s", tostring(struck),
                                tostring(shut.task), tostring(shut.kind), tostring(shut.key), tostring(free.task),
                                tostring(free.kind), tostring((free.dest or {}).x), tostring((free.dest or {}).y)))
                        end
                        return held, table.concat(out, " ")
                    end),
                    case("a healer shut in with its striker under its guard makes no way onto a tile past a mob, and steps aside once a tile is free", function()
                        local function picked(layout)
                            return spy_house("P", layout, { 243, 1, 16 }, { 243, 1, 17 }, function(snap, mate)
                                snap.buff_left = snap.buff_left or {}
                                snap.buff_left["금강불체"] = 10000
                                mate.record.memory.spot = { map = 243, x = 1, y = 17, at = mate.now - 2000 }
                                mate.record.memory.blocked = {
                                    detail = "CHARACTER",
                                    at = mate.now - 100,
                                    since = mate.now - 100,
                                    map = 243,
                                    by = { x = 1, y = 16 },
                                    dest = { map = 243, x = 2, y = 16, range = 1 },
                                    goal = { map = 243, x = 2, y = 16 }
                                }
                                return { task = "DEFEND", kind = ACTION.ATTACK }
                            end)
                        end
                        local shut, held  = picked(spy_layouts.sealed)
                        local free, aside = picked({ table.unpack(spy_layouts.sealed, 2) })
                        return shut.kind ~= nil and shut.kind ~= ACTION.MOVE and free.kind == ACTION.MOVE and free.dest.x == 1 and free.dest.y == 15 and
                            string.find(aside, "make_way", 1, true) ~= nil,
                            string.format("shut=%s/%s %s free=%s/%s>%s,%s %s", tostring(shut.task), tostring(shut.kind),
                                held,
                                tostring(free.task), tostring(free.kind), tostring((free.dest or {}).x),
                                tostring((free.dest or {}).y), aside)
                    end),
                    case("a poet struck on its turn of a plan under its guard walks its step in the gap after a cast, heals when none cools and stays off a tile that could end it", function()
                        local function picked(casted, hp, guarded)
                            return spy_house("P", spy_layouts.asked, { 243, 1, 16 }, { 243, 1, 17 },
                                function(snap, mate, bound, mobs)
                                    snap.buff_left = snap.buff_left or {}
                                    snap.buff_left["금강불체"] = guarded and 10000 or nil
                                    snap.self.hp, snap.self.mp, snap.self.struck = hp, 7059, 100
                                    snap.self.casted = casted
                                    mate.self.hp = 19306
                                    local me, name = snap.self.name, mate.self.name
                                    bound.direct(me, {
                                        id = "p",
                                        map = 243,
                                        steps = { { x = 1, y = 16 }, { x = 2, y = 16 } },
                                        done = 1,
                                        made = snap.now,
                                        members = { name, me }
                                    })
                                    bound.direct(name, {
                                        id = "p",
                                        map = 243,
                                        steps = { { x = 1, y = 17 }, { x = 1, y = 16 } },
                                        done = 1,
                                        made = snap.now,
                                        members = { name, me }
                                    })
                                    return { task = "DEFEND", kind = ACTION.MOVE, dest = { map = 243, x = 1, y = 15, range = 1, mob = mobs[13].oid } }
                                end)
                        end
                        local gap   = picked(0, 5891, true)
                        local ready = picked(nil, 5891, true)
                        local low   = picked(0, 1500, false)
                        return
                            gap.task == "TRAFFIC" and gap.kind == ACTION.MOVE and gap.dest.x == 2 and gap.dest.y == 16 and ready.task == "AID" and ready.kind ~= ACTION.MOVE and
                            ready.kind ~= ACTION.HOLD and low.kind == ACTION.HOLD,
                            string.format("gap=%s/%s>%s,%s ready=%s/%s/%s low=%s/%s", tostring(gap.task),
                                tostring(gap.kind),
                                tostring((gap.dest or {}).x), tostring((gap.dest or {}).y), tostring(ready.task),
                                tostring(ready.kind), tostring(ready.key), tostring(low.task), tostring(low.kind))
                    end),
                    case("the vanguard's step off its landing keeps off no mob, and a member landed on its tile takes no place before it steps off", function()
                        local first, way = spy_house("W", spy_layouts.landed, { 243, 1, 17 }, { 242, 26, 10 }, function()
                            return { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { 243 } } }
                        end)
                        local function landed(layout, lead)
                            return spy_house("P", layout, { 243, 1, 17 }, lead, function(snap)
                                snap.self.casted = 0
                                snap.buffs       = { "보호" }
                                return { task = "DEFEND", kind = ACTION.ATTACK }
                            end)
                        end
                        local stacked = landed(spy_layouts.closed, { 243, 1, 17 })
                        local behind  = landed(spy_layouts.landed, { 243, 2, 17 })
                        local warned  = first.dest ~= nil and first.dest.threats
                        return
                            first.kind == ACTION.MOVE and string.find(way, "make_way", 1, true) ~= nil and type(warned) == "table" and #warned == 0 and stacked.kind == ACTION.HOLD and
                            behind.kind == ACTION.MOVE,
                            string.format("first=%s/%s>%s,%s threats=%s %s stacked=%s/%s behind=%s/%s>%s,%s",
                                tostring(first.task),
                                tostring(first.kind), tostring((first.dest or {}).x), tostring((first.dest or {}).y),
                                type(warned) == "table" and tostring(#warned) or tostring(warned), way,
                                tostring(stacked.task), tostring(stacked.kind), tostring(behind.task),
                                tostring(behind.kind),
                                tostring((behind.dest or {}).x), tostring((behind.dest or {}).y))
                    end),
                    case("a plan is underway for the bot it moves until it is walked or called off, however long that takes", function()
                        local traffic     = require("brain.policies.traffic")
                        local snap, bound = state("warrior99")
                        local me          = snap.self.name
                        snap.world.map    = 243
                        local none        = traffic.underway(snap, bound)
                        bound.direct(me, {
                            id = "p",
                            map = 243,
                            steps = { { x = 1, y = 17 }, { x = 1, y = 16 } },
                            done = 1,
                            made = snap.now,
                            members = { me }
                        })
                        local live = traffic.underway(snap, bound)
                        snap.now   = snap.now + 60000
                        local long = traffic.underway(snap, bound)
                        bound.direct(me, nil)
                        local over = traffic.underway(snap, bound)
                        return none == false and live == true and long == true and over == false,
                            string.format("none=%s live=%s long=%s over=%s", tostring(none), tostring(live),
                                tostring(long),
                                tostring(over))
                    end),
                    case("a poet about to charge pours what is left in its bar into its striker first, and charges at once when the striker's bar is full", function()
                        local _, first = pouring("poet4", "warrior3", 0.0005, 0.2)
                        local _, full  = pouring("poet4", "warrior3", 0.0005, 1)
                        return first.task == "AID" and first.key == "공력주입" and first.oid == 9001 and full.task == "REST" and full.key ~= "공력주입",
                            string.format("first=%s/%s full=%s/%s", tostring(first.task), tostring(first.key),
                                tostring(full.task), tostring(full.kind))
                    end),
                    case("a pour goes where the striker's bar has room for it, not into a bar nearly full", function()
                        local low  = pouring("poet4", "warrior3", 0.05, 0.2)
                        local high = pouring("poet4", "warrior3", 0.05, 0.92)
                        return low ~= nil and low.key == "공력주입" and high == nil,
                            string.format("low=%s high=%s", tostring(low and low.key), tostring(high and high.key))
                    end),
                    case("a rogue whose strike spends all its mana is poured nothing, one that casts 백호검무 in its place is", function()
                        local drained       = pouring("poet99", "rogue99", 0.05, 0.01)
                        local kept, _, snap = pouring("poet4", "rogue3", 0.05, 0.2)
                        local member        = party.members(snap)[1]
                        local spends        = recovery.draining((state("rogue99")))
                        return drained == nil and kept ~= nil and kept.key == "공력주입" and spends and recovery.draining(member) == false,
                            string.format("drained=%s kept=%s rogue99=%s rogue3=%s", tostring(drained and drained.key),
                                tostring(kept and kept.key), tostring(spends), tostring(recovery.draining(member)))
                    end),
                    case("a striker beside a poet that pours keeps no mana back for the fights ahead, and one alone or one that charges does", function()
                        local striker, bound   = state("warrior3")
                        local poet, seen       = state("poet4")
                        local alone            = recovery.frugal((state("warrior3")))
                        striker.world.map      = 1554
                        poet.world.map         = 1554
                        striker.group          = { striker.self.name, poet.self.name }
                        striker.leader         = striker.self.name
                        striker.party          = { party.profile(poet, seen, nil) }
                        poet.group, poet.party = striker.group, { party.profile(striker, bound, nil) }
                        local beside           = recovery.frugal(striker)
                        local charger          = recovery.frugal(poet)
                        return alone == false and beside and charger == false and recovery.ceiling(striker) == striker.self.max_mp,
                            string.format("alone=%s beside=%s charger=%s ceiling=%s", tostring(alone), tostring(beside),
                                tostring(charger), tostring(recovery.ceiling(striker)))
                    end),
                    case("a 검황's fight strikes with 백호참 at one mob, a few or a crowd: 포효검황 is its plan's to cast, not the fight's", function()
                        local crowd       = { { "흉노평민", 1, 0 }, { "흉노평민", 3, -2 }, { "흉노평민", -3, 2 }, { "흉노평민", 4, 3 },
                            { "흉노평민", -4, -3 }, { "흉노평민", 0, 5 }, { "흉노평민", 5, -1 }, { "흉노평민", -2, -4 } }
                        local one         = crowded("warrior3", { crowd[1] }, cursed())
                        local few         = crowded("warrior3", { crowd[1], crowd[2], crowd[3], crowd[4] }, cursed())
                        local many, swept = crowded("warrior3", crowd, cursed())
                        return one == "백호참" and few == "백호참" and many == "백호참" and swept == 0,
                            string.format("one=%s few=%s many=%s/%d", one, few, many, swept)
                    end),
                    case("어검술 strikes the mobs in its cone and 백호참 a mob alone", function()
                        local alone       = crowded("warrior3", { { "흉노평민", 1, 0 } }, cursed())
                        local pair, swept = crowded("warrior3", { { "흉노평민", 1, 0 }, { "흉노평민", 2, 1 } }, cursed())
                        local beside      = crowded("warrior3", { { "흉노평민", 1, 0 }, { "흉노평민", 1, 1 } }, cursed())
                        return alone == "백호참" and pair == "어검술" and swept == 1 and beside == "백호참",
                            string.format("alone=%s pair=%s/%d beside=%s", alone, pair, swept, beside)
                    end),
                    case("a 검성 sweeps a wide cone with 극'백호참, and its fight casts no 혈겁만파 at a crowd around it", function()
                        local wide, cone  = crowded("warrior4", { { "흉노평민", 1, 0 }, { "흉노평민", 2, -1 }, { "흉노평민", 2, 1 },
                            { "흉노평민", 3, -2 }, { "흉노평민", 3, 0 }, { "흉노평민", 3, 2 } }, cursed())
                        local round, held = crowded("warrior4", { { "흉노평민", 1, 0 }, { "흉노평민", 3, -2 }, { "흉노평민", -3, 2 },
                            { "흉노평민", 4, 3 }, { "흉노평민", -4, -3 }, { "흉노평민", 0, 5 }, { "흉노평민", 5, -1 },
                            { "흉노평민", -2, -4 } }, cursed())
                        local alone       = crowded("warrior4", { { "흉노평민", 1, 0 } }, cursed())
                        return wide == "극'백호참" and cone == 5 and round ~= "혈겁만파" and round ~= "포효검황" and held < 7 and alone == "백호참",
                            string.format("wide=%s/%d round=%s/%d alone=%s", wide, cone, round, held, alone)
                    end),
                    case("a strike is weighed as before where no cast is held: both cooling, or one not worth a swing at a mob alone", function()
                        local far     = { { "흉노평민", 3, -2 }, { "흉노평민", -3, 2 }, { "흉노평민", 4, 3 }, { "흉노평민", -4, -3 },
                            { "흉노평민", 0, 5 }, { "흉노평민", 5, -1 }, { "흉노평민", -2, -4 } }
                        local cooling = crowded("warrior4", far, cursed(function(snap)
                            snap.self.hp   = math.floor(snap.self.max_hp * 0.5)
                            snap.buff_left = { ["포효검황"] = 100000, ["혈겁만파"] = 100000 }
                        end))
                        local alone   = crowded("warrior4", { { "흉노평민", 1, 0 } }, cursed(function(snap)
                            snap.self.hp   = math.floor(snap.self.max_hp * 0.5)
                            snap.buff_left = { ["포효검황"] = 100000 }
                        end))
                        return cooling == "백호참" and alone == "백호참", string.format("cooling=%s alone=%s", cooling, alone)
                    end),
                    case("a 검성 at 80% of its bar casts 백호참 at once at a 흉노평민 alone, and with two more of them at its sides", function()
                        local function picked(spots)
                            return (crowded("warrior4", spots, cursed(function(snap)
                                snap.self.hp   = math.floor(snap.self.max_hp * 0.8)
                                snap.buff_left = { ["포효검황"] = 100000, ["혈겁만파"] = 100000 }
                            end)))
                        end
                        local alone = picked({ { "흉노평민", 1, 0 } })
                        local beset = picked({ { "흉노평민", 1, 0 }, { "흉노평민", 0, 1 }, { "흉노평민", 0, -1 } })
                        return alone == "백호참" and beset == "백호참", string.format("alone=%s beset=%s", alone, beset)
                    end),
                    case("a 검성 beside its two 진선 casts 백호참 at once at the one 흉노평민 on it from a third, half and two thirds of its bar", function()
                        local out, all = {}, true
                        for _, share in ipairs({ 0.35, 0.5, 0.65 }) do
                            local key = crowded("warrior4", { { "흉노평민", 1, 0 } }, cursed(function(snap)
                                snap.self.hp             = math.floor(snap.self.max_hp * share)
                                snap.world.mobs[1].ratio = 0.39
                                snap.buff_left           = { ["포효검황"] = 100000, ["혈겁만파"] = 100000, ["극'백호참"] = 100000 }
                            end))
                            all       = all and key == "백호참"
                            table.insert(out, string.format("%.2f=%s", share, key))
                        end
                        return all, table.concat(out, " ")
                    end),
                    case("a 검성 at half its bar shut in by four 흉노 ends the one its 백호참 kills where the kill opens its way out, and holds it where a 흉노전사 stands behind that one", function()
                        local function picked(shut)
                            local spots = { { "흉노평민", 1, 0 }, { "흉노전사", -1, 0 }, { "흉노전사", 0, 1 }, { "흉노전사", 0, -1 } }
                            if shut then
                                table.insert(spots, { "흉노전사", 2, 0 })
                            end
                            return (crowded("warrior4", spots, cursed(function(snap)
                                snap.self.hp             = math.floor(snap.self.max_hp * 0.5)
                                snap.world.mobs[1].ratio = 0.12
                                snap.buff_left           = { ["포효검황"] = 100000, ["혈겁만파"] = 100000, ["극'백호참"] = 100000 }
                            end)))
                        end
                        local open, shut = picked(false), picked(true)
                        return open == "백호참" and shut == "SWING", string.format("open=%s shut=%s", open, shut)
                    end),
                    case("with three 흉노전사 a step from its side a 검성 holds the strike that would leave it under two volleys of them, not the one that leaves it above", function()
                        local function weighed(gap)
                            data.trace         = true
                            local key, _, best = crowded("warrior4",
                                { { "흉노전사", 1, 0 }, { "흉노전사", 0, gap }, { "흉노전사", 0, -gap }, { "흉노전사", -gap, 0 } },
                                uncursing(function(snap)
                                    snap.self.hp   = math.floor(snap.self.max_hp * 0.6)
                                    snap.buff_left = { ["포효검황"] = 100000, ["혈겁만파"] = 100000 }
                                end))
                            data.trace         = false
                            local found        = { key = key }
                            for _, rival in ipairs(best ~= nil and best.rivals or {}) do
                                found[rival.key] = rival.value
                            end
                            return found
                        end
                        local near, far = weighed(2), weighed(6)
                        return near.key == "백호참" and near["어검술"] < near.SWING and near["백호참"] > near.SWING and far["어검술"] > 0,
                            string.format("near=%s %.0f/%.0f/%.0f far=%.0f/%.0f", near.key, near["어검술"], near["백호참"],
                                near.SWING,
                                far["어검술"], far.SWING)
                    end),
                    case("a 검성 in its fight steps off its mob out of the sight of a 진선 that can follow, and keeps to the sight of a 진선 that cannot move and of another striker", function()
                        local kite = require("brain.tasks.kite")
                        local function parted(who, held, gap)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("warrior4")
                            snap.world.map, snap.world.x, snap.world.y = 1554, 24, 20
                            snap.world.occupied                        = {}
                            snap.buffs                                 = buffed(snap)
                            local mate, seen                           = state(who)
                            mate.world.map, mate.world.x, mate.world.y = 1554, 24 + gap, 20
                            mate.buffs                                 = buffed(mate)
                            local posted                               = party.profile(mate, seen, { task = "AID" })
                            posted.pinned                              = held == "pinned" or nil
                            posted.walled                              = held == "walled" or nil
                            snap.party                                 = { posted }
                            snap.group                                 = { snap.self.name, mate.self.name }
                            snap.leader                                = snap.self.name
                            bound.ally                                 = function(asked)
                                return asked == mate.self.name and { oid = 9001, x = mate.world.x, y = mate.world.y, percent = 100 } or nil
                            end
                            for index, spot in ipairs({ { "흉노전사", 24, 19 }, { "흉노평민", 26, 20 } }) do
                                local mob  = mob_named(spot[1], spot[2], spot[3], 500 + index)
                                mob.attack = "AGGRESSIVE"
                                mob.acted  = snap.now
                                table.insert(snap.world.mobs, mob)
                                table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                            end
                            snap.self.struck = 100
                            snap.self.hp     = math.floor(snap.self.max_hp * 0.3)
                            local step       = kite.answer(snap, bound)
                            local dest       = step ~= nil and (step.after ~= nil and step.after.dest or step.dest) or nil
                            return dest ~= nil and math.abs(dest.x - mate.world.x) or -1
                        end
                        local sight         = data.sight.x
                        local free, pinned  = parted("poet4", nil, sight), parted("poet4", "pinned", sight)
                        local walled        = parted("poet4", "walled", sight)
                        local inside        = parted("poet4", "pinned", sight - 1)
                        local striker, near = parted("rogue99", nil, sight), parted("rogue99", nil, sight - 1)
                        local kept          = function(gap)
                            return gap >= 0 and gap <= sight
                        end
                        return kept(pinned) and kept(walled) and kept(striker),
                            string.format("free=%d pinned=%d walled=%d inside=%d striker=%d near=%d sight=%d", free,
                                pinned, walled, inside, striker, near, sight)
                    end),
                    case("the leash holds no step off the mob a 검성 fights, and holds its walk to that tile away from its fight", function()
                        local gather = require("brain.tasks.gather")
                        local walk   = require("brain.policies.walk")
                        battle.forget()
                        party.forget()
                        decide.forget()
                        local snap, bound                          = state("warrior4")
                        snap.world.map, snap.world.x, snap.world.y = 1554, 24, 20
                        snap.world.occupied                        = {}
                        snap.buffs                                 = buffed(snap)
                        local mate, seen                           = state("poet4")
                        mate.world.map, mate.world.x, mate.world.y = 1554, 24 + data.sight.x, 20
                        mate.buffs                                 = buffed(mate)
                        snap.party                                 = { party.profile(mate, seen, { task = "AID" }) }
                        snap.group                                 = { snap.self.name, mate.self.name }
                        snap.leader                                = snap.self.name
                        bound.ally                                 = function(asked)
                            return asked == mate.self.name and { oid = 9001, x = mate.world.x, y = mate.world.y, percent = 100 } or nil
                        end
                        for index, spot in ipairs({ { "흉노전사", 24, 19 }, { "흉노평민", 26, 20 } }) do
                            local mob  = mob_named(spot[1], spot[2], spot[3], 500 + index)
                            mob.attack = "AGGRESSIVE"
                            table.insert(snap.world.mobs, mob)
                            table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                        end
                        snap.record.memory.ground = "흉노족4-"
                        snap.record.memory.commit = "흉노족4-"
                        snap.self.struck          = 100
                        snap.self.hp              = math.floor(snap.self.max_hp * 0.3)
                        local step                = gather.step_off(snap, bound)
                        local dest                = step ~= nil and step.dest or {}
                        local free                = step ~= nil and walk.leash(snap, bound, "FIELD", step)
                        local bare                = {
                            kind = ACTION.MOVE,
                            dest = { map = snap.world.map, x = dest.x, y = dest.y, range = 0 },
                        }
                        local held                = dest.x ~= nil and walk.leash(snap, bound, "FIELD", bare)
                        return step ~= nil and dest.engaged == true and free == nil and type(held) == "number" and held <= 0,
                            string.format("step=%s,%s engaged=%s free=%s held=%s", tostring(dest.x), tostring(dest.y),
                                tostring(dest.engaged), tostring(free), tostring(held))
                    end),
                    case("a 검성 under three 흉노전사 its 진선 cannot heal it past at once counts on their 부활 once the mobs have left it, and on none where they have no mana for it", function()
                        local raise = require("brain.policies.raise")
                        local function soon(share)
                            local found = "unset"
                            crowded("warrior4", { { "흉노전사", 1, 0 }, { "흉노전사", 0, -1 }, { "흉노전사", 0, 1 } }, function(snap)
                                for _, member in ipairs(snap.party) do
                                    member.self.mp = math.floor((member.self.max_mp or 0) * share)
                                end
                                snap.self.hp = math.floor(snap.self.max_hp * 0.13)
                                found        = raise.soonest(snap, snap)
                            end)
                            return found
                        end
                        local low, none = soon(0.01), soon(0)
                        return type(low) == "number" and low < 10 and none == nil,
                            string.format("low=%s none=%s", tostring(low), tostring(none))
                    end),
                    case("a 검성 whose 진선 have both fallen counts on the 부활 they bring once they have raised themselves, and on none where they kept no mana", function()
                        local raise = require("brain.policies.raise")
                        local function soon(share)
                            local found = "unset"
                            crowded("warrior4", { { "흉노전사", 1, 0 }, { "흉노전사", 0, -1 }, { "흉노전사", 0, 1 } }, function(snap)
                                for _, member in ipairs(snap.party) do
                                    member.self.ghost = true
                                    member.self.hp    = 0
                                    member.self.mp    = math.floor((member.self.max_mp or 0) * share)
                                end
                                snap.self.hp = math.floor(snap.self.max_hp * 0.13)
                                found        = raise.soonest(snap, snap)
                            end)
                            return found
                        end
                        local able, none = soon(1), soon(0)
                        return type(able) == "number" and able < 10 and none == nil,
                            string.format("able=%s none=%s", tostring(able), tostring(none))
                    end),
                    case("a 검성 counts on the raise of 진선 too frail to last the mobs it leaves them while they keep the mana to raise themselves first, and on none with the mana for one raise", function()
                        local raise = require("brain.policies.raise")
                        local function soon(mana, hp)
                            local snap = beset(1, 0.13)
                            for _, member in ipairs(snap.party) do
                                member.self.hp = hp or member.self.hp
                                member.self.mp = mana or member.self.mp
                            end
                            return raise.soonest(snap, snap)
                        end
                        local frail, stood = soon(10000, 100), soon(10000, nil)
                        local lone, hale   = soon(599, 100), soon(599, nil)
                        return type(frail) == "number" and type(stood) == "number" and frail > stood and lone == nil and type(hale) == "number",
                            string.format("frail=%s stood=%s lone=%s hale=%s", tostring(frail), tostring(stood),
                                tostring(lone),
                                tostring(hale))
                    end),
                    case("a 진선 with no room to step off casts 차폐 at more 흉노 coming for it than its crew ends within it", function()
                        local many, cast = covering(6, true, false)
                        local few        = covering(2, true, false)
                        local open       = covering(6, false, false)
                        local none       = covering(0, true, false)
                        local dry, short = covering(6, true, false, 0.00005)
                        return many > 0 and cast and few < 0 and open > 0 and none == -math.huge and dry > 0 and short == false,
                            string.format("many=%.0f/%s few=%.0f open=%s none=%s dry=%.0f/%s", many, tostring(cast), few,
                                tostring(open), tostring(none), dry, tostring(short))
                    end),
                    case("a 진선 casts 차폐 ahead of six 흉노전사 that come for it with room to step off, at its full mana as at a quarter of it, and not ahead of two", function()
                        local ahead, cast = covering(6, false, false, 0.25, nil, "흉노전사")
                        local few         = covering(2, false, false, 0.25, nil, "흉노전사")
                        local full        = covering(6, false, false, nil, nil, "흉노전사")
                        return ahead > 0 and cast and few < 0 and full > 0,
                            string.format("ahead=%.0f/%s few=%s full=%s", ahead, tostring(cast), tostring(few),
                                tostring(full))
                    end),
                    case("a 도사 short of mana on 24,7 of 사마귀굴 414 casts no 차폐 at the mobs behind the walls west of it, 45 steps and more by the way round", function()
                        battle.forget()
                        party.forget()
                        decide.forget()
                        local cover      = require("brain.tasks.cover")
                        local lead, seen = state("warrior63")
                        local poet       = (state("poet65"))
                        local rogue      = (state("rogue50"))
                        local team       = { lead, poet, rogue }
                        local names      = { lead.self.name, poet.self.name, rogue.self.name }
                        local spots      = { { 23, 4 }, { 24, 7 }, { 23, 5 } }
                        for index, member in ipairs(team) do
                            member.world.map, member.world.x, member.world.y = 414, spots[index][1], spots[index][2]
                            member.world.mobs, member.world.occupied         = {}, {}
                            member.buffs                                     = buffed(member)
                            member.group                                     = names
                            member.leader                                    = lead.self.name
                            member.record.memory.commit                      = "사마귀굴"
                        end
                        poet.self.mp = 339
                        local views  = { seen, facts.bind(select(2, shared()), poet), facts.bind(select(2, shared()),
                            rogue) }
                        local idle   = { task = "FIELD", kind = ACTION.HOLD }
                        lead.party   = { party.profile(poet, views[2], idle), party.profile(rogue, views[3], idle) }
                        local plan   = party.plan(lead, seen)
                        local me     = {}
                        for key, entry in pairs(poet) do
                            me[key] = entry
                        end
                        local bound          = facts.bind(select(2, shared()), me)
                        me.party             = { party.profile(lead, seen, idle), party.profile(rogue, views[3], idle) }
                        me.party[1].plan     = plan
                        me.party[1].vanguard = lead.self.name
                        me.world.mobs        = {}
                        me.world.occupied    = {}
                        for index, spot in ipairs({ { "거미", 23, 14 }, { "거미", 17, 6 }, { "거미", 16, 5 }, { "거미랑", 21, 12 },
                            { "거미", 22, 11 }, { "거미", 23, 13 }, { "거미", 22, 14 }, { "거미", 18, 9 }, { "거미랑", 20, 11 },
                            { "거미랑", 19, 10 }, { "사마귀", 23, 12 }, { "사마귀", 19, 11 }, { "사마귀", 22, 12 }, { "사마귀랑", 17, 7 },
                            { "사마귀랑", 16, 7 }, { "사마귀랑", 17, 5 }, { "사마귀랑", 16, 14 } }) do
                            local mob  = mob_named(spot[1], spot[2], spot[3], 700 + index)
                            mob.attack = "AGGRESSIVE"
                            table.insert(me.world.mobs, mob)
                            table.insert(me.world.occupied, { x = mob.x, y = mob.y })
                        end
                        local worth = cover.off_way(me) and cover.alone(me) and cover.worth(me, bound) or -math.huge
                        return plan ~= nil and worth == -math.huge,
                            string.format("plan=%s worth=%s", tostring(plan ~= nil), tostring(worth))
                    end),
                    case("a 진선 with two 흉노전사 beside it already casts no 차폐 ahead of six more that come for it, as it does with none beside it", function()
                        local free = covering(6, false, false, nil, nil, "흉노전사")
                        local held = covering(6, false, false, nil, nil, "흉노전사", 2)
                        return free > 0 and held < 0, string.format("free=%.0f held=%s", free, tostring(held))
                    end),
                    case("a 진선 diagonal to its 검성 weighs 차폐 by the blows the two tiles they share spare the 검성 of four 흉노전사 coming for it, one straight beside it by none", function()
                        local function worth(spot, lead)
                            return (covering(6, false, false, nil, nil, "흉노전사", nil, { spot = spot, lead = lead }))
                        end
                        local diagonal, straight = worth({ -1, 1 }, 4) - worth({ -1, 1 }, 0),
                            worth({ -1, 0 }, 4) - worth({ -1, 0 }, 0)
                        return diagonal > 0 and diagonal > straight,
                            string.format("diagonal=%.0f straight=%.0f", diagonal, straight)
                    end),
                    case("a 도적 whose walk stops at its 도사 under 차폐 is given no plan, and one that has the 도사 step aside without it", function()
                        local traffic = require("brain.policies.traffic")
                        local function planned(covered)
                            party.forget()
                            local snap, bound                          = state("rogue50")
                            local poet, pb                             = state("poet65")
                            snap.world.map, snap.world.x, snap.world.y = 416, 15, 13
                            poet.world.map, poet.world.x, poet.world.y = 416, 16, 13
                            poet.world.mobs, poet.world.occupied       = {}, {}
                            if covered then
                                poet.buffs = { "차폐" }
                            end
                            snap.world.mobs     = { mob_named("사마귀랑", 16, 14, 53) }
                            snap.world.occupied = { { x = 16, y = 14 }, { x = 16, y = 13 } }
                            snap.group          = { snap.self.name, poet.self.name }
                            snap.leader         = snap.self.name
                            snap.party          = { party.profile(poet, pb, nil) }
                            bound.roster        = function()
                                return { { name = poet.self.name, profile = snap.party[1] } }
                            end
                            bound.ally          = function(name)
                                return name == poet.self.name and { oid = 9001, x = 16, y = 13, percent = 100 } or nil
                            end
                            local made          = traffic.untangle(nil, nil, snap, bound, { range = 1, mob = 53 },
                                { x = 16, y = 13, gx = 16, gy = 14 })
                            for _, name in ipairs(snap.group) do
                                bound.direct(name, nil)
                            end
                            return made
                        end
                        local free, held = planned(false), planned(true)
                        return free == true and held == false,
                            string.format("free=%s held=%s", tostring(free), tostring(held))
                    end),
                    case("a 진선 weighs the wait of 차폐 by the fight within its screen, not by 흉노전사 beside its 검성 out of it", function()
                        local base   = covering(3, false, false, nil, nil, "흉노전사")
                        local beyond = covering(3, false, false, nil, nil, "흉노전사", nil, { far = 3 })
                        return math.abs(beyond - base) <= math.abs(base) * 0.01,
                            string.format("base=%.0f beyond=%.0f", base, beyond)
                    end),
                    case("a 진선 standing where a crewmate's walk is stopped does not cast 차폐", function()
                        local free = covering(6, true, false)
                        local held = covering(6, true, true)
                        return free > 0 and held == -math.huge, string.format("free=%.0f held=%s", free, tostring(held))
                    end),
                    case("a 진선 on the tile a 흉노평민 stands on does not cast 차폐, whatever comes for it", function()
                        local free   = covering(6, true, false)
                        local shared = covering(6, true, false, nil, true)
                        return free > 0 and shared == -math.huge,
                            string.format("free=%.0f shared=%s", free, tostring(shared))
                    end),
                    case("under 차폐 a mob comes beside me no sooner than it ends, and no walk is proposed", function()
                        battle.forget()
                        local snap      = state("poet4")
                        local mob       = mob_named("흉노평민", snap.world.x + 3, snap.world.y, 501)
                        mob.attack      = "AGGRESSIVE"
                        snap.world.mobs = { mob }
                        local open      = battle.arrivals(snap, true)[1]
                        battle.forget()
                        local shut, bound = state("poet4")
                        shut.world.mobs   = { mob }
                        shut.buff_left    = { ["차폐"] = 15000 }
                        local late        = battle.arrivals(shut, true)[1]
                        local tree        = require("brain.tree")
                        local walk        = tree.act("FIELD", function()
                            return { kind = ACTION.MOVE, dest = { map = shut.world.map, x = shut.world.x + 1, y = shut.world.y } }
                        end, "walk")
                        local rooted      = tree.run(walk, shut, bound)
                        local free        = tree.run(walk, snap, bound)
                        return open ~= nil and late ~= nil and open.at < 15000 and late.at == 15000 and rooted == nil and free ~= nil,
                            string.format("open=%s late=%s rooted=%s free=%s", tostring(open and open.at),
                                tostring(late and late.at),
                                tostring(rooted ~= nil), tostring(free ~= nil))
                    end),
                    case("under 차폐 a 진선 between two 흉노평민 takes no step before a cast or between casts, as it does without it", function()
                        local gather = require("brain.tasks.gather")
                        local function stepping(shut)
                            battle.forget()
                            party.forget()
                            local snap, bound                          = state("poet4")
                            local ox, oy                               = open_ground(bound, 1575)
                            local lead, seen                           = state("warrior3")
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox + 1, oy
                            lead.world.map, lead.world.x, lead.world.y = 1575, ox + 3, oy + 2
                            local west                                 = mob_named("흉노평민", ox, oy, 901)
                            local east                                 = mob_named("흉노평민", ox + 2, oy, 902)
                            west.attack, east.attack                   = "AGGRESSIVE", "AGGRESSIVE"
                            snap.world.mobs, lead.world.mobs           = { west, east }, { west, east }
                            snap.self.hp                               = math.floor(snap.self.max_hp * 0.5)
                            snap.self.struck                           = 0
                            snap.buff_left                             = shut and { ["차폐"] = 15000 } or {}
                            snap.record.memory.ground                  = "흉노족5-"
                            snap.record.memory.commit                  = "흉노족5-"
                            local names                                = { lead.self.name, snap.self.name }
                            snap.group, snap.leader                    = names, names[1]
                            lead.group, lead.leader                    = names, names[1]
                            snap.party                                 = { party.profile(lead, seen, { task = "FIELD" }) }
                            return gather.step_off(snap, bound) ~= nil, gather.step_first(snap, bound) ~= nil,
                                gather.closer(snap, bound, combat.interval()) ~= nil
                        end
                        local off, first, gap    = stepping(false)
                        local held, before, idle = stepping(true)
                        return off and first and gap and held == false and before == false and idle == false,
                            string.format("free=%s/%s/%s shut=%s/%s/%s", tostring(off), tostring(first), tostring(gap),
                                tostring(held), tostring(before), tostring(idle))
                    end),
                    case("a 검성 short of hp is filled by its 진선 at the way to the next floor, and leads them over a cast after", function()
                        local short = mustered("lead", 0.54, 1, true)
                        local poet  = mustered("poet", 0.54, 1, true)
                        local full  = mustered("lead", 1, 1, true)
                        return short.ready == false and short.crossed == nil and poet.heal ~= nil and poet.aimed and full.ready and full.held and full.crossed == 1577,
                            string.format("short=%s/%s poet=%s/%s full=%s/%s/%s", tostring(short.ready),
                                tostring(short.crossed), tostring(poet.heal), tostring(poet.aimed), tostring(full.ready),
                                tostring(full.held), tostring(full.crossed))
                    end),
                    case("진선 short of mana charge at the way to the next floor while their 검성 waits for them", function()
                        local lead  = mustered("lead", 1, 0.02, true)
                        local poet  = mustered("poet", 1, 0.02, true)
                        local empty = mustered("poet", 1, 0, true)
                        local full  = mustered("poet", 1, 1, true)
                        return
                            lead.ready == false and lead.crossed == nil and string.find(lead.path, "next_floor", 1, true) ~= nil and poet.thirsts and poet.dry == false and
                            empty.thirsts and empty.dry and full.thirsts == false and full.heal == nil,
                            string.format("lead=%s/%s/%s poet=%s/%s empty=%s/%s full=%s/%s", tostring(lead.ready),
                                tostring(lead.crossed), lead.path, tostring(poet.thirsts), tostring(poet.dry),
                                tostring(empty.thirsts), tostring(empty.dry), tostring(full.thirsts), tostring(full.heal))
                    end),
                    case("a crew with nothing to fill itself with at the way to its next floor is as ready as it gets", function()
                        local bare = mustered("lead", 0.54, 0, false)
                        local poet = mustered("poet", 0.54, 0, false)
                        return bare.ready and bare.heal == nil and poet.thirsts == false and poet.heal == nil,
                            string.format("bare=%s/%s poet=%s/%s", tostring(bare.ready), tostring(bare.heal),
                                tostring(poet.thirsts), tostring(poet.heal))
                    end),
                    case("a 검성 waiting at the way to its next floor for a 진선 nine steps off tells its wait, and the 진선 walks to it", function()
                        local function waited(who, told)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local muster = require("brain.tasks.muster")
                            muster.forget()
                            local lead, seen = state("warrior4")
                            local poets      = { (state("poet4")), (state("poet4b")) }
                            local team       = { lead, poets[1], poets[2] }
                            local names      = { lead.self.name, poets[1].self.name, poets[2].self.name }
                            lead.world.map   = 1576
                            local exit       = seen.route({ 1577 }).path[1]
                            local near, far  = {}, nil
                            for dx = -3, 3 do
                                for dy = -3, 3 do
                                    local walk = seen.steps(1576, exit.x + dx, exit.y + dy,
                                        { { x = exit.x, y = exit.y, range = 0 } })[1]
                                    if type(walk) == "number" and walk >= 1 and walk <= 3 then
                                        table.insert(near, { x = exit.x + dx, y = exit.y + dy, walk = walk })
                                    end
                                end
                            end
                            table.sort(near, function(left, right)
                                return left.walk < right.walk
                            end)
                            for dx = -12, 12 do
                                for dy = -12, 12 do
                                    local x, y = near[1].x + dx, near[1].y + dy
                                    local walk = x >= 0 and y >= 0 and seen.steps(1576, near[1].x, near[1].y, { { x = x, y = y, range = 0 } })[1] or nil
                                    if type(walk) == "number" and walk >= 9 and (far == nil or walk < far.walk) then
                                        far = { x = x, y = y, walk = walk }
                                    end
                                end
                            end
                            if far == nil or #near < 2 then
                                return { path = "no tile: " .. tostring(far ~= nil) .. "/" .. #near, lead = {} }
                            end
                            local spots = { near[1], near[2], far }
                            local mates = {}
                            for index, member in ipairs(team) do
                                member.world.map, member.world.x, member.world.y = 1576, spots[index].x, spots[index].y
                                member.world.mobs, member.world.occupied         = {}, {}
                                member.buffs                                     = buffed(member)
                                member.group                                     = names
                                member.leader                                    = lead.self.name
                                member.record.memory.commit                      = "흉노족5-"
                                mates[member.self.name]                          = {
                                    oid = 9000 + index,
                                    x = member
                                        .world.x,
                                    y = member.world.y,
                                    percent = 100
                                }
                            end
                            local views            = { seen, facts.bind(select(2, shared()), poets[1]), facts.bind(select(2, shared()), poets[2]) }
                            local idle             = { task = "FIELD", kind = ACTION.HOLD }
                            lead.party             = { party.profile(poets[1], views[2], idle), party.profile(poets[2],
                                views[3], idle) }
                            local plan             = party.plan(lead, seen)
                            lead.record.memory.leg = { name = plan.name, map = 1577 }
                            local me, bound        = lead, seen
                            if who == "poet" then
                                me = {}
                                for key, entry in pairs(poets[2]) do
                                    me[key] = entry
                                end
                                bound                = facts.bind(select(2, shared()), me)
                                me.party             = {
                                    party.profile(lead, seen,
                                        { task = "FIELD", kind = ACTION.HOLD, gathering = told or nil }),
                                    party.profile(poets[1], views[2], idle)
                                }
                                me.party[1].plan     = plan
                                me.party[1].vanguard = lead.self.name
                            end
                            bound.ally = function(asked)
                                return mates[asked]
                            end
                            local walked = who == "poet" and require("brain.trees.together").advance or require("brain.trees.hunt").tree
                            if who == "lead" then
                                muster.ready(me, bound)
                                require("brain.tree").run(walked, me, bound)
                                me.now = me.now + 10000
                            end
                            local found, path = require("brain.tree").run(walked, me, bound)
                            local action      = found ~= nil and found.action or {}
                            for _ = 1, 3 do
                                if who == "lead" and action.kind == ACTION.MOVE and action.dest ~= nil and action.dest.x ~= nil and action.dest.maps == nil then
                                    me.world.x, me.world.y = action.dest.x, action.dest.y
                                    mates[me.self.name].x  = action.dest.x
                                    mates[me.self.name].y  = action.dest.y
                                    found, path            = require("brain.tree").run(walked, me, bound)
                                    action                 = found ~= nil and found.action or {}
                                end
                            end
                            return {
                                kind    = action.kind,
                                leashed = action.leashed,
                                told    = action.gathering,
                                dest    = action.dest,
                                path    = type(path) == "table" and table.concat(path, ">") or "",
                                lead    = { x = lead.world.x, y = lead.world.y },
                            }
                        end
                        local lead  = waited("lead")
                        local stays = waited("poet", false)
                        local comes = waited("poet", true)
                        return
                            lead.kind == ACTION.HOLD and lead.told == true and lead.leashed == nil and string.find(stays.path, "close_in", 1, true) == nil and
                            comes.kind == ACTION.MOVE and comes.dest ~= nil and comes.dest.x == comes.lead.x and comes.dest.y == comes.lead.y,
                            string.format("lead=%s/%s/%s stays=%s/%s comes=%s/%s/%s", tostring(lead.kind),
                                tostring(lead.told),
                                lead.path, tostring(stays.kind), stays.path, tostring(comes.kind),
                                tostring(comes.dest ~= nil and comes.dest.x), comes.path)
                    end),
                    case("a member does not wait beside a crewmate across the two-wide way to a door", function()
                        local gather = require("brain.tasks.gather")
                        local door   = { x = 30, y = 30 }
                        local function waited(beside)
                            local snap, bound = state("mage95")
                            snap.world.map, snap.world.x, snap.world.y = 22, 31, 28
                            snap.world.mobs, snap.world.occupied = {}, {}
                            if beside then
                                local mate = state("rogue92")
                                mate.world.map, mate.world.x, mate.world.y = 22, 30, 28
                                snap.party = { party.profile(mate, bound, nil) }
                                snap.group = { mate.self.name, snap.self.name }
                            end
                            return gather.waiting(snap, bound, door), bound
                        end
                        local alone        = waited(false)
                        local moved, bound = waited(true)
                        local dest         = moved ~= nil and moved.dest or {}
                        local apart        = dest.x ~= nil and not (dest.y == 28 and (dest.x == 30 or dest.x == 31))
                        return alone == nil and apart and bound.lane(22, dest.x, dest.y) == false,
                            string.format("alone=%s dest=%s,%s", tostring(alone), tostring(dest.x), tostring(dest.y))
                    end),
                    case("a bot that stepped aside keeps its tile while another bot of the plan walks", function()
                        local traffic                              = require("brain.policies.traffic")
                        local snap, bound                          = state("poet94")
                        snap.world.map, snap.world.x, snap.world.y = 22, 31, 27
                        local me                                   = snap.self.name
                        local other                                = "untangle-peer"
                        bound.ally                                 = function(name)
                            return name == other and { oid = 9002, x = 30, y = 28 } or nil
                        end
                        bound.direct(me,
                            {
                                id = "p",
                                map = 22,
                                steps = { { x = 31, y = 28 }, { x = 31, y = 27 } },
                                done = 1,
                                members = { me, other }
                            })
                        bound.direct(other, {
                            id = "p",
                            map = 22,
                            steps = { { x = 30, y = 28 }, { x = 31, y = 28 } },
                            done = 1,
                            members = { me, other }
                        })
                        local keeps = traffic.follow(snap, bound)
                        bound.direct(other, nil)
                        local ends = traffic.follow(snap, bound)
                        local left = bound.directed(me)
                        bound.direct(me, nil)
                        return keeps ~= nil and keeps.kind == ACTION.HOLD and ends == nil and left == nil,
                            string.format("keeps=%s ends=%s left=%s", tostring(keeps and keeps.kind), tostring(ends),
                                tostring(left))
                    end),
                    case("a part that ends on a warp ends one step before it, for the bot's own walk to take it in", function()
                        local traffic                              = require("brain.policies.traffic")
                        local snap, bound                          = state("warrior93")
                        local me                                   = snap.self.name
                        local steps                                = { { x = 30, y = 27 }, { x = 30, y = 28 }, { x = 30, y = 29 }, { x = 30, y = 30 } }
                        snap.world.map, snap.world.x, snap.world.y = 22, 30, 28
                        bound.direct(me, { id = "w", map = 22, steps = steps, done = 1, members = { me } })
                        local walks  = traffic.follow(snap, bound)
                        snap.world.y = 29
                        local ends   = traffic.follow(snap, bound)
                        local left   = bound.directed(me)
                        bound.direct(me, nil)
                        local dest = walks ~= nil and walks.dest or {}
                        return walks ~= nil and walks.kind == ACTION.MOVE and dest.x == 30 and dest.y == 29 and ends == nil and left == nil,
                            string.format("walks=%s dest=%s,%s ends=%s left=%s", tostring(walks and walks.kind),
                                tostring(dest.x), tostring(dest.y), tostring(ends), tostring(left))
                    end),
                    case("a plan of another state is read without waiting and marks the decision stale only where it goes by the plan", function()
                        local planner = require("brain.planner")
                        local waited  = 0
                        local function scene(own)
                            local snap, bound = state("warrior99")
                            local made        = planner.compute(snap, bound)
                            local key         = planner.fingerprint(snap, bound)
                            bound.snap        = snap
                            bound.plan        = function() end
                            bound.await_plan  = function()
                                waited = waited + 1
                            end
                            bound.planned     = function()
                                return { version = 1, key = own and key or "0|another state", value = made }
                            end
                            return snap, bound, made, key
                        end
                        local snap, bound, made, key = scene(false)
                        local read                   = planner.current(snap, bound)
                        local fresh, held            = scene(true)
                        local again                  = planner.current(fresh, held)
                        local priced, through        = scene(false)
                        local valued                 = planner.latest(priced, through)
                        return read == made and planner.stale(snap) == key and again ~= nil and planner.stale(fresh) == nil and valued ~= nil and planner.stale(priced) == nil and
                            waited == 0,
                            string.format("read=%s stale=%s fresh=%s priced=%s waited=%d", tostring(read == made),
                                tostring(planner.stale(snap) == key), tostring(planner.stale(fresh)),
                                tostring(planner.stale(priced)), waited)
                    end),
                    case("on a stale plan a walk by the plan waits for the plan of its state, a guard against blows does not", function()
                        local planner = require("brain.planner")
                        local function stale(snap, bound)
                            local made       = planner.compute(snap, bound)
                            bound.snap       = snap
                            bound.plan       = function() end
                            bound.await_plan = function() end
                            bound.planned    = function()
                                return { version = 1, key = "0|another state", value = made }
                            end
                        end
                        local walker, walks                              = apart_floors("warrior63", "poet65")
                        local mate                                       = walker.party[1]
                        walker.world.map, walker.world.x, walker.world.y = 421, 18, 6
                        walker.record.memory.commit                      = "국내해골굴"
                        mate.world.map, mate.world.x, mate.world.y       = walker.world.map, 16, 8
                        mate.task                                        = "FIELD"
                        local plan                                       = party.plan(walker, walks)
                        local name                                       = nil
                        for _, floor in ipairs(plan.floors) do
                            if floor.map == walker.world.map then
                                name = floor.targets[1]
                            end
                        end
                        walker.world.mobs                                                     = { mob_named(name, 22, 3,
                            777) }
                        local fresh                                                           = decide.choose(walker,
                            walks, nil, nil)
                        local held, holds                                                     = apart_floors("warrior63",
                            "poet65")
                        held.world.map, held.world.x, held.world.y                            = 421, 18, 6
                        held.record.memory.commit                                             = "국내해골굴"
                        held.party[1].world.map, held.party[1].world.x, held.party[1].world.y = 421, 16, 8
                        held.party[1].task                                                    = "FIELD"
                        held.world.mobs                                                       = { mob_named(name, 22, 3,
                            777) }
                        stale(held, holds)
                        planner.current(held, holds)
                        local waits        = decide.choose(held, holds, nil, nil)
                        local poet, guards = state("poet99", { hp = 300 })
                        surround(poet, "도깨비", 4)
                        unhealed(poet)
                        poet.record.memory.rolls = { ["금강불체"] = { tries = 9, hits = 9 } }
                        stale(poet, guards)
                        planner.current(poet, guards)
                        local guarded = decide.choose(poet, guards, nil, nil)
                        return
                            fresh ~= nil and fresh.task == "FIELD" and fresh.kind ~= ACTION.HOLD and waits ~= nil and waits.task == "FIELD" and waits.kind == ACTION.HOLD and
                            waits.awaits ~= nil and guarded ~= nil and guarded.task == "GUARD" and guarded.awaits == nil and planner.stale(poet) ~= nil,
                            string.format("fresh=%s/%s waits=%s/%s/%s guarded=%s/%s", tostring(fresh and fresh.task),
                                tostring(fresh and fresh.kind), tostring(waits and waits.task),
                                tostring(waits and waits.kind),
                                tostring(waits and waits.awaits ~= nil), tostring(guarded and guarded.task),
                                tostring(guarded and guarded.awaits))
                    end),
                    case("a walk counted in steps ends where a jump sets it down, and the walk from there stops short of the door", function()
                        local travel                = require("brain.policies.travel")
                        local snapshot              = require("brain.snapshot")
                        local query                 = require("brain.query")
                        local snap, bound           = state("poet65")
                        local door                  = { x = 11, y = 29 }
                        local west                  = { map = 632, x = 7, y = 22 }
                        local here                  = { map = 632, x = 27, y = 1 }
                        local walks, jumps, entered = 0, 0, 0
                        local function far()
                            return math.abs(here.x - door.x) + math.abs(here.y - door.y)
                        end
                        local mock   = setmetatable({
                            leaps = function(_, detour)
                                local options = {}
                                for index, jump in ipairs(detour.jumps) do
                                    if jump.spell == "비영사천문" then
                                        table.insert(options, {
                                            index = index,
                                            side = 2,
                                            dest = west.map,
                                            x = west.x,
                                            y = west.y,
                                            cost = jump.cost + math.abs(west.x - door.x) + math.abs(west.y - door.y)
                                        })
                                    end
                                end
                                return { walk = here.map == west.map and far() or 5, options = options }
                            end,
                        }, { __index = bound })
                        local walker = {
                            active = function() return walks < 8 end,
                            mobs = function() return {} end,
                            observe = function() return { pace = snap.pace, now = snap.now } end,
                            expect = function() end,
                            trace = function() end,
                            recall = function() return nil end,
                            remember = function() end,
                            walk = function(_, _, destination, detour)
                                walks = walks + 1
                                if detour.leap ~= nil then
                                    jumps = jumps + 1
                                    here  = { map = west.map, x = west.x, y = west.y }
                                    return {
                                        type = "JUMPED",
                                        map = here.map,
                                        x = here.x,
                                        y = here.y,
                                        detail = detour.jumps[detour.leap].spell
                                    }
                                end
                                if here.map == west.map and (destination.steps or math.huge) < far() then
                                    local across = math.min(destination.steps, math.abs(door.x - here.x))
                                    local down   = destination.steps - across
                                    here.x       = here.x + (door.x > here.x and across or -across)
                                    here.y       = here.y + (door.y > here.y and down or -down)
                                    return { type = "ARRIVED", map = here.map, x = here.x, y = here.y }
                                end
                                entered = entered + 1
                                here    = { map = 643, x = 20, y = 11 }
                                return {
                                    type = #detour.jumps > 0 and "HOPPED" or "ARRIVED",
                                    map = here.map,
                                    x = here.x,
                                    y = here.y
                                }
                            end,
                        }
                        local bot    = {
                            name = function() return snap.self.name end,
                            map = function() return here.map end,
                            position = function() return { here.x, here.y } end,
                            hp = function() return snap.self.hp end,
                        }
                        local function walk()
                            return travel.go(walker, bot, {
                                map = west.map,
                                x = door.x,
                                y = door.y,
                                range = 0,
                                steps = far() - data.adjacent,
                                risky = false,
                                perilous = {},
                                shunned = {}
                            })
                        end
                        local take, bind          = snapshot.take, query.bind
                        snapshot.take             = function()
                            snap.world.map, snap.world.x, snap.world.y = here.map, here.x, here.y
                            return snap
                        end
                        query.bind                = function() return mock end
                        local ok, found           = pcall(function()
                            local first, event = walk()
                            local landed       = string.format("%d:%d,%d", here.map, here.x, here.y)
                            local second       = walk()
                            return { first = first, event = event, landed = landed, second = second }
                        end)
                        snapshot.take, query.bind = take, bind
                        if ok == false then
                            error(found)
                        end
                        return
                            found.first == false and found.event ~= nil and found.event.type == "JUMPED" and travel.yielded(found.event) and found.landed == "632:7,22" and
                            found.second == true and jumps == 1 and entered == 0 and here.map == west.map and far() == data.adjacent,
                            string.format("first=%s event=%s landed=%s second=%s jumps=%d entered=%d walks=%d at=%d:%d,%d",
                                tostring(found.first), tostring(found.event and found.event.type), found.landed,
                                tostring(found.second), jumps, entered, walks, here.map, here.x, here.y)
                    end),
                    case("a walk handed to a traffic plan ends yielded like a walk handed to a fight, not failed", function()
                        local travel    = require("brain.policies.travel")
                        local untangled = travel.yielded({ type = "UNTANGLED" })
                        local engaged   = travel.yielded({ type = "ENGAGED" })
                        local occupied  = travel.yielded({ type = "OCCUPIED" })
                        local blocked   = travel.yielded({ type = "BLOCKED" })
                        local none      = travel.yielded(nil)
                        return untangled and engaged and occupied == false and blocked == false and none == false,
                            string.format("untangled=%s engaged=%s occupied=%s blocked=%s none=%s", tostring(untangled),
                                tostring(engaged), tostring(occupied), tostring(blocked), tostring(none))
                    end),
                    case("a step failed since the plan was made drops it once its retry wait is over, a failure from before does not", function()
                        local traffic = require("brain.policies.traffic")
                        local function kept(age)
                            local snap, bound                          = state("warrior93")
                            local me                                   = snap.self.name
                            snap.world.map, snap.world.x, snap.world.y = 22, 31, 28
                            bound.direct(me, {
                                id = "r",
                                map = 22,
                                steps = { { x = 31, y = 28 }, { x = 30, y = 28 } },
                                done = 1,
                                made = snap.now - 600,
                                members = { me }
                            })
                            snap.record.failures.TRAFFIC = {
                                failures = 1,
                                duration = 100,
                                age = age,
                                level = snap.self.level,
                                reason = "OCCUPIED",
                                map = snap.world.map
                            }
                            local planned                = traffic.planned(snap, bound)
                            local left                   = bound.directed(me) ~= nil
                            local waiting                = require("brain.policies.failure").remaining(snap, "TRAFFIC")
                            bound.direct(me, nil)
                            return planned, left, waiting
                        end
                        local failed, dropped, wait = kept(500)
                        local older, held           = kept(2000)
                        return failed == false and dropped == false and wait == 0 and older == true and held == true,
                            string.format("failed=%s left=%s wait=%s older=%s left=%s", tostring(failed),
                                tostring(dropped), tostring(wait), tostring(older), tostring(held))
                    end),
                    case("a poet on a plan heals its falling vanguard before it walks the plan's next step", function()
                        local main = require("brain.trees.main")
                        local function picked(hp)
                            local snap, bound = state("poet94")
                            local mate = state("warrior93", { hp = hp })
                            local me = snap.self.name
                            local other = "untangle-peer"
                            snap.world.map, snap.world.x, snap.world.y = 2376, 19, 14
                            mate.world.map, mate.world.x, mate.world.y = 2376, 16, 14
                            snap.buffs = { "무장", "보호" }
                            mate.buffs = { "무장", "보호" }
                            local a = mob_named("자해골", 15, 14, 901); a.attack = "AGGRESSIVE"; a.ratio = 0.55
                            local b = mob_named("흑해골", 16, 15, 902); b.attack = "AGGRESSIVE"; b.ratio = 0.37
                            snap.world.mobs, snap.world.occupied = { a, b }, {}
                            mate.world.mobs, mate.world.occupied = { a, b }, {}
                            mate.group, mate.leader = { mate.self.name, me }, mate.self.name
                            mate.party = { party.profile(snap, bound, nil) }
                            snap.party = { party.profile(mate, bound, nil) }
                            snap.party[1].task = "DEFEND"
                            snap.party[1].battle = { map = 2376, oid = 901 }
                            snap.party[1].peril = {
                                drain = 120,
                                drains = { ["901"] = 60, ["902"] = 60 },
                                hp = (a.hp or 0) * a.ratio + (b.hp or 0) * b.ratio,
                                dps = 300,
                                attackers = { 901, 902 },
                            }
                            snap.group = { mate.self.name, me }
                            snap.leader = mate.self.name
                            bound.ally = function(name)
                                if name == mate.self.name then
                                    return { oid = 9001, x = 16, y = 14, percent = 100 * hp // mate.self.max_hp }
                                elseif name == other then
                                    return { oid = 9002, x = 21, y = 13 }
                                end
                                return nil
                            end
                            bound.direct(me, {
                                id = "f",
                                map = 2376,
                                steps = { { x = 19, y = 14 }, { x = 20, y = 14 } },
                                done = 1,
                                made = snap.now,
                                members = { me, other }
                            })
                            bound.direct(other,
                                {
                                    id = "f",
                                    map = 2376,
                                    steps = { { x = 21, y = 13 }, { x = 22, y = 13 } },
                                    done = 1,
                                    made = snap.now,
                                    members = { me, other }
                                })
                            local found = require("brain.tree").run(main, snap, bound)
                            bound.direct(me, nil)
                            bound.direct(other, nil)
                            return found ~= nil and found.name or "nil"
                        end
                        local falling = picked(703)
                        local whole   = picked(state("warrior93").self.max_hp)
                        return falling == "AID" and whole == "TRAFFIC",
                            string.format("falling=%s whole=%s", falling, whole)
                    end),
                    case("a mage on a plan walks its step before it poisons the mobs in sight, and poisons while it waits", function()
                        local main = require("brain.trees.main")
                        local function picked(waiting)
                            local snap, bound                          = state("mage99")
                            local mate                                 = state("warrior99")
                            local me                                   = snap.self.name
                            local other                                = "untangle-peer"
                            snap.world.map, snap.world.x, snap.world.y = 2376, 19, 14
                            mate.world.map, mate.world.x, mate.world.y = 2376, 16, 14
                            snap.record.memory.commit                  = "흑해골굴"
                            snap.buffs, mate.buffs                     = { "무장", "보호" }, { "무장", "보호" }
                            local far                                  = mob_named("흑해골", 24, 17, 903)
                            far.attack                                 = "AGGRESSIVE"
                            snap.world.mobs, snap.world.occupied       = { far }, {}
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.group, snap.leader                    = { mate.self.name, me }, mate.self.name
                            bound.ally                                 = function(name)
                                if name == mate.self.name then
                                    return { oid = 9001, x = 16, y = 14, percent = 100 }
                                elseif name == other then
                                    return { oid = 9002, x = 21, y = 13 }
                                end
                                return nil
                            end
                            bound.direct(me, {
                                id = "g",
                                map = 2376,
                                steps = waiting and { { x = 18, y = 14 }, { x = 19, y = 14 }, { x = 20, y = 14 } } or { { x = 19, y = 14 }, { x = 20, y = 14 } },
                                done = waiting and 2 or 1,
                                made = snap.now,
                                members = { me, other }
                            })
                            bound.direct(other, {
                                id = "g",
                                map = 2376,
                                steps = { { x = 21, y = 13 }, { x = 22, y = 13 }, { x = 23, y = 13 } },
                                done = 1,
                                made = snap.now,
                                members = { me, other }
                            })
                            local found = require("brain.tree").run(main, snap, bound)
                            bound.direct(me, nil)
                            bound.direct(other, nil)
                            return found ~= nil and found.name or "nil"
                        end
                        local turn, waiting = picked(false), picked(true)
                        return turn == "TRAFFIC" and waiting ~= "TRAFFIC",
                            string.format("turn=%s waiting=%s", turn, waiting)
                    end),
                    case("a poet in a dead-end corridor before its warrior's mob comes out of it for the warrior to step in", function()
                        local _, bound = state("warrior99")
                        local blocked  = { { x = 28, y = 16 }, { x = 28, y = 17 }, { x = 28, y = 19 }, { x = 24, y = 17 },
                            { x = 23, y = 17 }, { x = 24, y = 18 } }
                        local paths    = bound.untangle(495, {
                            { x = 26, y = 13, gx = 28, gy = 16, range = 1, priority = 2 },
                            { x = 28, y = 13, range = 0, priority = 0 },
                            { x = 27, y = 14, range = 0, priority = 0 },
                            { x = 28, y = 15, range = 0, priority = 0 },
                        }, blocked, 64)
                        local warrior  = paths ~= nil and paths[1][#paths[1]] or {}
                        local poet     = paths ~= nil and paths[4][#paths[4]] or {}
                        local out      = poet.x ~= nil and (poet.x ~= 28 or poet.y < 13)
                        return warrior.x == 28 and warrior.y == 15 and out,
                            string.format("plan=%s warrior=%s,%s poet=%s,%s", tostring(paths ~= nil), tostring(warrior.x),
                                tostring(warrior.y), tostring(poet.x), tostring(poet.y))
                    end),
                    case("a member waits before a two-tile door on one tile whichever door tile its way starts at", function()
                        local gather  = require("brain.tasks.gather")
                        local settled = true
                        local trail   = {}
                        for _, at in ipairs({ { 30, 28 }, { 31, 28 }, { 31, 29 }, { 30, 27 } }) do
                            local snap, bound = state("mage91")
                            snap.world.map, snap.world.x, snap.world.y = 3178, at[1], at[2]
                            snap.world.mobs, snap.world.occupied = {}, {}
                            local seen = { [at[1] .. "," .. at[2]] = true }
                            local path = { at[1] .. "," .. at[2] }
                            local stop = false
                            for _ = 1, 4 do
                                if stop == false then
                                    local route = bound.route({ 5244 })
                                    local exit  = route ~= nil and route.path ~= nil and route.path[1] or nil
                                    local moved = exit ~= nil and gather.waiting(snap, bound, exit) or nil
                                    if moved == nil then
                                        stop = true
                                    else
                                        local key = moved.dest.x .. "," .. moved.dest.y
                                        table.insert(path, key)
                                        settled = settled and seen[key] == nil
                                        seen[key] = true
                                        snap.world.x, snap.world.y = moved.dest.x, moved.dest.y
                                    end
                                end
                            end
                            settled = settled and stop
                            table.insert(trail, table.concat(path, ">"))
                        end
                        return settled, table.concat(trail, " | ")
                    end),
                    case("a leader at a door crosses when its crewmate waits within its steps on the other side of it", function()
                        local snap, bound = state("mage95")
                        local mate, seen  = state("mage91")
                        local made        = ground.hold({ snap, mate }, bound, "개주비밀세작의집")
                        if made == nil then
                            return false, "premise: no plan for the ground"
                        end
                        local plan = { gate = 3171 }
                        for key, entry in pairs(made) do
                            plan[key] = plan[key] or entry
                        end
                        snap.world.map, snap.world.x, snap.world.y = 3171, 137, 201
                        mate.world.map, mate.world.x, mate.world.y = 3171, 138, 205
                        snap.world.mobs, snap.world.occupied       = {}, {}
                        snap.group                                 = { snap.self.name, mate.self.name }
                        snap.leader                                = snap.self.name
                        mate.group, mate.leader                    = snap.group, snap.self.name
                        snap.party                                 = { party.profile(mate, seen, nil) }
                        snap.party[1].task                         = "FIELD"
                        snap.buffs                                 = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell ~= nil and spell.role == "BUFF" then
                                table.insert(snap.buffs, learned.name)
                            end
                        end
                        local plan_of    = party.plan
                        party.plan       = function()
                            return plan
                        end
                        data.trace       = true
                        local ok, chosen = pcall(decide.choose, snap, bound, nil, nil)
                        data.trace       = false
                        party.plan       = plan_of
                        if ok == false then
                            return false, tostring(chosen)
                        end
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        local dest = chosen ~= nil and chosen.dest or {}
                        local into = false
                        for _, map in ipairs(dest.maps or {}) do
                            into = into or map == 6405
                        end
                        return string.find(path, "lead_gate", 1, true) ~= nil and chosen.kind == ACTION.MOVE and into,
                            string.format("%s/%s maps=%s path=%s", tostring(chosen and chosen.task),
                                tostring(chosen and chosen.kind), table.concat(dest.maps or {}, ","), path)
                    end),
                    case("a member posts as its prey only a mob it would strike", function()
                        local aid         = require("brain.tasks.aid")
                        local field       = require("brain.tasks.field")
                        local net, target = aid.net, field.target
                        local snap, bound = state("mage91")
                        local lead        = state("warrior93")
                        snap.group        = { lead.self.name, snap.self.name }
                        snap.leader       = lead.self.name
                        snap.party        = { party.profile(lead, bound, nil) }
                        local plan        = party.plan(snap, bound)
                        local floor       = plan ~= nil and plan.floors[1] or nil
                        if floor == nil then
                            return false, "no plan"
                        end
                        snap.world.map = floor.map
                        local mob      = mob_named(floor.targets[1], 10, 10, 901)
                        field.target   = function()
                            return { mob = mob, forecast = { fight = { time = 3000 } }, steps = 0, choice = { mp = 0, damage = 1 } }
                        end
                        local function posted(worth)
                            aid.net = function()
                                return worth and 1 or -1
                            end
                            return party.profile(snap, bound, { task = "FIELD", kind = ACTION.HOLD }).prey
                        end
                        local ok, held, struck = pcall(function()
                            return posted(false), posted(true)
                        end)
                        aid.net, field.target = net, target
                        if ok == false then
                            return false, tostring(held)
                        end
                        return held == nil and struck ~= nil and struck.oid == 901,
                            string.format("held=%s struck=%s", tostring(held and held.oid),
                                tostring(struck and struck.oid))
                    end),
                    case("a member takes no place a crewmate's plan still has to walk through", function()
                        local spacing = require("brain.policies.spacing")
                        local escort  = require("brain.policies.escort")
                        local function placed(planned)
                            local snap, bound                          = state("rogue92")
                            local lead, seen                           = state("warrior93")
                            local poet                                 = state("poet94")
                            snap.world.map, snap.world.x, snap.world.y = 2376, 15, 8
                            lead.world.map, lead.world.x, lead.world.y = 2376, 16, 9
                            poet.world.map, poet.world.x, poet.world.y = 2376, 14, 9
                            snap.world.mobs, snap.world.occupied       = {}, {}
                            snap.group                                 = { lead.self.name, snap.self.name, poet.self
                                .name }
                            snap.leader                                = lead.self.name
                            lead.group, lead.leader                    = snap.group, lead.self.name
                            poet.group, poet.leader                    = snap.group, lead.self.name
                            snap.party                                 = { party.profile(lead, seen, nil), party.profile(poet, seen, nil) }
                            local plan                                 = {
                                id = "a",
                                map = 2376,
                                steps = { { x = 14, y = 9 }, { x = 15, y = 9 } },
                                done = 1,
                                members = { poet.self.name, snap.self.name }
                            }
                            bound.direct(poet.self.name, planned and plan or nil)
                            local place = spacing.place(snap, bound, escort.reach())
                            bound.direct(poet.self.name, nil)
                            return place ~= nil and (place.x .. "," .. place.y) or "none"
                        end
                        local free = placed(false)
                        local held = placed(true)
                        return free == "15,9" and held ~= "15,9", string.format("free=%s planned=%s", free, held)
                    end),
                    case("a rogue beside a skeleton nine tiles from its poet does not take it", function()
                        local field = require("brain.tasks.field")
                        local function found(px, py)
                            local snap, bound                          = state("rogue92")
                            local poet, seen                           = state("poet94")
                            snap.world.map, snap.world.x, snap.world.y = 2376, 16, 19
                            poet.world.map, poet.world.x, poet.world.y = 2376, px, py
                            poet.group, poet.leader                    = { poet.self.name, snap.self.name },
                                poet.self.name
                            snap.group, snap.leader                    = poet.group, poet.self.name
                            snap.party                                 = { party.profile(poet, seen, nil) }
                            local mob                                  = mob_named("자해골", 16, 20, 901)
                            snap.world.mobs, snap.world.occupied       = { mob }, {}
                            local hit                                  = field.target(snap, bound, { "자해골" })
                            return hit ~= nil and hit.mob.oid == 901
                        end
                        local near, far = found(17, 15), found(19, 14)
                        return near and far == false, string.format("near=%s far=%s", tostring(near), tostring(far))
                    end),
                    case("a member at the door waits for its vanguard gone from its sight to post from the landing, then follows it in", function()
                        local first, sight = state("mage95")
                        local other        = state("mage91")
                        local made         = ground.hold({ first, other }, sight, "졸본흑해골굴")
                        if made == nil then
                            return false, "premise: no plan for the ground"
                        end
                        local plan = { gate = 3176 }
                        for key, entry in pairs(made) do
                            plan[key] = plan[key] or entry
                        end
                        local function picked(visible, landed)
                            local snap, bound                          = state("mage95")
                            local lead, seen                           = state("mage91")
                            snap.world.map, snap.world.x, snap.world.y = 3176, 31, 28
                            lead.world.map, lead.world.x, lead.world.y = landed and plan.floors[1].map or 3176, 31, 29
                            snap.world.mobs, snap.world.occupied       = {}, {}
                            snap.group                                 = { snap.self.name, lead.self.name }
                            snap.leader                                = snap.self.name
                            lead.group, lead.leader                    = snap.group, snap.self.name
                            snap.party                                 = { party.profile(lead, seen,
                                { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { plan.floors[1].map } } }) }
                            snap.buffs                                 = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            bound.ally                                      = function(name)
                                return visible and name == lead.self.name and { oid = 9001, x = 31, y = 29 } or nil
                            end
                            local plan_of, vanguard_of, named_of            = party.plan, party.vanguard,
                                party.vanguard_name
                            party.plan                                      = function()
                                return plan
                            end
                            party.vanguard_name                             = function()
                                return lead.self.name
                            end
                            party.vanguard                                  = function(view, facts)
                                return party.members(view)[1]
                            end
                            data.trace                                      = true
                            local ok, chosen                                = pcall(decide.choose, snap, bound, nil, nil)
                            data.trace                                      = false
                            party.plan, party.vanguard, party.vanguard_name = plan_of, vanguard_of, named_of
                            if ok == false then
                                return "error " .. tostring(chosen)
                            end
                            local rows = decide.offers[snap.self.name] or {}
                            local dest = chosen ~= nil and chosen.dest or {}
                            return string.format("%s/%s maps=%s path=%s", tostring(chosen and chosen.task),
                                tostring(chosen and chosen.kind), table.concat(dest.maps or {}, ","),
                                rows[1] ~= nil and rows[1].path or "")
                        end
                        local seen_lead   = picked(true, false)
                        local gone_lead   = picked(false, false)
                        local landed_lead = picked(false, true)
                        local floor       = tostring(plan.floors[1].map)
                        return
                            string.find(seen_lead, "maps=" .. floor, 1, true) == nil and string.find(gone_lead, "maps=" .. floor, 1, true) == nil and
                            string.find(landed_lead, "follow_entry", 1, true) ~= nil and string.find(landed_lead, "/" .. ACTION.MOVE .. " maps=" .. floor, 1, true) ~= nil,
                            string.format("seen=%s gone=%s landed=%s", seen_lead, gone_lead, landed_lead)
                    end),
                    case("a crewmate on its way to me does not leave me parted, one that stays outside does", function()
                        local gather = require("brain.tasks.gather")
                        local function judged(coming)
                            local snap, bound                          = state("mage91")
                            local mate, seen                           = state("mage95")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 4
                            mate.world.map, mate.world.x, mate.world.y = 3176, 31, 28
                            snap.world.mobs, snap.world.occupied       = {}, {}
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            mate.group, mate.leader                    = snap.group, mate.self.name
                            local decision                             = coming and { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { 5375 } } } or
                                { task = "FIELD", kind = ACTION.HOLD }
                            snap.party                                 = { party.profile(mate, seen, decision) }
                            return gather.apart(snap, bound), gather.parted(snap, bound)
                        end
                        local apart_in, parted_in   = judged(true)
                        local apart_out, parted_out = judged(false)
                        return apart_in and parted_in == false and apart_out and parted_out,
                            string.format("coming apart=%s parted=%s, staying apart=%s parted=%s", tostring(apart_in),
                                tostring(parted_in), tostring(apart_out), tostring(parted_out))
                    end),
                    case("the tile beside the way down to a ground is a lane, and a member waits for its crew off it", function()
                        local gather                               = require("brain.tasks.gather")
                        local snap, bound                          = state("mage95")
                        local beside                               = bound.lane(22, 31, 29)
                        local open                                 = bound.lane(22, 31, 28)
                        local door                                 = { x = 30, y = 30 }
                        snap.world.map, snap.world.x, snap.world.y = 22, 31, 29
                        snap.world.mobs                            = {}
                        local moved                                = gather.waiting(snap, bound, door)
                        local dest                                 = moved ~= nil and moved.dest or {}
                        local off                                  = dest.x ~= nil and bound.lane(22, dest.x, dest.y) == false
                        snap.world.x, snap.world.y                 = 31, 28
                        local stays                                = gather.waiting(snap, bound, door)
                        return beside and open == false and off and stays == nil,
                            string.format("beside=%s open=%s dest=%s,%s stays=%s", tostring(beside), tostring(open),
                                tostring(dest.x), tostring(dest.y), tostring(stays))
                    end),
                    case("two crews tangled in the way down to a ground are untangled in one plan every bot walks", function()
                        local snap, bound = state("warrior93")
                        local movers      = {
                            { x = 30, y = 25, gx = 30, gy = 30, range = 0, priority = 2 },
                            { x = 30, y = 26, range = 0, priority = 0 },
                            { x = 31, y = 29, range = 0, priority = 0 },
                            { x = 31, y = 27, gx = 31, gy = 30, range = 0, priority = 1 },
                        }
                        local paths       = bound.untangle(22, movers, {}, 64)
                        if paths == nil then
                            return false, "no plan"
                        end
                        local length = 0
                        for _, path in ipairs(paths) do
                            length = math.max(length, #path)
                        end
                        local function at(index, step)
                            local path = paths[index]
                            return path[math.min(step, #path)]
                        end
                        local sound = true
                        for step = 1, length do
                            local seen = {}
                            for index = 1, #paths do
                                local here = at(index, step)
                                local key  = here.x .. "," .. here.y
                                local warp = bound.warp(22, here.x, here.y)
                                sound      = sound and (seen[key] == nil or warp)
                                seen[key]  = true
                                if step > 1 then
                                    local before = at(index, step - 1)
                                    sound        = sound and math.abs(here.x - before.x) + math.abs(here.y - before.y) <= 1
                                    for other = 1, #paths do
                                        local there = at(other, step)
                                        local was   = at(other, step - 1)
                                        sound       = sound and
                                            (other == index or not (there.x == before.x and there.y == before.y and was.x == here.x and was.y == here.y and (here.x ~= before.x or here.y ~= before.y)))
                                    end
                                end
                            end
                        end
                        local lead  = paths[1][#paths[1]]
                        local rogue = paths[4][#paths[4]]
                        return sound and lead.x == 30 and lead.y == 30 and rogue.x == 31 and rogue.y == 30,
                            string.format("sound=%s steps=%d lead=%d,%d rogue=%d,%d", tostring(sound), length, lead.x,
                                lead.y, rogue.x, rogue.y)
                    end),
                    case("three bots walk a plan of five steps to its end in whatever order they decide, none ending its part while another still walks", function()
                        local traffic     = require("brain.policies.traffic")
                        local base, bound = state("warrior63")
                        local paths       = {
                            { name = "plan-warrior", steps = { { 15, 13 }, { 14, 13 }, { 14, 13 }, { 13, 13 }, { 13, 13 } } },
                            { name = "plan-poet", steps = { { 16, 14 }, { 16, 13 }, { 15, 13 }, { 14, 13 }, { 14, 13 } } },
                            { name = "plan-rogue", steps = { { 16, 13 }, { 15, 13 }, { 15, 12 }, { 15, 13 }, { 16, 13 } } },
                        }
                        local names       = {}
                        for _, path in ipairs(paths) do
                            table.insert(names, path.name)
                        end
                        local function walked(seed)
                            local at, ended = {}, {}
                            for _, path in ipairs(paths) do
                                local steps = {}
                                for _, step in ipairs(path.steps) do
                                    table.insert(steps, { x = step[1], y = step[2] })
                                end
                                at[path.name] = { x = steps[1].x, y = steps[1].y }
                                bound.direct(path.name,
                                    { id = "five", map = 416, steps = steps, done = 1, made = base.now, members = names })
                            end
                            bound.ally         = function(name)
                                local spot = at[name]
                                return spot ~= nil and { oid = 9001, x = spot.x, y = spot.y, percent = 100 } or nil
                            end
                            local early, clash = false, false
                            local turn         = seed
                            for _ = 1, 240 do
                                turn      = (turn * 1103515245 + 12345) % 2147483648
                                local who = names[turn // 65536 % #names + 1]
                                if ended[who] == nil then
                                    local snap   = setmetatable({
                                        self  = setmetatable({ name = who }, { __index = base.self }),
                                        world = { map = 416, x = at[who].x, y = at[who].y, mobs = {}, occupied = {} },
                                        party = {},
                                        group = {},
                                    }, { __index = base })
                                    local action = traffic.follow(snap, bound)
                                    if action == nil then
                                        ended[who] = true
                                        for _, path in ipairs(paths) do
                                            local last = path.steps[#path.steps]
                                            early = early or at[path.name].x ~= last[1] or at[path.name].y ~= last[2]
                                        end
                                    elseif action.kind == ACTION.MOVE then
                                        for name, spot in pairs(at) do
                                            clash = clash or (name ~= who and spot.x == action.dest.x and spot.y == action.dest.y)
                                        end
                                        at[who] = { x = action.dest.x, y = action.dest.y }
                                    end
                                end
                            end
                            local arrived = true
                            for _, path in ipairs(paths) do
                                local last = path.steps[#path.steps]
                                arrived = arrived and at[path.name].x == last[1] and at[path.name].y == last[2]
                                bound.direct(path.name, nil)
                            end
                            return early, clash, arrived
                        end
                        local left, bumped, short = 0, 0, 0
                        for seed = 1, 40 do
                            local early, clash, arrived = walked(seed)
                            left                        = left + (early and 1 or 0)
                            bumped                      = bumped + (clash and 1 or 0)
                            short                       = short + (arrived and 0 or 1)
                        end
                        return left == 0 and bumped == 0 and short == 0,
                            string.format("orders=40 ended early=%d stepped onto a bot=%d short of the end=%d", left,
                                bumped, short)
                    end),
                    case("a bot a plan moves proposes no walk of its own, its casts go on, and it walks the steps of the plan and off the ground", function()
                        local tree        = require("brain.tree")
                        local snap, bound = state("poet4")
                        local me          = snap.self.name
                        local function offered(task, kind)
                            local node = tree.act(task, function()
                                return kind == ACTION.MOVE and { kind = ACTION.MOVE, dest = { map = snap.world.map, x = snap.world.x + 1, y = snap.world.y } } or { kind = kind }
                            end, "probe")
                            return tree.run(node, snap, bound) ~= nil
                        end
                        local free = offered("FIELD", ACTION.MOVE)
                        bound.direct(me, {
                            id = "h",
                            map = snap.world.map,
                            steps = { { x = snap.world.x, y = snap.world.y }, { x = snap.world.x, y = snap.world.y } },
                            done = 1,
                            made = snap.now,
                            members = { me }
                        })
                        local walk, cast  = offered("FIELD", ACTION.MOVE), offered("AID", ACTION.CAST)
                        local step, flees = offered("TRAFFIC", ACTION.MOVE), offered("ESCAPE", ACTION.MOVE)
                        bound.direct(me, nil)
                        return free and walk == false and cast and step and flees,
                            string.format("free=%s walk=%s cast=%s step=%s flees=%s", tostring(free), tostring(walk),
                                tostring(cast),
                                tostring(step), tostring(flees))
                    end),
                    case("a bot under 차폐 with a step of its plan left calls the plan off for every bot of it, and one that has walked its part does not", function()
                        local traffic = require("brain.policies.traffic")
                        local function walked(rooted, finished)
                            local snap, bound                          = state("poet4")
                            local me                                   = snap.self.name
                            local members                              = { me, "plan-second" }
                            snap.world.map, snap.world.x, snap.world.y = 22, 31, 28
                            snap.buff_left                             = rooted and { ["차폐"] = 15000 } or {}
                            bound.direct(me, {
                                id = "r",
                                map = 22,
                                steps = finished and { { x = 30, y = 28 }, { x = 31, y = 28 } } or { { x = 31, y = 28 }, { x = 30, y = 28 } },
                                done = finished and 2 or 1,
                                made = snap.now,
                                members = members
                            })
                            bound.direct("plan-second", {
                                id = "r",
                                map = 22,
                                steps = { { x = 31, y = 29 }, { x = 30, y = 29 } },
                                done = 1,
                                made = snap.now,
                                members = members
                            })
                            local action = traffic.follow(snap, bound)
                            local mine   = bound.directed(me) ~= nil
                            local other  = bound.directed("plan-second") ~= nil
                            bound.direct(me, nil)
                            bound.direct("plan-second", nil)
                            return action ~= nil and action.kind == ACTION.MOVE, mine, other
                        end
                        local step, mine, other  = walked(false, false)
                        local none, gone, called = walked(true, false)
                        local _, _, kept         = walked(true, true)
                        return step and mine and other and none == false and gone == false and called == false and kept,
                            string.format("free: step=%s mine=%s other=%s rooted: step=%s mine=%s other=%s walked: other=%s",
                                tostring(step), tostring(mine), tostring(other), tostring(none), tostring(gone),
                                tostring(called),
                                tostring(kept))
                    end),
                    case("a 도적 whose walk stops at its 전사 and its 도사 standing on one tile is given no plan that has two of them trade tiles", function()
                        local traffic = require("brain.policies.traffic")
                        local function planned(first, second)
                            party.forget()
                            local snap, bound                          = state("rogue50")
                            local mates                                = { first = { state(first) }, second = { state(second) } }
                            local one, two                             = mates.first[1], mates.second[1]
                            local spots                                = { [one.self.name] = { 16, 13 }, [two.self.name] = { 16, 13 } }
                            snap.world.map, snap.world.x, snap.world.y = 416, 15, 13
                            for _, mate in ipairs({ one, two }) do
                                mate.world.map, mate.world.x, mate.world.y = 416, 16, 13
                                mate.world.mobs, mate.world.occupied       = {}, {}
                            end
                            snap.world.mobs     = { mob_named("사마귀랑", 16, 14, 53) }
                            snap.world.occupied = { { x = 16, y = 14 }, { x = 16, y = 13 } }
                            snap.group          = { snap.self.name, one.self.name, two.self.name }
                            snap.leader         = snap.self.name
                            snap.party          = { party.profile(one, mates.first[2], nil), party.profile(two,
                                mates.second[2], nil) }
                            bound.roster        = function()
                                return {
                                    { name = one.self.name, profile = snap.party[1] },
                                    { name = two.self.name, profile = snap.party[2] },
                                }
                            end
                            bound.ally          = function(name)
                                local at = spots[name]
                                return at ~= nil and { oid = 9001, x = at[1], y = at[2], percent = 100 } or nil
                            end
                            local made          = traffic.untangle(nil, nil, snap, bound, { range = 1, mob = 53 },
                                { x = 16, y = 13, gx = 16, gy = 14 })
                            local parts         = {}
                            for _, name in ipairs(snap.group) do
                                local plan = bound.directed(name)
                                if plan ~= nil then
                                    table.insert(parts, plan.steps)
                                end
                                bound.direct(name, nil)
                            end
                            local trades = false
                            for left = 1, #parts do
                                for right = left + 1, #parts do
                                    for step = 2, math.min(#parts[left], #parts[right]) do
                                        local a, b, c, d = parts[left][step - 1], parts[left][step],
                                            parts[right][step - 1],
                                            parts[right][step]
                                        trades           = trades or ((a.x ~= b.x or a.y ~= b.y) and a.x == d.x and a.y == d.y and b.x == c.x and b.y == c.y)
                                    end
                                end
                            end
                            return made, trades
                        end
                        local made, trades  = planned("warrior63", "poet65")
                        local other, traded = planned("poet65", "warrior63")
                        return trades == false and traded == false,
                            string.format("warrior first: made=%s trades=%s, poet first: made=%s trades=%s",
                                tostring(made),
                                tostring(trades), tostring(other), tostring(traded))
                    end),
                    case("a bot a plan moves walks up to no mob to strike it and strikes the one beside it, and walks up to it once the plan is over", function()
                        local function aimed(x, held)
                            local snap, bound                          = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 416, 16, 13
                            snap.world.mobs                            = { mob_named("거미", x, 13, 207) }
                            snap.world.occupied                        = { { x = x, y = 13 } }
                            if held then
                                bound.direct(snap.self.name, {
                                    id = "k",
                                    map = 416,
                                    steps = { { x = 16, y = 13 }, { x = 16, y = 13 } },
                                    done = 1,
                                    made = snap.now,
                                    members = { snap.self.name }
                                })
                            end
                            local found = battle.target(snap, bound, any)
                            bound.direct(snap.self.name, nil)
                            return found ~= nil,
                                found ~= nil and (found.choice.approach == true or found.choice.walk ~= nil)
                        end
                        local free, walks = aimed(18, false)
                        local far, walked = aimed(18, true)
                        local beside      = aimed(17, true)
                        return free and walks and walked == false and beside,
                            string.format("free: found=%s walks=%s held: found=%s walks=%s beside: found=%s",
                                tostring(free),
                                tostring(walks), tostring(far), tostring(walked), tostring(beside))
                    end),
                    case("a 도적 whose walk stops at its 전사 and its 도사 standing on one tile has both step off that tile and steps onto it", function()
                        local traffic = require("brain.policies.traffic")
                        local function planned(first, second)
                            party.forget()
                            local snap, bound                          = state("rogue50")
                            local mates                                = { first = { state(first) }, second = { state(second) } }
                            local one, two                             = mates.first[1], mates.second[1]
                            local spots                                = { [one.self.name] = { 16, 13 }, [two.self.name] = { 16, 13 } }
                            snap.world.map, snap.world.x, snap.world.y = 416, 15, 13
                            for _, mate in ipairs({ one, two }) do
                                mate.world.map, mate.world.x, mate.world.y = 416, 16, 13
                                mate.world.mobs, mate.world.occupied       = {}, {}
                            end
                            snap.world.mobs     = { mob_named("사마귀랑", 16, 14, 53) }
                            snap.world.occupied = { { x = 16, y = 14 }, { x = 16, y = 13 } }
                            snap.group          = { snap.self.name, one.self.name, two.self.name }
                            snap.leader         = snap.self.name
                            snap.party          = { party.profile(one, mates.first[2], nil), party.profile(two,
                                mates.second[2], nil) }
                            bound.roster        = function()
                                return {
                                    { name = one.self.name, profile = snap.party[1] },
                                    { name = two.self.name, profile = snap.party[2] },
                                }
                            end
                            bound.ally          = function(name)
                                local at = spots[name]
                                return at ~= nil and { oid = 9001, x = at[1], y = at[2], percent = 100 } or nil
                            end
                            local made          = traffic.untangle(nil, nil, snap, bound, { range = 1, mob = 53 },
                                { x = 16, y = 13, gx = 16, gy = 14 })
                            local ends          = {}
                            for _, name in ipairs(snap.group) do
                                local plan = bound.directed(name)
                                local last = plan ~= nil and plan.steps[#plan.steps] or {}
                                table.insert(ends, string.format("%s,%s", tostring(last.x), tostring(last.y)))
                                bound.direct(name, nil)
                            end
                            return made == true and ends[1] == "16,13" and ends[2] ~= "16,13" and ends[3] ~= "16,13" and ends[2] ~= ends[3],
                                string.format("made=%s 도적=%s %s=%s %s=%s", tostring(made), ends[1], first,
                                    ends[2], second, ends[3])
                        end
                        local held, shown   = planned("warrior63", "poet65")
                        local other, listed = planned("poet65", "warrior63")
                        return held and other, shown .. " | " .. listed
                    end),
                    case("a bot of a plan steps onto a tile a crewmate leaves at that step only once it has left", function()
                        local traffic                              = require("brain.policies.traffic")
                        local snap, bound                          = state("warrior93")
                        snap.world.map, snap.world.x, snap.world.y = 22, 30, 26
                        local me                                   = snap.self.name
                        local other                                = "vacate-peer"
                        local steps                                = { { x = 30, y = 27 }, { x = 30, y = 26 }, { x = 30, y = 25 } }
                        local theirs                               = { { x = 30, y = 25 }, { x = 30, y = 25 }, { x = 31, y = 25 } }
                        local peer                                 = { x = 30, y = 25 }
                        bound.ally                                 = function(name)
                            return name == other and { oid = 9003, x = peer.x, y = peer.y } or nil
                        end
                        bound.direct(me, { id = "v", map = 22, steps = steps, done = 2, members = { me, other } })
                        bound.direct(other, { id = "v", map = 22, steps = theirs, done = 2, members = { me, other } })
                        local waits = traffic.follow(snap, bound)
                        peer.x      = 31
                        local walks = traffic.follow(snap, bound)
                        bound.direct(me, nil)
                        bound.direct(other, nil)
                        local dest = walks ~= nil and walks.dest or {}
                        return waits ~= nil and waits.kind == ACTION.HOLD and walks ~= nil and walks.kind == ACTION.MOVE and dest.x == 30 and dest.y == 25,
                            string.format("waits=%s walks=%s dest=%s,%s", tostring(waits and waits.kind),
                                tostring(walks and walks.kind), tostring(dest.x), tostring(dest.y))
                    end),
                    case("a bot walks its part of a plan step by step, waiting for the others to walk the step before", function()
                        local traffic                              = require("brain.policies.traffic")
                        local snap, bound                          = state("mage95")
                        snap.world.map, snap.world.x, snap.world.y = 22, 30, 26
                        local me                                   = snap.self.name
                        local other                                = "untangle-peer"
                        local steps                                = { { x = 30, y = 26 }, { x = 30, y = 26 }, { x = 29, y = 26 } }
                        local theirs                               = { { x = 30, y = 25 }, { x = 30, y = 26 }, { x = 30, y = 27 } }
                        local peer                                 = { x = 30, y = 25 }
                        bound.ally                                 = function(name)
                            return name == other and { oid = 9002, x = peer.x, y = peer.y } or nil
                        end
                        bound.direct(me, { id = "p", map = 22, steps = steps, done = 2, members = { me, other } })
                        bound.direct(other, { id = "p", map = 22, steps = theirs, done = 1, members = { me, other } })
                        local waits = traffic.follow(snap, bound)
                        peer.y      = 26
                        bound.direct(other, { id = "p", map = 22, steps = theirs, done = 2, members = { me, other } })
                        local walks = traffic.follow(snap, bound)
                        bound.direct(me, nil)
                        bound.direct(other, nil)
                        local dest = walks ~= nil and walks.dest or {}
                        return waits ~= nil and waits.kind == ACTION.HOLD and walks ~= nil and walks.kind == ACTION.MOVE and dest.x == 29 and dest.y == 26,
                            string.format("waits=%s walks=%s dest=%s,%s", tostring(waits and waits.kind),
                                tostring(walks and walks.kind), tostring(dest.x), tostring(dest.y))
                    end),
                    case("group plan does not assume zero mana", function()
                        local snap, bound = state("mage60")
                        local alone = ground.choose(snap, bound)
                        local party = ground.party({ snap }, bound, "SUPPLY")
                        return alone ~= nil and party ~= nil and alone.name == party.name,
                            tostring(alone and alone.name) .. " vs " .. tostring(party and party.name)
                    end),
                    case("the leader moves the rally inside onto its vanguard once the crew is at the door, and the vanguard goes in on that order alone", function()
                        local function order(away)
                            local snap, bound = recorded("trio3_vanguard_stale_rally")
                            for _, member in ipairs(snap.party) do
                                if away and member.self.name ~= snap.leader then
                                    member.world = { map = 1489, x = 37, y = 9 }
                                end
                            end
                            return party.entry(snap, bound,
                                party.profile(snap, bound, { kind = ACTION.HOLD, task = "FIELD" }))
                        end
                        local function enters(rally)
                            local snap, bound = recorded("trio3_vanguard_stale_rally")
                            for _, member in ipairs(snap.party) do
                                if rally ~= nil and member.self.name == snap.leader then
                                    member.rally = rally
                                end
                            end
                            local decision = decide.choose(snap, bound, nil, nil)
                            local dest     = decision ~= nil and decision.dest or {}
                            return decision ~= nil and decision.kind == ACTION.MOVE and (dest.maps or { dest.map })[1] == 1575
                        end
                        local inside, apart  = order(false), order(true)
                        local stale, ordered = enters(nil), inside ~= nil and enters(inside)
                        return inside ~= nil and inside.name == "sim1_0" and inside.map == 1575 and apart == nil and stale == false and ordered,
                            string.format("inside=%s@%s:%s,%s apart=%s stale=%s ordered=%s",
                                tostring(inside and inside.name), tostring(inside and inside.map),
                                tostring(inside and inside.x),
                                tostring(inside and inside.y), tostring(apart ~= nil), tostring(stale), tostring(ordered))
                    end),
                    case("a follower meets where the leader's rally point says, not at the leader", function()
                        local function decided(rally_at_self)
                            local snap, bound = recorded("poet_walks_in_alone")
                            snap.world.map, snap.world.x, snap.world.y, snap.world.mobs = 14, 137, 88, {}
                            snap.self.struck, snap.self.hp, snap.self.mp = nil, snap.self.max_hp, snap.self.max_mp
                            for _, member in ipairs(snap.party) do
                                if member.self.name == snap.leader then
                                    member.world, member.heading, member.task = { map = 93, x = 25, y = 23 }, nil,
                                        "FIELD"
                                    member.rally = rally_at_self and { name = snap.self.name, map = 14, x = 137, y = 88 } or { name = member.self.name, map = 93, x = 25, y = 23 }
                                end
                            end
                            local decision = decide.choose(snap, bound, nil, nil)
                            local dest = decision ~= nil and decision.dest or {}
                            return decision, dest
                        end
                        local stay, _ = decided(true)
                        local go, dest = decided(false)
                        return stay ~= nil and stay.kind == ACTION.HOLD and go ~= nil and go.kind == ACTION.MOVE and (dest.map == 93 or (dest.maps or {})[1] ~= nil),
                            string.format("stay=%s go=%s", tostring(stay and stay.kind), tostring(go and go.kind))
                    end),
                    case("a leader at a door it reaches round a wall walks the way to it, not a move it has already made", function()
                        local snap, bound                                           = state("mage3")
                        local mate                                                  = state("mage3")
                        mate.self.name                                              = mate.self.name .. "b"
                        snap.world.map, snap.world.x, snap.world.y, snap.world.mobs = 632, 11, 28, {}
                        mate.world.map, mate.world.x, mate.world.y                  = 22, 20, 20
                        snap.record.memory.commit                                   = "천상계제이계"
                        snap.buffs                                                  = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell ~= nil and spell.role == "BUFF" then
                                table.insert(snap.buffs, learned.name)
                            end
                        end
                        snap.party     = { party.profile(mate, bound, nil) }
                        snap.group     = { snap.self.name, mate.self.name }
                        snap.leader    = snap.self.name
                        local decision = decide.choose(snap, bound, nil, nil)
                        local dest     = decision ~= nil and decision.dest or {}
                        local made     = decision ~= nil and decision.kind == ACTION.MOVE and dest.map == snap.world.map and dest.x ~= nil and
                            math.abs(dest.x - snap.world.x) + math.abs(dest.y - snap.world.y) <= (dest.range or 0)
                        return decision ~= nil and made == false,
                            string.format("kind=%s dest=%s,%s range=%s steps=%s", tostring(decision and decision.kind),
                                tostring(dest.x), tostring(dest.y), tostring(dest.range), tostring(dest.steps))
                    end),
                    case("a leader deep inside stays and the member comes to it", function()
                        local snap, bound = recorded("leader_waits_deep")
                        snap.world.map, snap.world.x, snap.world.y, snap.world.mobs = 93, 25, 23, {}
                        snap.self.struck, snap.self.hp, snap.self.mp = nil, snap.self.max_hp, snap.self.max_mp
                        for _, member in ipairs(snap.party) do
                            if member.self.name == "sim1_64" then
                                member.world, member.heading, member.task = { map = 14, x = 137, y = 88 }, nil, "FIELD"
                            else
                                member.world, member.heading, member.task = { map = 93, x = 24, y = 23 }, nil, "FIELD"
                            end
                        end
                        local rally = party.rally(snap, bound)
                        local decision = decide.choose(snap, bound, nil, nil)
                        return rally ~= nil and rally.name == snap.self.name,
                            string.format("rally=%s cost=%s kind=%s", tostring(rally and rally.name),
                                tostring(rally and rally.cost),
                                tostring(decision and decision.kind))
                    end),
                    case("a leader waits only when the rally point is itself", function()
                        local together = require("brain.trees.together")
                        local snap, bound = recorded("leader_waits_in_town")
                        local rally = party.rally(snap, bound)
                        local step = together.to_rally(snap, bound)
                        if rally == nil then
                            return false, "premise: group not scattered"
                        end
                        local waits = step ~= nil and step.kind == ACTION.HOLD
                        return waits == (rally.name == snap.self.name),
                            string.format("rally=%s step=%s", tostring(rally.name),
                                tostring(step and step.kind))
                    end),
                    case("a member resting under attack is not pinned unless its moves fail", function()
                        local snap, bound = recorded("healer_rests_struck")
                        local span = snap.pace.swing or data.swing
                        if snap.self.struck == nil or snap.self.struck > span then
                            snap.self.struck = 0
                        end
                        if snap.party[1] == nil then
                            return false, "premise: no crew"
                        end
                        snap.party[1].world = { map = 3178, x = 79, y = 35 }
                        local resting = party.profile(snap, bound, { task = "REST", kind = ACTION.USE }).pinned
                        snap.record.memory.blocked = { at = snap.now, since = snap.now, map = snap.world.map }
                        local blocked = party.profile(snap, bound,
                            { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { snap.world.map } } }).pinned
                        return resting ~= true and blocked == true,
                            string.format("resting=%s blocked=%s", tostring(resting), tostring(blocked))
                    end),
                    case("a planned route follows where the bot stands on its map", function()
                        local value = require("brain.policies.value")
                        local snap, bound = recorded("leader_gate_flips")
                        snap.world.map, snap.world.x, snap.world.y, snap.world.mobs = 3178, 109, 7, {}
                        local view = setmetatable({
                            path = function(where, perilous, shunned, origin)
                                local x = (origin or snap.world).x
                                local hop = x < 150 and 22 or 3180
                                return {
                                    dest = 2263,
                                    x = 5,
                                    y = 5,
                                    cost = 40,
                                    path = { { dest = hop, x = x, y = 7, ax = 1, ay = 1 }, { dest = 2263, x = 3, y = 3, ax = 5, ay = 5 } }
                                }
                            end,
                        }, { __index = bound })
                        local worth = value.baseline(snap, view)
                        local near = value.trip(snap, view, { maps = { 2263 } }, worth)
                        snap.world.x, snap.world.y = 218, 107
                        local far = value.trip(snap, view, { maps = { 2263 } }, worth)
                        local function first(trip)
                            return trip ~= nil and trip.route ~= nil and trip.route.path ~= nil and trip.route.path[1] ~= nil and trip.route.path[1].dest or nil
                        end
                        return first(near) == 22 and first(far) == 3180,
                            string.format("near=%s far=%s", tostring(first(near)), tostring(first(far)))
                    end),
                    case("mana need is zero without a mana skill", function()
                        local snap, bound = state("warrior63")
                        local plan = ground.choose(snap, bound)
                        if plan == nil then
                            return false, "premise: no ground"
                        end
                        snap.world.map = plan.floors[1].map
                        snap.spells = {}
                        local ok, need = pcall(require("brain.tasks.rest").mana_need, snap, bound)
                        return ok and need ~= nil and need >= 0, tostring(need)
                    end),
                    case("a failed reach query is not remembered as nowhere to go", function()
                        local g = require("brain.policies.ground")
                        local snap, bound = recorded("rogue_no_food")
                        snap.world.x, snap.world.y = 7, 7
                        local target = { floors = { { map = 65001 } } }
                        local fails = true
                        local view = setmetatable({
                            reach = function(_, _, from)
                                if fails then
                                    return nil
                                end
                                return { [from.map] = true, [65001] = true }
                            end,
                        }, { __index = bound })
                        local during = g.reachable(snap, view, target)
                        fails = false
                        local after = g.reachable(snap, view, target)
                        return during == false and after == true,
                            string.format("during=%s after=%s", tostring(during), tostring(after))
                    end),
                    case("reachable grounds follow the region of the map the bot stands in", function()
                        local g = require("brain.policies.ground")
                        local snap, bound = recorded("rogue_no_food")
                        local target = { floors = { { map = 65000 } } }
                        local view = setmetatable({
                            reach = function(_, _, from)
                                return from.x == 1 and { [from.map] = true } or { [from.map] = true, [65000] = true }
                            end,
                            region = function(_, x)
                                return 65000 + x
                            end,
                        }, { __index = bound })
                        snap.world.x, snap.world.y = 1, 1
                        local enclosed = g.reachable(snap, view, target)
                        snap.world.x = 2
                        local open = g.reachable(snap, view, target)
                        return enclosed == false and open == true,
                            string.format("enclosed=%s open=%s", tostring(enclosed), tostring(open))
                    end),
                    case("map 22 reaches gogundo hunt floors by ferry and the path names the boarding hop", function()
                        local snap, bound = state("warrior99")
                        snap.world.map, snap.world.x, snap.world.y = 22, 16, 103
                        local jungle = 1612
                        local beach = 1599
                        local known = bound.reach({}, {}, {
                            map = 22,
                            x = 16,
                            y = 103,
                            level = snap.self.level,
                        })
                        local path = bound.path({ maps = { jungle } }, {}, {}, {
                            map = 22,
                            x = 16,
                            y = 103,
                            level = snap.self.level,
                        })
                        local ferry_hop = false
                        for _, hop in ipairs(path ~= nil and path.path or {}) do
                            ferry_hop = ferry_hop or hop.ferry == true
                        end
                        return known[jungle] == true and known[beach] == true and path ~= nil and ferry_hop and path.cost > 0,
                            string.format("jungle=%s beach=%s path=%s ferry=%s cost=%s",
                                tostring(known[jungle]), tostring(known[beach]), tostring(path ~= nil),
                                tostring(ferry_hop), tostring(path and path.cost))
                    end),
                    case("a 99 crew can hold a gogundo ground from town once ferry opens the way", function()
                        local function crew_of(names)
                            local lead, bound = state(names[1])
                            lead.world.map, lead.world.x, lead.world.y = 22, 16, 103
                            lead.party, lead.group = {}, { lead.self.name }
                            local members = { lead }
                            for i = 2, #names do
                                local mate = state(names[i])
                                mate.world.map, mate.world.x, mate.world.y = 22, 16, 103
                                table.insert(lead.party, party.profile(mate, bound, nil))
                                table.insert(lead.group, mate.self.name)
                                table.insert(members, mate)
                            end
                            lead.leader = lead.self.name
                            return members, bound
                        end
                        local members, bound = crew_of({ "warrior99", "poet99", "mage99" })
                        local jungle = ground.hold(members, bound, "고균도열대림")
                        local beach = ground.hold(members, bound, "고균도-가릉도해변")
                        local flame = ground.hold(members, bound, "폭염도화산굴")
                        local plan = ground.party(members, bound, "REFILL")
                        local island_rate = -1
                        local island_name = nil
                        for _, option in ipairs(plan ~= nil and plan.options or {}) do
                            local name = option.name or ""
                            if string.find(name, "고균", 1, true) or string.find(name, "가릉", 1, true) or string.find(name, "폭염", 1, true) then
                                if (option.rate or 0) > island_rate then
                                    island_rate = option.rate or 0
                                    island_name = name
                                end
                            end
                        end
                        local island = plan ~= nil and
                            (string.find(plan.name, "고균", 1, true) ~= nil or string.find(plan.name, "가릉", 1, true) ~= nil or string.find(plan.name, "폭염", 1, true) ~= nil)
                        return jungle ~= nil and beach ~= nil and island_name ~= nil,
                            string.format("jungle=%s beach=%s flame=%s pick=%s island=%s rate=%.0f best_island=%s ir=%.0f",
                                tostring(jungle and jungle.name), tostring(beach and beach.name),
                                tostring(flame and flame.name), tostring(plan and plan.name),
                                tostring(island), plan and plan.rate or -1,
                                tostring(island_name), island_rate)
                    end),
                    case("a pinned ground overrides mainland ranking", function()
                        local function crew_of(names)
                            local lead, bound = state(names[1])
                            lead.world.map, lead.world.x, lead.world.y = 22, 16, 103
                            lead.party, lead.group = {}, { lead.self.name }
                            local members = { lead }
                            for i = 2, #names do
                                local mate = state(names[i])
                                mate.world.map, mate.world.x, mate.world.y = 22, 16, 103
                                table.insert(lead.party, party.profile(mate, bound, nil))
                                table.insert(lead.group, mate.self.name)
                                table.insert(members, mate)
                            end
                            lead.leader = lead.self.name
                            return members, bound
                        end
                        local members, bound = crew_of({ "warrior99", "poet99", "mage99" })
                        local natural = ground.party(members, bound, "REFILL")
                        for _, member in ipairs(members) do
                            member.record.memory.ground = "고균도절벽"
                            member.record.memory.commit = "고균도절벽"
                        end
                        local forced = require("brain.policies.party").compute(members[1], bound)
                        return forced ~= nil and forced.name == "고균도절벽" and (natural == nil or natural.name ~= "고균도절벽"),
                            string.format("natural=%s forced=%s", tostring(natural and natural.name),
                                tostring(forced and forced.name))
                    end),
                    case("one region of a map is asked for its reach once, wherever the bot stands in it", function()
                        local g = require("brain.policies.ground")
                        local snap, bound = recorded("rogue_no_food")
                        local target = { floors = { { map = 64999 } } }
                        local asked = 0
                        local view = setmetatable({
                            reach = function(_, _, from)
                                asked = asked + 1
                                return { [from.map] = true, [64999] = true }
                            end,
                            region = function()
                                return 64999
                            end,
                        }, { __index = bound })
                        snap.world.x, snap.world.y = 3, 3
                        local first = g.reachable(snap, view, target)
                        snap.world.x = 4
                        local second = g.reachable(snap, view, target)
                        return first == true and second == true and asked == 1, string.format("asked=%d", asked)
                    end),
                    case("replay snapshot", function()
                        local path = os.getenv("UNIT_REPLAY")
                        if path == nil then
                            return true, "no snapshot"
                        end
                        local trace = require("sim.trace")
                        local snap = dofile(path)
                        local _, brain_ = shared()
                        local bound = facts.bind(brain_, snap)
                        local nodes, decision = trace.nodes(require("brain.trees.main"), function(s, b)
                            return decide.choose(s, b, nil, nil)
                        end, snap, bound)
                        local out = io.open(os.getenv("UNIT_REPLAY_OUT") or (path .. ".replay.txt"), "w")
                        out:write("decision " .. trace.described(decision) .. "\n")
                        for _, line in ipairs(nodes) do
                            out:write(line .. "\n")
                        end
                        out:close()
                        return true, trace.described(decision)
                    end),
                    case("recent moments keep the last decisions and redecide to the same choice", function()
                        local moments     = require("sim.moments")
                        local trace       = require("sim.trace")
                        local snap, bound = recorded("vanguard_wall_prey")
                        local _, brain_   = shared()
                        local decision    = decide.choose(snap, bound, nil, nil)
                        local actor       = {
                            options = { recent = 3 },
                            session = {
                                actors = {},
                                occupants = {},
                                seed = 1,
                                roster = function()
                                    return {}
                                end
                            },
                            base    = { self = { name = snap.self.name } },
                            clock   = 0,
                        }
                        for index = 1, 5 do
                            actor.clock = index
                            moments.keep(actor, snap, bound, decision)
                        end
                        local path = "logs/brain_unit.moments"
                        moments.spill(actor, path)
                        local kept = {}
                        for line in io.lines(path) do
                            table.insert(kept, load(line)())
                        end
                        os.remove(path)
                        if #kept ~= 3 then
                            return false, "kept " .. #kept
                        end
                        local _, again = moments.redo(brain_, kept[3])
                        return kept[1].t == 3 and kept[3].t == 5 and kept[3].chose == trace.described(decision) and trace.described(again) == kept[3].chose,
                            string.format("first=%s last=%s chose=%s again=%s", tostring(kept[1].t), tostring(kept[3].t),
                                tostring(kept[3].chose), trace.described(again))
                    end),
                    case("a broken rule is kept from its first moment to its last, each break on its own", function()
                        local rules   = require("sim.world.rules")
                        local emitted = {}
                        local actor   = {
                            clock   = 1000,
                            active  = { map = { id = 7 } },
                            options = {},
                            base    = { self = { name = "unit" } },
                            session = { actors = {} },
                            emit    = function(_, record)
                                table.insert(emitted, record)
                            end,
                        }
                        rules.note(actor, "apart", true)
                        actor.clock = 3000
                        rules.note(actor, "apart", true)
                        local open = rules.open(actor)
                        actor.clock = 4000
                        rules.note(actor, "apart", false)
                        actor.clock = 5000
                        rules.note(actor, "apart", true)
                        actor.clock = 5500
                        rules.flush(actor)
                        return
                            #open == 1 and open[1].from == 1000 and #emitted == 2 and emitted[1].from == 1000 and emitted[1].to == 4000 and emitted[2].from == 5000 and
                            emitted[2].to == 5500 and #rules.open(actor) == 0,
                            string.format("open=%d emitted=%d first=%s-%s", #open, #emitted,
                                tostring(emitted[1] and emitted[1].from), tostring(emitted[1] and emitted[1].to))
                    end),
                    case("a striker's damage spell at a mob on its poet is a draw, at any other mob it is recorded", function()
                        local rules    = require("sim.world.rules")
                        local snap     = state("warrior63")
                        local poet     = {
                            me     = { x = snap.world.x + 2, y = snap.world.y, dead = false },
                            spells = {},
                            base   = { self = { name = "poet" } },
                        }
                        local mob      = { x = snap.world.x + 3, y = snap.world.y, locked = poet.me, dead = false }
                        local world    = { map = { id = snap.world.map }, mobs = { [9] = mob } }
                        local actor    = {
                            clock   = 0,
                            me      = { x = snap.world.x, y = snap.world.y, dead = false },
                            active  = world,
                            spells  = snap.spells,
                            options = {},
                            base    = { self = { name = snap.self.name } },
                            emit    = function()
                            end,
                        }
                        local group    = { members = { [actor] = true, [poet] = true } }
                        actor.session  = {
                            actors   = { actor, poet },
                            profiles = {},
                            group    = function()
                                return group
                            end,
                        }
                        poet.active    = world
                        local decision = { kind = ACTION.ATTACK, key = "백열장", oid = 9, task = "FIELD" }
                        rules.check(actor, snap, decision)
                        local drawing = #rules.open(actor)
                        mob.locked    = nil
                        rules.check(actor, snap, decision)
                        local open = rules.open(actor)
                        return drawing == 0 and #open == 1 and open[1].rule == "strike_spell",
                            string.format("drawing=%d open=%d rule=%s", drawing, #open,
                                tostring(open[1] and open[1].rule))
                    end),
                    case("the crewmate with the greatest heal for others is the healer, whatever small heal the others know", function()
                        local rules    = require("sim.world.rules")
                        local snap     = state("poet65")
                        local warrior  = {
                            me     = { x = snap.world.x - 1, y = snap.world.y, dead = false },
                            spells = state("warrior63").spells,
                            base   = { self = { name = "warrior" } },
                        }
                        local actor    = {
                            clock   = 0,
                            me      = { x = snap.world.x, y = snap.world.y, dead = false },
                            spells  = snap.spells,
                            options = {},
                            base    = { self = { name = snap.self.name } },
                            emit    = function()
                            end,
                        }
                        local mob      = { x = snap.world.x + 1, y = snap.world.y, locked = actor.me, dead = false }
                        local world    = { map = { id = snap.world.map }, mobs = { [9] = mob } }
                        local group    = { members = { [actor] = true, [warrior] = true } }
                        actor.active   = world
                        warrior.active = world
                        actor.session  = {
                            actors   = { actor, warrior },
                            profiles = {},
                            group    = function()
                                return group
                            end,
                        }
                        rules.check(actor, snap, { kind = ACTION.ATTACK, key = "화염주", oid = 9, task = "DEFEND" })
                        local open = {}
                        for _, entry in ipairs(rules.open(actor)) do
                            open[entry.rule] = true
                        end
                        return open.healer_struck == true and open.fuel_spell == true and open.strike_spell == nil,
                            string.format("healer_struck=%s fuel_spell=%s strike_spell=%s", tostring(open.healer_struck),
                                tostring(open.fuel_spell), tostring(open.strike_spell))
                    end),
                    case("a mage whose heal is weaker than its attack spell is no healer for the record", function()
                        local rules    = require("sim.world.rules")
                        local snap     = state("mage60")
                        local warrior  = {
                            me     = { x = snap.world.x - 1, y = snap.world.y, dead = false },
                            spells = state("warrior63").spells,
                            base   = { self = { name = "warrior" } },
                        }
                        local actor    = {
                            clock   = 0,
                            me      = { x = snap.world.x, y = snap.world.y, dead = false },
                            spells  = snap.spells,
                            options = {},
                            base    = { self = { name = snap.self.name } },
                            emit    = function()
                            end,
                        }
                        local mob      = { x = snap.world.x + 1, y = snap.world.y, locked = actor.me, dead = false }
                        local world    = { map = { id = snap.world.map }, mobs = { [9] = mob } }
                        local group    = { members = { [actor] = true, [warrior] = true } }
                        actor.active   = world
                        warrior.active = world
                        actor.session  = {
                            actors   = { actor, warrior },
                            profiles = {},
                            group    = function()
                                return group
                            end,
                        }
                        rules.check(actor, snap, { kind = ACTION.ATTACK, key = "화염주", oid = 9, task = "DEFEND" })
                        local open = {}
                        for _, entry in ipairs(rules.open(actor)) do
                            open[entry.rule] = true
                        end
                        return open.healer_struck == nil and open.fuel_spell == nil,
                            string.format("healer_struck=%s fuel_spell=%s", tostring(open.healer_struck),
                                tostring(open.fuel_spell))
                    end),
                    case("a vanguard takes the skeletons a few steps round from its poet before it leaves the floor", function()
                        local snap, bound = recorded("vanguard_leaves_near_skeletons")
                        local near        = { [79] = true, [26] = true, [65] = true, [43] = true }
                        local plan        = party.plan(snap, bound)
                        local targets     = {}
                        for _, floor in ipairs(plan.floors) do
                            if floor.map == snap.world.map then
                                targets = floor.targets
                            end
                        end
                        local found = require("brain.tasks.field").target(snap, bound, targets)
                        data.trace  = true
                        decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        data.trace = false
                        local path = rows[1] ~= nil and rows[1].path or ""
                        return found ~= nil and near[found.mob.oid] == true and string.find(path, "next_floor", 1, true) == nil,
                            string.format("prey=%s path=%s", tostring(found and found.mob.oid), path)
                    end),
                    case("a vanguard takes no prey across a wall from its poet, though the wall is within sight", function()
                        local snap, bound = recorded("vanguard_wall_prey")
                        local poet        = snap.party[1]
                        local escort      = require("brain.policies.escort")
                        local across      = 0
                        for _, mob in ipairs(snap.world.mobs) do
                            local seen  = math.abs(mob.x - poet.world.x) <= data.sight.x and math.abs(mob.y - poet.world.y) <= data.sight.y
                            local steps = escort.steps(snap, bound, party.members(snap)[1], { { x = mob.x, y = mob.y } })
                                [1]
                            if seen and type(steps) == "number" and steps > data.sight.x + data.sight.y then
                                across = across + 1
                            end
                        end
                        if across == 0 then
                            return false, "premise: no prey across a wall in the poet's sight"
                        end
                        local plan   = party.plan(snap, bound)
                        local picked = require("brain.tasks.field").target(snap, bound, plan.floors[1].targets)
                        local walk   = picked ~= nil and escort.steps(snap, bound, party.members(snap)[1], { { x = picked.mob.x, y = picked.mob.y } })
                            [1] or nil
                        return picked == nil or (type(walk) == "number" and walk <= math.min(data.sight.x, data.sight.y)),
                            string.format("across=%d picked=%s walk=%s", across, tostring(picked and picked.mob.oid),
                                tostring(walk))
                    end),
                    case("a caster shoots a mob across a wall from beside its poet, where a hitter would walk round", function()
                        local wall, seen          = recorded("vanguard_wall_prey")
                        wall.record.memory.commit = "국내해골굴"
                        local snap, bound         = state("mage60")
                        local targets             = party.plan(wall, seen).floors[1].targets
                        for _, floor in ipairs(party.plan(wall, seen).floors) do
                            if floor.map == wall.world.map then
                                targets = floor.targets
                            end
                        end
                        snap.world                = wall.world
                        snap.party                = wall.party
                        snap.group                = wall.group
                        snap.leader               = wall.leader
                        snap.record.memory.commit = wall.record.memory.commit
                        snap.self.mp              = snap.self.max_mp
                        local escort              = require("brain.policies.escort")
                        local picked              = require("brain.tasks.field").target(snap, bound, targets)
                        local walk                = picked ~= nil and escort.steps(snap, bound, party.members(snap)[1], { { x = picked.mob.x, y = picked.mob.y } })
                            [1] or nil
                        return picked ~= nil and picked.choice.approach ~= true and type(walk) == "number" and walk > data.sight.x + data.sight.y,
                            string.format("picked=%s key=%s approach=%s walk=%s", tostring(picked and picked.mob.oid),
                                tostring(picked and picked.choice.key), tostring(picked and picked.choice.approach),
                                tostring(walk))
                    end),
                    case("walker keeps off the tiles beside a threat, also after it steps into the way", function()
                        local results = {}
                        for _, setup in ipairs({ { from = { 4, 2 } }, { from = { 4, 0 }, to = { 4, 2 }, at = 500 } }) do
                            local walker, threat = threatened_walk(9, 5, setup)
                            local walked, reason = walker:walk({ map = 1, x = 8, y = 2, range = 0 }, { [7] = true })
                            table.insert(results, string.format("%s:%s:%d:%d,%d", tostring(walked), reason,
                                walker.closest, walker.me.x, walker.me.y))
                            if walked ~= true or walker.closest < 2 or walker.me.x ~= 8 or walker.me.y ~= 2 then
                                return false, table.concat(results, " ")
                            end
                        end
                        return true, table.concat(results, " ")
                    end),
                    case("an aggressive kind I beat only over more time than its kill is worth is a threat to walk around, not for a ghost", function()
                        local danger      = require("brain.policies.danger")
                        local snap, bound = state("warrior10")
                        table.insert(snap.world.mobs, mob_named("까만소", 16, 10, 900))
                        local alive     = danger.threats(snap, bound)
                        snap.self.ghost = true
                        local ghost     = danger.threats(snap, bound)
                        return #alive == 1 and alive[1] == 432 and #ghost == 0,
                            string.format("alive=%d ghost=%d", #alive, #ghost)
                    end),
                    case("walker stops when a threat holds the only way and does not move", function()
                        local walker         = threatened_walk(9, 1, { from = { 4, 0 } })
                        local walked, reason = walker:walk({ map = 1, x = 8, y = 0, range = 0 }, { [7] = true })
                        return walked == false and reason == "THREATENED" and walker.me.x < 3,
                            string.format("%s:%s:%d", tostring(walked), reason, walker.me.x)
                    end),
                    case("walker waits for a threat holding the only way to move off, then goes on", function()
                        local walker         = threatened_walk(15, 1,
                            { from = { 5, 0 }, to = { 12, 0 }, at = 1000, speed = 1000 })
                        local walked, reason = walker:walk({ map = 1, x = 4, y = 0, range = 0 }, { [7] = true })
                        return walked == true and walker.me.x == 4 and walker.clock >= 1000,
                            string.format("%s:%s:%d:%d", tostring(walked), reason, walker.me.x, walker.clock)
                    end),
                    case("walker kept off by a threat that stays is not held by another one moving elsewhere", function()
                        local walker = threatened_walk(9, 5, { from = { 2, 2 }, speed = 1000 })
                        local other  = { x = 8, y = 0, data = { id = 7, speed = 1000 } }
                        walker.active.map:enter(other)
                        walker.active.mobs[2] = other
                        local ticks           = 0
                        walker.advance        = function(self, duration)
                            self.clock = self.clock + duration
                            ticks      = ticks + 1
                            if ticks <= 10 then
                                self.active.map:shift(other, 8, ticks % 2)
                            end
                        end
                        local walked, reason  = walker:walk({ map = 1, x = 1, y = 2, range = 0 }, { [7] = true })
                        return walked == false and reason == "THREATENED" and walker.clock == 1000,
                            string.format("%s:%s:clock=%d", tostring(walked), reason, walker.clock)
                    end),
                    case("an approach goes no way round bodies longer than its walk by more than the leeway", function()
                        local function approach(rows)
                            local walker         = threatened_walk(9, 5, { from = { 6, 0 } })
                            walker.me.x          = 0
                            walker.me.y          = 0
                            walker.active.killed = {}
                            for y = 0, rows - 1 do
                                walker.active.map:enter({ x = 3, y = y })
                            end
                            return walker:engage(1, 5, 7), walker.me.x, walker.me.y
                        end
                        local held, hx, hy = approach(4)
                        local gone, gx, gy = approach(2)
                        return held == "UNREACHABLE" and hx == 0 and hy == 0 and gone == "APPROACHED" and gx + gy == 5,
                            string.format("held=%s at %d,%d gone=%s at %d,%d", tostring(held), hx, hy, tostring(gone), gx,
                                gy)
                    end),
                    case("a strike walked to carries the leeway of a walk, with no spell to reach the mob from afar", function()
                        local snap, bound = recorded("strike_round_the_bodies")
                        snap.self.hp      = snap.self.max_hp
                        local kept        = {}
                        for _, learned in ipairs(snap.spells) do
                            local role = (spells.spells[learned.name] or {}).role
                            if role ~= "ATTACK" and role ~= "AREA" then
                                table.insert(kept, learned)
                            end
                        end
                        snap.spells    = kept
                        local found    = battle.target(snap, bound, function(mob)
                            return mob.oid == 22
                        end)
                        local pick     = found ~= nil and battle.propose(found) or nil
                        local walked   = pick ~= nil and pick.kind == ACTION.MOVE
                        local maneuver = pick == nil and {} or walked and pick.dest or pick.maneuver or {}
                        return pick ~= nil and (walked or pick.kind == ACTION.ATTACK) and (maneuver.steps or 0) > 1 and maneuver.leeway == require("brain.policies.escort").reach(),
                            string.format("kind=%s key=%s steps=%s leeway=%s", tostring(pick and pick.kind),
                                tostring(pick and pick.key),
                                tostring(maneuver.steps), tostring(maneuver.leeway))
                    end),
                    case("a leap that lands at random takes a tile its door leads to", function()
                        local enums   = require("sim.world.runtime").enums()
                        local closed  = "\0\1\0\0\0"
                        local map     = require("sim.world.map").new(1,
                            { width = 5, height = 1, blocked = closed, collisions = string.rep("\0", 5) }, enums)
                        local world   = {
                            map = map,
                            place = function(_, object, x, y)
                                object.x, object.y = x, y
                            end,
                        }
                        local actor   = setmetatable({
                            me = { stats = { kills = 0, taken = 0, swings = 0, hits = 0 }, exp = 0 },
                            clock = 0,
                            visits = {},
                            base = { world = { map = 2, x = 0, y = 0 }, self = { level = 1 } },
                            session = {
                                profiles = {},
                                world = function()
                                    return world
                                end,
                            },
                            mind = {
                                route = function()
                                    return { dest = 1, x = 3, y = 0 }
                                end,
                                region = function(_, _, x)
                                    return x == 0 and 1 or (x >= 2 and 2 or 0)
                                end,
                            },
                        }, { __index = driver.Actor })
                        local random  = math.random
                        math.random   = function()
                            return 1
                        end
                        local entered = actor:enter(1)
                        math.random   = random
                        return entered == true and actor.me.x == 2,
                            string.format("%s at %s", tostring(entered), tostring(actor.me.x))
                    end),
                    case("walker waits for a crewmate ahead in a corridor", function()
                        local enums = require("sim.world.runtime").enums()
                        local function walk(leaves)
                            local map   = require("sim.world.map").new(1,
                                { width = 3, height = 1, blocked = "\0\0\0", collisions = {} }, enums)
                            local world = { map = map, characters = {}, enums = enums }
                            local mate  = { x = 1, y = 0 }
                            map:enter(mate)
                            world.characters[mate] = true
                            local walker = setmetatable({
                                    active = world,
                                    me = { x = 0, y = 0 },
                                    clock = 0,
                                    ends = 60000,
                                    pace = { step = 250 },
                                    session = { group = function() return nil end }
                                },
                                { __index = driver.Actor })
                            walker.advance = function(self, duration)
                                self.clock = self.clock + duration
                                if leaves ~= nil and self.clock >= leaves then
                                    map:shift(mate, 2, 0)
                                end
                            end
                            walker.me.dead = false
                            return walker:yielded(enums.DIRECTION.RIGHT, 2), walker.clock
                        end
                        local moved, waited = walk(500)
                        local stuck, gave = walk(nil)
                        return moved and waited == 500 and stuck == false and gave == 500,
                            string.format("moved=%s waited=%d stuck=%s gave=%d", tostring(moved), waited, tostring(stuck),
                                gave)
                    end),
                    case("imminent damage counts only worn protection", function()
                        local bare = state("poet65")
                        surround(bare, "양철인형", 1)
                        local worn = state("poet65")
                        worn.buffs = { "보호" }
                        surround(worn, "양철인형", 1)
                        local attackers = { { mob = bare.world.mobs[1], count = 1 } }
                        local left, right = combat.imminent(bare, attackers), combat.imminent(worn, attackers)
                        return left > right * 1.5, string.format("bare=%.0f worn=%.0f", left, right)
                    end),
                    case("imminent damage covers one critical back attack", function()
                        local snap = state("poet65")
                        surround(snap, "양철인형", 2)
                        local need = combat.mitigate(270, snap.self.phydef or 0, 0) * data.critical.factor * 2
                        local got  = battle.closing(snap)
                        return got >= need, string.format("closing=%.0f need=%.0f", got, need)
                    end),
                    case("no charge when the hp cost leaves less than the next blow", function()
                        local snap, bound = state("poet65", { hp = 1375, mp = 363 })
                        local mob         = surround(snap, "양철인형", 2)
                        local pick        = battle.choose(snap, bound, mob, true)
                        return pick ~= nil and pick.key ~= "CHARGE", tostring(pick and pick.key)
                    end),
                    case("charge when low on mana with safe hp", function()
                        local snap, bound = state("poet65", { mp = 35 })
                        local mob         = surround(snap, "목각인형", 1)
                        local pick        = battle.choose(snap, bound, mob, true)
                        return pick ~= nil and pick.key == "CHARGE", tostring(pick and pick.key)
                    end),
                    case("a charge is weighed by its chance of success", function()
                        local rest     = require("brain.tasks.rest")
                        local recovery = require("brain.policies.recovery")
                        local function weighed(int)
                            local snap, bound = state("poet65", { mp = 35, hp = 2400, int = int })
                            local slot        = recovery.spells(snap).charge
                            return rest.worth(snap, bound, { kind = ACTION.CAST, slot = slot.slot }, false)
                        end
                        local plain = weighed(65)
                        local surer = weighed(255)
                        return plain > 0 and surer > plain, string.format("int65=%.1f int255=%.1f", plain, surer)
                    end),
                    case("a party plan tells a member refilled from dry whichever is asked first", function()
                        local function team()
                            local snap, bound                          = state("rogue50", { mp = 735, money = 70300 })
                            local poet                                 = state("poet65")
                            snap.world.map, snap.world.x, snap.world.y = 863, 13, 12
                            poet.world.map, poet.world.x, poet.world.y = 863, 14, 12
                            snap.party                                 = { party.profile(poet, bound, nil) }
                            snap.group                                 = { snap.self.name, poet.self.name }
                            snap.leader                                = snap.self.name
                            local members                              = { snap }
                            for _, member in ipairs(party.members(snap)) do
                                table.insert(members, member)
                            end
                            return members, bound
                        end
                        local first, bound  = team()
                        local refill        = ground.party(first, bound, "REFILL")
                        local dry           = ground.party(first, bound, "DRY")
                        local second, again = team()
                        local dried         = ground.party(second, again, "DRY")
                        local refilled      = ground.party(second, again, "REFILL")
                        if refill == nil or dry == nil or dried == nil or refilled == nil then
                            return false, "no plan"
                        end
                        local detail = string.format("refill=%.1f/%.1f dry=%.1f/%.1f", refill.rate, refilled.rate,
                            dry.rate, dried.rate)
                        local same = refill.rate == refilled.rate and dry.rate == dried.rate
                        return same and refill.rate > dry.rate, detail
                    end),
                    case("an ambush jumps a crewmate in the way, behind it or else beside it, never onto a warp", function()
                        local snap, bound = state("rogue50")
                        local facts = setmetatable({
                            floor = function()
                                return true
                            end,
                            warp = function()
                                return false
                            end,
                        }, { __index = bound })
                        local mate = state("poet65", { name = "vault_mate" })
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                        snap.party = { party.profile(mate, bound, nil) }
                        local behind = battle.vault(snap, facts, mate.world.x, mate.world.y)
                        table.insert(snap.world.mobs, mob_named("흑해골", snap.world.x + 2, snap.world.y, 901))
                        local beside = battle.vault(snap, facts, mate.world.x, mate.world.y)
                        local warped = battle.vault(snap, setmetatable({
                            warp = function()
                                return true
                            end,
                        }, { __index = facts }), mate.world.x, mate.world.y)
                        return
                            behind ~= nil and behind.x == snap.world.x + 2 and behind.y == snap.world.y and beside ~= nil and beside.x == snap.world.x + 1 and
                            beside.y == snap.world.y - 1 and warped == nil,
                            string.format("behind=%s,%s beside=%s,%s warped=%s", tostring(behind and behind.x),
                                tostring(behind and behind.y), tostring(beside and beside.x),
                                tostring(beside and beside.y),
                                tostring(warped ~= nil))
                    end),
                    case("heal instead of attacking when hp is low and mana is there", function()
                        local snap, bound = state("poet65", { hp = 850, mp = 423 })
                        without(snap, "혼마술")
                        local mob  = surround(snap, "양철인형", 1)
                        local pick = battle.choose(snap, bound, mob, true)
                        return pick ~= nil and pick.kind == "HEAL", tostring(pick and pick.key)
                    end),
                    case("an alarm during a cooldown loot keeps the loot running", function()
                        local snap, bound = state("poet65")
                        local mob = surround(snap, "양철인형", 4)
                        snap.self.struck = 100
                        snap.self.casted = 50
                        snap.record.memory.battle = { map = snap.world.map, oid = mob.oid }
                        snap.world.items = { { oid = 900, x = snap.world.x, y = snap.world.y, names = { "사슴고기" } } }
                        local found = require("brain.tree").run(require("brain.trees.main"), snap, bound)
                        local fresh = decide.choose(snap, bound, nil, nil)
                        local kept = decide.choose(snap, bound, "LOOT", nil)
                        return found ~= nil and found.name ~= "LOOT" and fresh ~= nil and fresh.task == "LOOT" and kept == nil,
                            string.format("found=%s fresh=%s kept=%s", tostring(found and found.name),
                                tostring(fresh and fresh.task), tostring(kept and kept.task))
                    end),
                    case("a still retaliating neighbour and an old blow do not make me flee", function()
                        local function commoner(struck, target)
                            local snap, bound                                              = state("warrior10")
                            snap.self.class, snap.self.level                               = "NONE", 5
                            snap.self.max_hp, snap.self.hp, snap.self.max_mp, snap.self.mp = 43, 43, 21, 21
                            snap.gear, snap.spells, snap.bag.items                         = {}, {}, {}
                            local stag                                                     = mob_named("숫사슴",
                                snap.world.x, snap.world.y - 1, 101)
                            local squirrel                                                 = mob_named("다람쥐",
                                snap.world.x, snap.world.y + 1, 102)
                            snap.world.mobs                                                = { stag, squirrel }
                            snap.record.memory.battle                                      = {
                                map = snap.world.map,
                                oid = target
                            }
                            snap.self.struck                                               = struck
                            return snap, bound, stag, squirrel
                        end
                        local snap, bound, stag, squirrel = commoner(120000, 102)
                        local decision = decide.choose(snap, bound, nil, nil)
                        local calm = decision ~= nil and decision.task ~= "ESCAPE" and battle.attacking(snap, stag) == false and battle.attacking(snap, squirrel) and
                            battle.pressed(snap) == false
                        local hit, _, _, bitten = commoner(500, 102)
                        local provoked, _, angry = commoner(500, 101)
                        return calm and battle.pressed(hit) and battle.attacking(provoked, angry) and battle.attacking(hit, bitten),
                            string.format("decision=%s stag=%s squirrel=%s pressed=%s hit=%s provoked=%s",
                                tostring(decision and decision.task), tostring(battle.attacking(snap, stag)),
                                tostring(battle.attacking(snap, squirrel)), tostring(battle.pressed(snap)),
                                tostring(battle.pressed(hit)), tostring(battle.attacking(provoked, angry)))
                    end),
                    case("a blocking mob is cleared only when I survive the fight, a 암사슴 where I can step off its blows", function()
                        local function survives(name, boxed)
                            local snap, bound                                              = state("warrior10")
                            snap.self.class, snap.self.level                               = "NONE", 5
                            snap.self.max_hp, snap.self.hp, snap.self.max_mp, snap.self.mp = 50, 50, 35, 35
                            snap.gear, snap.spells, snap.bag.items                         = {}, {}, {}
                            local x, y                                                     = snap.world.x, snap.world.y
                            local mob                                                      = mob_named(name, x + 1, y,
                                101)
                            snap.world.mobs                                                = { mob }
                            if boxed then
                                snap.world.occupied = { { x = x - 1, y = y }, { x = x, y = y - 1 }, { x = x, y = y + 1 } }
                            end
                            local choice = battle.choose(snap, bound, mob)
                            return choice ~= nil and choice.survives
                        end
                        local rabbit, deer, boxed = survives("토끼"), survives("암사슴"), survives("암사슴", true)
                        return rabbit and deer and boxed == false,
                            string.format("rabbit=%s deer=%s boxed=%s", tostring(rabbit), tostring(deer), tostring(boxed))
                    end),
                    case("an ambush never lands in a pocket I cannot walk out of", function()
                        local function offered(me, at)
                            local snap, bound = state("rogue50")
                            snap.world.map = 94
                            snap.world.x, snap.world.y = me[1], me[2]
                            snap.self.cloaked = true
                            local mob = mob_named("가재장", at[1], at[2], 101)
                            snap.world.mobs = { mob }
                            local before = data.trace
                            data.trace = true
                            local choice = battle.choose(snap, bound, mob, true)
                            data.trace = before
                            for _, entry in ipairs(choice ~= nil and choice.rivals or {}) do
                                if entry.key == "비영승보" then
                                    return true
                                end
                            end
                            return false
                        end
                        local open   = offered({ 10, 26 }, { 10, 25 })
                        local pocket = offered({ 2, 26 }, { 2, 25 })
                        local out    = offered({ 2, 24 }, { 2, 25 })
                        return open and pocket == false and out,
                            string.format("open=%s pocket=%s out=%s", tostring(open), tostring(pocket), tostring(out))
                    end),
                    case("a rogue a plan moves is offered no 비영승보, which would land it off the tile the plan has it on", function()
                        local function offered(planned)
                            battle.forget()
                            local snap, bound          = state("rogue50")
                            local me                   = snap.self.name
                            snap.world.map             = 94
                            snap.world.x, snap.world.y = 10, 26
                            snap.self.cloaked          = true
                            local mob                  = mob_named("가재장", 10, 25, 101)
                            snap.world.mobs            = { mob }
                            if planned then
                                bound.direct(me, {
                                    id = "a",
                                    map = 94,
                                    steps = { { x = 10, y = 26 }, { x = 10, y = 26 } },
                                    done = 1,
                                    made = snap.now,
                                    members = { me }
                                })
                            end
                            local before = data.trace
                            data.trace = true
                            local choice = battle.choose(snap, bound, mob, true)
                            data.trace = before
                            bound.direct(me, nil)
                            for _, entry in ipairs(choice ~= nil and choice.rivals or {}) do
                                if entry.key == "비영승보" then
                                    return true
                                end
                            end
                            return false
                        end
                        local free, kept = offered(false), offered(true)
                        return free == true and kept == false,
                            string.format("free=%s kept=%s", tostring(free), tostring(kept))
                    end),
                    case("an ambush is not offered when every tile it lands on is taken", function()
                        local function offered(crowd)
                            local snap, bound = state("rogue50")
                            snap.world.map = 94
                            snap.world.x, snap.world.y = 10, 26
                            snap.self.cloaked = true
                            local mob = mob_named("가재장", 10, 25, 101)
                            snap.world.mobs = { mob }
                            for index, spot in ipairs(crowd) do
                                table.insert(snap.world.mobs, mob_named("가재장", spot[1], spot[2], 200 + index))
                            end
                            local before = data.trace
                            data.trace = true
                            local choice = battle.choose(snap, bound, mob, true)
                            data.trace = before
                            for _, entry in ipairs(choice ~= nil and choice.rivals or {}) do
                                if entry.key == "비영승보" then
                                    return true
                                end
                            end
                            return false
                        end
                        local open  = offered({})
                        local one   = offered({ { 10, 24 }, { 11, 25 } })
                        local taken = offered({ { 10, 24 }, { 11, 25 }, { 9, 25 } })
                        return open and one and taken == false,
                            string.format("open=%s one=%s taken=%s", tostring(open), tostring(one), tostring(taken))
                    end),
                    case("healer does not walk to the crew at low hp", function()
                        local first, seen       = state("poet65")
                        local team              = state("warrior63")
                        first.party             = { party.profile(team, seen, nil) }
                        first.group             = { team.self.name, first.self.name }
                        first.leader            = team.self.name
                        local plan              = party.plan(first, seen)
                        local snap, bound       = state("poet65", { hp = 550, mp = 2200 })
                        local crew              = state("warrior63")
                        crew.world.map          = plan.floors[#plan.floors].map
                        snap.world.map          = plan.floors[1].map
                        snap.party              = { party.profile(crew, bound, nil) }
                        snap.party[1].plan      = plan
                        snap.group              = { crew.self.name, snap.self.name }
                        snap.leader             = crew.self.name
                        snap.self.struck        = snap.now
                        snap.record.memory.spot = {
                            map = snap.world.map,
                            x = snap.world.x,
                            y = snap.world.y,
                            at = snap
                                .now
                        }
                        surround(snap, "양철인형", 1)
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task ~= "FIELD",
                            tostring(pick and pick.task) .. " " .. tostring(pick and pick.kind)
                    end),
                    case("leader waits on the next floor while crew briefly recovers", function()
                        local snap, bound = apart_floors("rogue50", "poet65", { task = "REST" })
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.kind ~= ACTION.MOVE,
                            tostring(pick and pick.task) .. " " .. tostring(pick and pick.kind)
                    end),
                    case("leader goes back when crew is stuck", function()
                        local snap, bound = apart_floors("rogue50", "poet65", { task = "DEFEND", pinned = true })
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.kind == ACTION.MOVE,
                            tostring(pick and pick.task) .. " " .. tostring(pick and pick.kind)
                    end),
                    case("surrounded healer with no way to win escapes", function()
                        local snap, bound = state("poet65", { hp = 947, mp = 1023 })
                        local kept = {}
                        for _, item in ipairs(snap.bag.items) do
                            if require("brain.policies.recovery").restored(snap, require("brain.data.items")[item.name] or {}, "hp") <= 0 then
                                table.insert(kept, item)
                            end
                        end
                        snap.bag = { items = kept, used = #kept, capacity = snap.bag.capacity }
                        surround(snap, "해골", 2)
                        table.insert(snap.world.mobs, mob_named("칼든해골", snap.world.x, snap.world.y + 1, 111))
                        table.insert(snap.world.mobs, mob_named("칼든해골", snap.world.x, snap.world.y - 1, 112))
                        snap.self.struck = 0
                        snap.record.memory.spot = {
                            map = snap.world.map,
                            x = snap.world.x,
                            y = snap.world.y,
                            at = snap
                                .now
                        }
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("healthy bot with a winnable fight does not escape", function()
                        local snap, bound = state("warrior63")
                        surround(snap, "해골", 1)
                        snap.self.struck = 0
                        snap.record.memory.spot = {
                            map = snap.world.map,
                            x = snap.world.x,
                            y = snap.world.y,
                            at = snap
                                .now
                        }
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task ~= "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("leaving walks to a close gate rather than leap and walk back from the landing", function()
                        local means = leave_by("poet65", 3, false)
                        return means == "WALK", means
                    end),
                    case("leaving far from the gate leaps when the landing walk is shorter", function()
                        local means = leave_by("poet65", 200, false)
                        return means == "비영사천문", means
                    end),
                    case("a bot stuck beside a mob it kills alone breaks out and walks rather than leap", function()
                        local means = leave_by("rogue99", 3, true, nil, { "해골" })
                        return means == "WALK", means
                    end),
                    case("a bot stuck beside a mob it cannot beat leaps out", function()
                        local means = leave_by("poet65", 3, true, nil, { "흉노전사" })
                        return means ~= "WALK", means
                    end),
                    case("the ambush jumps a mob in front toward the walk's goal and never away from it", function()
                        local snap, bound                          = state("rogue99")
                        local ox, oy                               = open_ground(bound, 1575)
                        snap.world.map, snap.world.x, snap.world.y = 1575, ox, oy
                        snap.world.mobs                            = { mob_named("흉노전사", ox + 1, oy, 950) }
                        local ahead                                = battle.vault_toward(snap, bound, ox + 1, oy, ox + 6,
                            oy)
                        local behind                               = battle.vault_toward(snap, bound, ox + 1, oy, ox - 6,
                            oy)
                        return ahead ~= nil and ahead.x == ox + 2 and behind == nil,
                            string.format("ahead=%s behind=%s", tostring(ahead and (ahead.x .. "," .. ahead.y)),
                                tostring(behind ~= nil))
                    end),
                    case("leaving without the cardinal leap walks when the gate is very close", function()
                        local means = leave_by("poet65", 3, false, { "비영사천문" })
                        return means == "WALK", means
                    end),
                    case("trapped without the cardinal leap does not walk", function()
                        local means = leave_by("poet65", 3, true, { "비영사천문" })
                        return means == "귀환" or means == "노란비서", means
                    end),
                    case("leaving without the cardinal leap and far from the gate uses a scroll", function()
                        local means = leave_by("poet65", 200, false, { "비영사천문" })
                        return means == "귀환" or means == "노란비서", means
                    end),
                    case("a mana dose is bought by what a refill costs: the cheapest for a few drinks, a big one for many", function()
                        local supply = require("brain.tasks.supply")
                        local function dry(name, round, drop, unarmed)
                            local snap, bound = state(name)
                            for _, spell in ipairs(drop or {}) do
                                without(snap, spell)
                            end
                            if unarmed then
                                local worn = {}
                                for _, slot in ipairs(snap.gear) do
                                    if slot.type ~= "WEAPON" then
                                        table.insert(worn, slot)
                                    end
                                end
                                snap.gear = worn
                            end
                            local kept = {}
                            for _, item in ipairs(snap.bag.items) do
                                if (items[item.name] or {}).mp == nil then
                                    table.insert(kept, item)
                                end
                            end
                            snap.bag.items                          = kept
                            snap.bag.used                           = #kept
                            snap.pace.use                           = round
                            snap.self.mp                            = 0
                            local choice, _, _, _, _, _, _, _, kind = supply.order(snap, bound)
                            return kind == "mp" and choice ~= nil and choice.name or tostring(kind)
                        end
                        local rogue = dry("rogue92", 60)
                        local timed = dry("poet94", 60, { "공력증강" })
                        local free  = dry("poet94", nil, { "공력증강" }, true)
                        return rogue == "동동주" and timed ~= "동동주" and timed ~= "mp" and free == "동동주",
                            string.format("rogue=%s poet=%s poet_untimed=%s", rogue, timed, free)
                    end),
                    case("a strike that spends all the mana stocks doses past one 동동주", function()
                        local supply = require("brain.tasks.supply")
                        local function rogue(doses, shop)
                            local snap, bound = state("rogue92")
                            local dose        = nil
                            local kept        = {}
                            for _, item in ipairs(snap.bag.items) do
                                if (items[item.name] or {}).mp == nil then
                                    table.insert(kept, item)
                                elseif item.name == "동동주" then
                                    dose = item
                                end
                            end
                            for _, uses in ipairs(doses) do
                                table.insert(kept, setmetatable({ count = uses }, { __index = dose }))
                            end
                            snap.bag.items = kept
                            snap.bag.used  = #kept
                            snap.pace.use  = 60
                            snap.self.mp   = 0
                            if shop ~= nil then
                                snap.world.map = shop
                            end
                            local choice, _, _, dest, _, _, _, _, kind = supply.order(snap, bound)
                            return kind == "mp" and choice ~= nil and choice.name or nil, dest
                        end
                        local _, shop = rogue({})
                        local more    = rogue({ 200, 200, 200 }, shop)
                        return shop ~= nil and more == "동동주",
                            string.format("shop=%s more=%s", tostring(shop), tostring(more))
                    end),
                    case("a crewmate heals the others when its heals outdo its damage, not for knowing a heal", function()
                        local score        = require("brain.policies.score")
                        local rogue, bound = state("rogue92")
                        local poet         = state("poet94")
                        local warrior      = state("warrior93")
                        local heals        = score.capability(rogue, bound).hps.others
                        return heals > 0 and score.healer(rogue, bound) == false and score.healer(poet, bound) and score.healer(warrior, bound) == false,
                            string.format("rogue heals=%.0f healer=%s poet=%s warrior=%s", heals,
                                tostring(score.healer(rogue, bound)), tostring(score.healer(poet, bound)),
                                tostring(score.healer(warrior, bound)))
                    end),
                    case("a strike that spends hp is cast while it takes more of the mob than it stakes of me: at full hp and at once from most of it, not from a third", function()
                        local battle = require("brain.policies.battle")
                        local function pick(hp, count)
                            local snap, bound = state("warrior93", { hp = hp })
                            local poet        = state("poet94")
                            local rogue       = state("rogue92", { hp = 3000 })
                            local kept        = {}
                            for _, item in ipairs(snap.bag.items) do
                                if (items[item.name] or {}).hp == nil then
                                    table.insert(kept, item)
                                end
                            end
                            snap.bag.items               = kept
                            poet.world.x, poet.world.y   = snap.world.x - 2, snap.world.y
                            rogue.world.x, rogue.world.y = snap.world.x + 2, snap.world.y
                            snap.party                   = { party.profile(poet, bound, nil), party.profile(rogue, bound,
                                nil) }
                            snap.group                   = { snap.self.name, poet.self.name, rogue.self.name }
                            snap.leader                  = snap.self.name
                            local mob                    = surround(snap, "지해골", count)
                            cursed()(snap)
                            local found = battle.choose(snap, bound, mob, true)
                            return tostring(found and found.key)
                        end
                        local full, worn, third, crowd = pick(6972, 3), pick(5000, 1), pick(2291, 1), pick(2291, 3)
                        return full == "건곤대나이" and worn == "건곤대나이" and third ~= "건곤대나이" and crowd ~= "건곤대나이",
                            string.format("full=%s worn=%s third=%s crowd=%s", full, worn, third, crowd)
                    end),
                    case("a warrior beside its poet spends 건곤대나이 from low hp too between its swings while the poet's heals bring it back, though doses are dear", function()
                        local battle = require("brain.policies.battle")
                        local top    = state("warrior99").self.max_hp
                        local function pick(hp, swung, name)
                            local snap, bound = state("warrior99", { hp = hp, swung = swung })
                            local kept        = {}
                            for _, item in ipairs(snap.bag.items) do
                                if item.name ~= "홍주" then
                                    table.insert(kept, item)
                                end
                            end
                            snap.bag.items             = kept
                            local poet                 = state("poet99")
                            poet.world.x, poet.world.y = snap.world.x - 1, snap.world.y
                            snap.party                 = { party.profile(poet, bound, nil) }
                            snap.group                 = { snap.self.name, poet.self.name }
                            snap.leader                = snap.self.name
                            snap.pace                  = snap.pace or {}
                            snap.pace.use              = 70
                            local mob                  = surround(snap, name, 1)
                            uncursing()(snap)
                            local found = battle.choose(snap, bound, mob, true)
                            return tostring(found and found.key)
                        end
                        local full = pick(top, nil, "주해골")
                        local low  = pick(math.floor(top * 0.42), 0, "흑해골")
                        return full == "건곤대나이" and low == "건곤대나이",
                            string.format("full=%s low=%s", full, low)
                    end),
                    case("a ground held by the crew keeps its crowd, so the buffs that strike beside the target are cast on it", function()
                        local buff                                    = require("brain.tasks.buff")
                        local snap, bound                             = state("warrior93", { mp = 1309 })
                        local poet                                    = state("poet94")
                        local rogue                                   = state("rogue92")
                        snap.world.map, snap.world.x, snap.world.y    = 22, 16, 103
                        poet.world.map, poet.world.x, poet.world.y    = 22, 15, 103
                        rogue.world.map, rogue.world.x, rogue.world.y = 22, 17, 103
                        snap.party                                    = { party.profile(poet, bound, nil), party.profile(rogue, bound, nil) }
                        snap.group                                    = { snap.self.name, poet.self.name, rogue.self
                            .name }
                        snap.leader                                   = snap.self.name
                        snap.record.memory.commit                     = "흑해골굴"
                        snap.buffs                                    = {}
                        local cast                                    = {}
                        for _ = 1, 6 do
                            local best = buff.best(snap, bound)
                            if best == nil or best.value < 0 then
                                break
                            end
                            cast[best.name] = true
                            table.insert(snap.buffs, best.name)
                        end
                        local plan = party.plan(snap, bound)
                        return plan ~= nil and plan.crowd ~= nil and cast["측면공격"] == true and cast["후면공격"] == true,
                            string.format("plan=%s crowd=%s cast=%s", tostring(plan and plan.name),
                                tostring(plan and plan.crowd),
                                table.concat(snap.buffs, ","))
                    end),
                    case("a mage among four mobs casts the spell that hits them all and beside one the single", function()
                        local battle = require("brain.policies.battle")
                        local function picked(count)
                            local snap, bound                          = state("mage91", { hp = 3930, mp = 2983 })
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 4
                            local spots                                = { { "\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 8, 4 }, { "\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 9, 5 }, { "\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 10, 4 }, { "\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 9, 3 } }
                            local mobs                                 = {}
                            for index = 1, count do
                                local spot = spots[index]
                                local mob  = mob_named(spot[1], spot[2], spot[3], 900 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(mobs, mob)
                            end
                            snap.world.mobs = mobs
                            local found = battle.choose(snap, bound, mobs[1], true)
                            return found ~= nil and found.key or "nil"
                        end
                        local four = picked(4)
                        local one  = picked(1)
                        return four == "\xea\xb7\xb9\xec\xa7\x84\xed\x99\x94\xec\x97\xb4\xec\xb0\xb8\xec\xa3\xbc\x27\xec\xb2\xa8" and one ~= four,
                            string.format("four=%s one=%s", four, one)
                    end),
                    case("a leap short of mana drinks the least dose that makes it up, and with no dose it is no leap", function()
                        local go = require("brain.trees.go")
                        local function leap(snap)
                            for _, jump in ipairs(go.jumps(snap, false)) do
                                if jump.spell == "비영사천문" then
                                    return jump
                                end
                            end
                            return nil
                        end
                        local full    = state("poet65")
                        full.self.mp  = 30
                        local short   = state("poet65")
                        short.self.mp = 15
                        local dry     = state("poet65")
                        dry.self.mp   = 15
                        dry.bag.items = {}
                        local kept    = leap(full)
                        local fueled  = leap(short)
                        local dose    = fueled ~= nil and fueled.fuel ~= nil and items[fueled.fuel] or nil
                        return kept ~= nil and kept.fuel == nil and dose ~= nil and (dose.mp or 0) >= 15 and leap(dry) == nil,
                            string.format("full=%s fuel=%s dry=%s", tostring(kept and kept.fuel),
                                tostring(fueled and fueled.fuel), tostring(leap(dry) ~= nil))
                    end),
                    case("a walk counted in more steps than a leap takes weighs leaps, a walk of fewer does not", function()
                        local go          = require("brain.trees.go")
                        local snap, bound = state("poet65")
                        local mock        = setmetatable({
                            leaps = function()
                                return nil
                            end,
                        }, { __index = bound })
                        local cost        = math.ceil(data.transfer / snap.pace.step)
                        local function weighed(steps)
                            local detour = { closed = {}, perilous = {}, shunned = {}, avoid = {}, spent = {} }
                            go.choose(snap, mock,
                                { map = snap.world.map, x = snap.world.x + 40, y = snap.world.y, range = 1, steps = steps },
                                detour)
                            return #detour.jumps
                        end
                        local long, short = weighed(cost + 1), weighed(cost)
                        return long > 0 and short == 0, string.format("long=%d short=%d", long, short)
                    end),
                    case("a way that runs on through the ground to a shop past it is no leaving and takes no leap", function()
                        local snap, bound = recorded("supply_through_ground")
                        local detour      = { closed = {}, perilous = {}, shunned = {}, avoid = {}, spent = {} }
                        local leap        = require("brain.trees.go").choose(snap, bound, { maps = { 929 } }, detour)
                        return leap == nil and detour.leaving == false and #detour.jumps > 0,
                            string.format("leap=%s leaving=%s jumps=%d", tostring(leap and leap.name),
                                tostring(detour.leaving),
                                #detour.jumps)
                    end),
                    case("the swing cooldown runs from the sent swing, not from a remembered reply", function()
                        local snap               = state("rogue50")
                        snap.record.memory.swung = snap.now
                        local unsent             = combat.backswing(snap)
                        snap.self.swung          = 100
                        local sent               = combat.backswing(snap)
                        return unsent == 0 and sent == data.swing - 100,
                            string.format("unsent=%s sent=%s swing=%s", unsent, sent, data.swing)
                    end),
                    case("a ghost struck just before it died does not swing back", function()
                        local defend = require("brain.tasks.defend")
                        local snap, bound = state("warrior10")
                        surround(snap, "양철인형", 1).attack = "AGGRESSIVE"
                        snap.self.struck = 0
                        local alive = defend.attacked(snap, bound)
                        snap.self.ghost = true
                        local ghost = defend.attacked(snap, bound)
                        return alive == true and ghost == false, string.format("alive=%s ghost=%s", alive, ghost)
                    end),
                    case("the pure state cases decide as the state test expects", function()
                        local ok, passed = xpcall(require("integration.scenarios.brain.state.cases").pure,
                            debug.traceback, nil, 0)
                        return ok and passed, tostring(passed)
                    end),
                    case("a hunt never walks to loot on a warp tile nor retries a tried one", function()
                        local hunt   = require("brain.policies.hunt")
                        local fake   = {
                            items = function()
                                return {
                                    { oid = 5, names = { "도토리" }, x = 10, y = 0 },
                                    { oid = 6, names = { "도토리" }, x = 3, y = 3 },
                                    { oid = 7, names = { "도토리" }, x = 9, y = 9 },
                                }
                            end,
                            warp_at = function(_, _, x, y)
                                return x == 10 and y == 0
                            end,
                        }
                        local bot    = {
                            position = function() return { 10, 1 } end,
                            map = function() return 320 end,
                        }
                        local first  = hunt.drop(fake, bot, { "도토리" }, {})
                        local second = hunt.drop(fake, bot, { "도토리" }, { [tostring(first and first.oid)] = true })
                        return first ~= nil and first.oid == 6 and second ~= nil and second.oid == 7,
                            string.format("first=%s second=%s", tostring(first and first.oid),
                                tostring(second and second.oid))
                    end),
                    case("crew on another floor hears the escape", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        snap.record.memory.entry = { roster = "floor", at = snap.now - 60000 }
                        snap.party[1].fleeing = {
                            map = snap.party[1].world.map,
                            name = "해골",
                            at = snap.now - 1000,
                            ends = snap.now + 3000
                        }
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("crew busy past the notice window still hears the escape", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        snap.record.memory.entry = { roster = "floor", at = snap.now - 60000 }
                        snap.party[1].fleeing = {
                            map = snap.party[1].world.map,
                            name = "해골",
                            at = snap.now - 9000,
                            ends = snap.now - 5000
                        }
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("a crewmate that fell on my ground makes me escape", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        snap.record.memory.entry = { roster = "floor", at = snap.now - 60000 }
                        snap.party[1].self = setmetatable({ ghost = true, hp = 0 }, { __index = snap.party[1].self })
                        snap.party[1].fallen = { map = snap.party[1].world.map, at = snap.now - 1000 }
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("a crewmate that fell before I entered or on another ground is not my escape", function()
                        local escape              = require("brain.tasks.escape")
                        local snap                = apart_floors("rogue50", "poet65")
                        snap.record.memory.entry  = { roster = "floor", at = snap.now - 1000 }
                        snap.party[1].fallen      = { map = snap.party[1].world.map, at = snap.now - 9000 }
                        local earlier             = escape.crew_notice(snap)
                        local other               = apart_floors("rogue50", "poet65")
                        other.record.memory.entry = { roster = "floor", at = other.now - 60000 }
                        other.party[1].fallen     = { map = 1793, at = other.now - 1000 }
                        local elsewhere           = escape.crew_notice(other)
                        return earlier == nil and elsewhere == nil,
                            string.format("earlier=%s elsewhere=%s", tostring(earlier ~= nil), tostring(elsewhere ~= nil))
                    end),
                    case("a member that has not moved since its walk failed is pinned while it drinks, not for want of a way or a character in it", function()
                        local snap, bound          = apart_floors("rogue50", "poet65")
                        snap.record.memory.spot    = {
                            map = snap.world.map,
                            x = snap.world.x,
                            y = snap.world.y,
                            at = snap.now - 5000
                        }
                        snap.record.memory.blocked = { map = snap.world.map, at = snap.now - 1000 }
                        local drinking             = party.profile(snap, bound,
                            { task = "REST", kind = ACTION.USE, item = "동동주" })
                        local walking              = party.profile(snap, bound,
                            { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { snap.world.map } } })
                        snap.record.memory.blocked = { map = snap.world.map, at = snap.now - 1000, walls = true }
                        local walled               = party.profile(snap, bound,
                            { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { snap.world.map } } })
                        snap.record.memory.blocked = { map = snap.world.map, at = snap.now - 1000, detail = "CHARACTER" }
                        local crowded              = party.profile(snap, bound,
                            { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { snap.world.map } } })
                        snap.record.memory.blocked = { map = snap.world.map, at = snap.now - 1000, detail = "NPC" }
                        local npc                  = party.profile(snap, bound,
                            { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { snap.world.map } } })
                        return drinking.pinned == true and walking.pinned == true and walled.pinned == nil and crowded.pinned == nil and npc.pinned == nil,
                            string.format("drinking=%s walking=%s walled=%s crowded=%s npc=%s", tostring(drinking.pinned),
                                tostring(walking.pinned), tostring(walled.pinned), tostring(crowded.pinned),
                                tostring(npc.pinned))
                    end),
                    case("a member outside waits at the entrance, not where the leader stands", function()
                        local snap, bound                          = state("warrior63")
                        local lead, seen                           = state("poet65")
                        snap.world.map, snap.world.x, snap.world.y = 22, 14, 108
                        lead.world.map, lead.world.x, lead.world.y = 22, 60, 150
                        lead.group                                 = { lead.self.name, snap.self.name }
                        lead.leader                                = lead.self.name
                        lead.record.memory.commit                  = "국내해골굴"
                        snap.party                                 = { party.profile(lead, seen, nil) }
                        snap.party[1].task                         = "FIELD"
                        snap.party[1].plan                         = {
                            name = "국내해골굴",
                            rate = 1,
                            floors = { { map = 420, targets = {} }, { map = 421, targets = {} } },
                            gate = 22
                        }
                        snap.group                                 = { lead.self.name, snap.self.name }
                        snap.leader                                = lead.self.name
                        snap.record.memory.commit                  = "국내해골굴"
                        snap.buffs                                 = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell ~= nil and spell.role == "BUFF" then
                                table.insert(snap.buffs, learned.name)
                            end
                        end
                        data.trace = true
                        local pick = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        data.trace = false
                        local dest = pick ~= nil and pick.dest or {}
                        return dest.map == 22 and dest.x ~= nil and math.abs(dest.x - 147) + math.abs(dest.y - 17) <= 1,
                            string.format("%s/%s dest=%s(%s,%s) maps=%s gate=%s path=%s", tostring(pick and pick.task),
                                tostring(pick and pick.kind), tostring(dest.map), tostring(dest.x), tostring(dest.y),
                                table.concat(dest.maps or {}, ","),
                                tostring(snap.party[1].plan and snap.party[1].plan.gate),
                                tostring(rows[1] and rows[1].path))
                    end),
                    case("a poet short of mana for its strongest attack heals itself before charging under blows", function()
                        local snap, bound = captured("sim1_137")
                        snap.world.map, snap.world.x, snap.world.y = 5245, 25, 3
                        snap.self.hp, snap.self.mp = 2810, 597
                        snap.self.struck = 0
                        snap.world.mobs = { mob_named("자해골", 25, 4, 801), mob_named("지해골", 24, 3, 802), mob_named("흑해골",
                            26, 3, 803) }
                        local kept = {}
                        for _, item in ipairs(snap.bag.items) do
                            local effect = items[item.name]
                            if effect == nil or (effect.hp or 0) <= 0 then
                                table.insert(kept, item)
                            end
                        end
                        snap.bag     = { items = kept, used = #kept, capacity = snap.bag.capacity }
                        local charge = recovery.spells(snap).charge
                        local pick   = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "REST" and pick.kind == ACTION.CAST and charge ~= nil and pick.slot ~= charge.slot,
                            string.format("%s/%s slot=%s charge=%s", tostring(pick and pick.task),
                                tostring(pick and pick.kind),
                                tostring(pick and pick.slot), tostring(charge and charge.slot))
                    end),
                    case("striking back counts only the danger the strike ends", function()
                        local aid                                  = require("brain.tasks.aid")
                        local defend                               = require("brain.tasks.defend")
                        local snap, bound                          = state("poet65")
                        local mate                                 = state("warrior63")
                        snap.world.map, snap.world.x, snap.world.y = 420, 25, 26
                        mate.world.map, mate.world.x, mate.world.y = 420, 25, 27
                        snap.self.hp                               = 2000
                        mate.self.hp                               = 1500
                        snap.self.struck                           = 0
                        snap.world.mobs                            = { mob_named("칼든해골", 24, 26, 601), mob_named("해골", 26,
                            26, 602),
                            mob_named("해골", 25, 25, 603), mob_named("칼든해골", 24, 27, 604), mob_named("해골", 25, 28, 605) }
                        snap.party                                 = { party.profile(mate, bound, nil) }
                        snap.party[1].task                         = "DEFEND"
                        snap.group                                 = { snap.self.name, mate.self.name }
                        snap.leader                                = snap.self.name
                        bound.ally                                 = function(name)
                            return name == mate.self.name and { oid = 9001, percent = 100 * mate.self.hp / mate.self.max_hp } or nil
                        end
                        local care                                 = aid.value(snap, bound)
                        local strike                               = defend.value(snap, bound)
                        return care ~= nil and strike < care + 1,
                            string.format("care=%s strike=%s", tostring(care), tostring(strike))
                    end),
                    case("a poet heals a mage its bar shows whole when the mage posts the hp a spell left it", function()
                        local aid = require("brain.tasks.aid")
                        local function healed(posted)
                            local snap, bound                          = state("poet94")
                            local mate                                 = state("mage91")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 6
                            mate.world.map, mate.world.x, mate.world.y = 5375, 9, 4
                            mate.self.hp                               = posted
                            snap.world.mobs                            = {}
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9001, x = 9, y = 4, percent = 100 } or nil
                            end
                            return aid.worth("heal")(snap, bound)
                        end
                        local spent = healed(100)
                        local whole = healed(state("mage91").self.max_hp)
                        return spent ~= nil and spent > 0 and (whole == nil or whole < spent),
                            string.format("spent=%s whole=%s", tostring(spent), tostring(whole))
                    end),
                    case("a mage holds a mob off its warrior beset on four sides at low hp, not off a whole warrior by one", function()
                        local aid = require("brain.tasks.aid")
                        local function offered(hp, count)
                            local snap, bound                          = state("mage91")
                            local mate                                 = state("warrior93")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 8
                            mate.world.map, mate.world.x, mate.world.y = 5375, 9, 5
                            mate.self.hp                               = hp
                            local spots                                = { { "\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 8, 5 }, { "\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 10, 5 }, { "\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 9, 4 }, { "\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 9, 6 } }
                            local mobs                                 = {}
                            for index = 1, count do
                                local spot = spots[index]
                                local mob  = mob_named(spot[1], spot[2], spot[3], 900 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(mobs, mob)
                            end
                            snap.world.mobs      = mobs
                            snap.party           = { party.profile(mate, bound, nil) }
                            snap.party[1].task   = "DEFEND"
                            snap.party[1].battle = { map = 5375, oid = 901 }
                            snap.group           = { mate.self.name, snap.self.name }
                            snap.leader          = mate.self.name
                            bound.ally           = function(name)
                                return name == mate.self.name and { oid = 9001, x = 9, y = 5, percent = 100 * hp / mate.self.max_hp } or nil
                            end
                            local found          = aid.offer("debuff")(snap, bound)
                            return found ~= nil and found.key or "nil", aid.worth("debuff")(snap, bound)
                        end
                        local beset_key, beset = offered(state("warrior93").self.max_hp // 5, 4)
                        local whole_key, whole = offered(state("warrior93").self.max_hp, 1)
                        local holds            = beset_key == "\xeb\xa7\x88\xeb\xb9\x84" or beset_key == "\xec\xa0\x88\xeb\xa7\x9d"
                        return
                            holds and ((whole_key ~= "\xeb\xa7\x88\xeb\xb9\x84" and whole_key ~= "\xec\xa0\x88\xeb\xa7\x9d") or (whole or 0) < beset),
                            string.format("beset=%s/%s whole=%s/%s", beset_key, tostring(beset), whole_key,
                                tostring(whole))
                    end),
                    case("a mage holds the mobs off its warrior at 9% among four, not poisoning what would end them only later", function()
                        local aid                                  = require("brain.tasks.aid")
                        local snap, bound                          = state("mage99")
                        local mate                                 = state("warrior99")
                        snap.world.map, snap.world.x, snap.world.y = 536, 1, 14
                        mate.world.map, mate.world.x, mate.world.y = 536, 1, 17
                        mate.self.hp                               = mate.self.max_hp * 9 // 100
                        local spots                                = { { "일본밀정'검", 1, 18 }, { "일본밀정'검", 1, 16 }, { "일본밀정'수", 0, 17 }, { "일본밀정'수", 2, 17 } }
                        local mobs                                 = {}
                        local drains                               = {}
                        for index, spot in ipairs(spots) do
                            local mob  = mob_named(spot[1], spot[2], spot[3], 900 + index)
                            mob.attack = "AGGRESSIVE"
                            table.insert(mobs, mob)
                            drains[tostring(mob.oid)] = 400
                        end
                        snap.world.mobs      = mobs
                        mate.world.mobs      = mobs
                        snap.party           = { party.profile(mate, bound, nil) }
                        snap.party[1].task   = "DEFEND"
                        snap.party[1].battle = { map = 536, oid = 901 }
                        snap.party[1].peril  = { drains = drains }
                        snap.group           = { mate.self.name, snap.self.name }
                        snap.leader          = mate.self.name
                        bound.ally           = function(name)
                            return name == mate.self.name and { oid = 9001, x = 1, y = 17, percent = 9 } or nil
                        end
                        local found          = aid.offer("debuff")(snap, bound)
                        local key            = found ~= nil and found.key or "nil"
                        return key == "마비" or key == "절망", "key=" .. key
                    end),
                    case("a blow that ends a mob on a crewmate at 9% spares more than one that leaves it the rest of its life", function()
                        local aid                                  = require("brain.tasks.aid")
                        local snap, bound                          = state("poet99")
                        local mate                                 = state("warrior99")
                        snap.world.map, snap.world.x, snap.world.y = 536, 1, 14
                        mate.world.map, mate.world.x, mate.world.y = 536, 1, 17
                        mate.self.hp                               = mate.self.max_hp * 9 // 100
                        local mob                                  = mob_named("일본밀정'수", 1, 18, 901)
                        mob.attack                                 = "AGGRESSIVE"
                        snap.world.mobs                            = { mob }
                        mate.world.mobs                            = { mob }
                        snap.party                                 = { party.profile(mate, bound, nil) }
                        snap.party[1].task                         = "DEFEND"
                        snap.party[1].battle                       = { map = 536, oid = 901 }
                        snap.party[1].peril                        = { drains = { ["901"] = 1000 } }
                        snap.group                                 = { mate.self.name, snap.self.name }
                        snap.leader                                = mate.self.name
                        bound.ally                                 = function(name)
                            return name == mate.self.name and { oid = 9001, x = 1, y = 17, percent = 9 } or nil
                        end
                        local ends                                 = aid.relief(snap, bound, mob, 5, 5)
                        local lives                                = aid.relief(snap, bound, mob, 5, 25)
                        return ends > lives and lives > 0, string.format("ends=%.0f lives=%.0f", ends, lives)
                    end),
                    case("a poet curses the mob its warrior at 70% strikes before healing it, and heals a warrior in danger first", function()
                        local function chosen(percent, spots)
                            local snap, bound                          = state("poet99")
                            local mate                                 = state("warrior99")
                            snap.world.map, snap.world.x, snap.world.y = 536, 1, 14
                            mate.world.map, mate.world.x, mate.world.y = 536, 1, 17
                            mate.self.hp                               = mate.self.max_hp * percent // 100
                            local mobs                                 = {}
                            local drains                               = {}
                            for index, spot in ipairs(spots) do
                                local mob  = mob_named(spot[1], spot[2], spot[3], 900 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(mobs, mob)
                                drains[tostring(mob.oid)] = 1000
                            end
                            snap.world.mobs, mate.world.mobs = mobs, mobs
                            snap.buffs, mate.buffs           = {}, {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                    table.insert(mate.buffs, learned.name)
                                end
                            end
                            snap.party           = { party.profile(mate, bound, nil) }
                            snap.party[1].task   = "FIELD"
                            snap.party[1].battle = { map = 536, oid = 901 }
                            snap.party[1].peril  = { drains = drains }
                            snap.group           = { mate.self.name, snap.self.name }
                            snap.leader          = mate.self.name
                            bound.ally           = function(name)
                                return name == mate.self.name and { oid = 9001, x = 1, y = 17, percent = percent } or nil
                            end
                            local pick           = decide.choose(snap, bound, nil, nil)
                            return pick ~= nil and pick.key or "nil"
                        end
                        local spared = chosen(70, { { "일본밀정'수", 1, 18 } })
                        local beset  = chosen(15, { { "일본밀정'검", 1, 18 }, { "일본밀정'검", 1, 16 }, { "일본밀정'수", 0, 17 },
                            { "일본밀정'수", 2, 17 } })
                        return spared == "혼마술" and beset ~= "혼마술" and beset ~= "nil",
                            string.format("spared=%s beset=%s", spared, beset)
                    end),
                    case("a poet lays 혼마술 ahead on the mob nearest its vanguard before one farther off", function()
                        local aid                                           = require("brain.tasks.aid")
                        local snap, bound                                   = state("poet99")
                        local warrior                                       = state("warrior99")
                        snap.world.map, snap.world.x, snap.world.y          = 5375, 9, 8
                        warrior.world.map, warrior.world.x, warrior.world.y = 5375, 9, 6
                        snap.record.memory.solo                             = "졸본흑해골굴"
                        local near                                          = mob_named("흑해골", 11, 5, 901)
                        local far                                           = mob_named("흑해골", 15, 3, 902)
                        near.attack, far.attack                             = "AGGRESSIVE", "AGGRESSIVE"
                        snap.world.mobs, warrior.world.mobs                 = { far, near }, { far, near }
                        local solo, alone                                   = state("poet99")
                        solo.world.map, solo.world.x, solo.world.y          = 5375, 9, 8
                        solo.record.memory.solo                             = "졸본흑해골굴"
                        local plan                                          = {}
                        for key, entry in pairs(party.plan(solo, alone)) do
                            plan[key] = entry
                        end
                        plan.floors        = { { map = 5375, targets = { "흑해골" } } }
                        snap.party         = { party.profile(warrior, bound, nil) }
                        snap.party[1].plan = plan
                        snap.group         = { warrior.self.name, snap.self.name }
                        snap.leader        = warrior.self.name
                        bound.ally         = function(name)
                            return name == warrior.self.name and { oid = 9001, x = 9, y = 6, percent = 100 } or nil
                        end
                        local found        = aid.offer("curse")(snap, bound)
                        return found ~= nil and found.oid == 901, "oid=" .. tostring(found and found.oid)
                    end),
                    case("a mage alone among four mobs holds one off itself", function()
                        local aid                                  = require("brain.tasks.aid")
                        local snap, bound                          = state("mage91", { hp = 1500, mp = 2983 })
                        snap.world.map, snap.world.x, snap.world.y = 5375, 9, 4
                        local spots                                = { { "\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 8, 4 }, { "\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 9, 5 }, { "\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 10, 4 }, { "\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 9, 3 } }
                        local mobs                                 = {}
                        for index, spot in ipairs(spots) do
                            local mob  = mob_named(spot[1], spot[2], spot[3], 900 + index)
                            mob.attack = "AGGRESSIVE"
                            table.insert(mobs, mob)
                        end
                        snap.world.mobs = mobs
                        local found     = aid.offer("debuff")(snap, bound)
                        local key       = found ~= nil and found.key or "nil"
                        return key == "\xeb\xa7\x88\xeb\xb9\x84" or key == "\xec\xa0\x88\xeb\xa7\x9d", "key=" .. key
                    end),
                    case("a mage curses a mob beside a warrior but not beside a poet that casts 혼마술", function()
                        local aid = require("brain.tasks.aid")
                        local function offered(crewmate)
                            local snap, bound = state("mage91")
                            local mate        = state(crewmate)
                            local kept        = {}
                            for _, learned in ipairs(snap.spells) do
                                if learned.name == "\xec\xa0\x80\xec\xa3\xbc" then
                                    table.insert(kept, learned)
                                end
                            end
                            snap.spells                                = kept
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 8
                            mate.world.map, mate.world.x, mate.world.y = 5375, 9, 5
                            local mob                                  = mob_named("\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 9, 4, 901)
                            mob.attack                                 = "AGGRESSIVE"
                            snap.world.mobs                            = { mob }
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "DEFEND"
                            snap.party[1].battle                       = { map = 5375, oid = 901 }
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9001, x = 9, y = 5, percent = 100 } or nil
                            end
                            local found                                = aid.offer("debuff")(snap, bound)
                            return found ~= nil and found.key or "nil"
                        end
                        local poet    = offered("poet94")
                        local warrior = offered("warrior93")
                        return poet == "nil" and warrior == "\xec\xa0\x80\xec\xa3\xbc",
                            string.format("poet=%s warrior=%s", poet, warrior)
                    end),
                    case("a mage does not poison again a mob its poison left at the bottom of the bar", function()
                        local aid = require("brain.tasks.aid")
                        local function offered(ratio)
                            local snap, bound                          = state("mage91")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 8
                            snap.record.memory.solo                    = "졸본흑해골굴"
                            local mob                                  = mob_named("흑해골", 13, 3, 901)
                            mob.attack                                 = "AGGRESSIVE"
                            mob.ratio                                  = ratio
                            snap.world.mobs                            = { mob }
                            local found                                = aid.offer("debuff")(snap, bound)
                            return found ~= nil and found.key or "nil"
                        end
                        local fresh  = offered(1)
                        local bottom = offered(0.01)
                        return fresh == "중독" and bottom ~= "중독", string.format("fresh=%s bottom=%s", fresh, bottom)
                    end),
                    case("a mage beside a poet keeping up with the blows prices its mana as strikes, not as heals", function()
                        local aid = require("brain.tasks.aid")
                        local function fuel(crewmates)
                            local snap, bound                                   = state("mage99")
                            local warrior                                       = state("warrior99")
                            snap.world.map, snap.world.x, snap.world.y          = 5375, 9, 6
                            warrior.world.map, warrior.world.x, warrior.world.y = 5375, 9, 4
                            local mob                                           = mob_named("흑해골", 9, 3, 901)
                            snap.world.mobs                                     = { mob }
                            warrior.world.mobs                                  = { mob }
                            local mates                                         = { warrior }
                            for index, name in ipairs(crewmates) do
                                local mate                                 = state(name)
                                mate.world.map, mate.world.x, mate.world.y = 5375, 8 + index, 5
                                table.insert(mates, mate)
                            end
                            snap.party = {}
                            snap.group = { snap.self.name }
                            for _, mate in ipairs(mates) do
                                table.insert(snap.party, party.profile(mate, bound, nil))
                                table.insert(snap.group, mate.self.name)
                            end
                            snap.party[1].battle = { map = 5375, oid = 901 }
                            snap.leader          = warrior.self.name
                            return aid.fueling(snap, bound, mob)
                        end
                        local alone  = fuel({})
                        local beside = fuel({ "poet99" })
                        return alone > 0 and beside < alone,
                            string.format("alone=%s beside poet=%s", tostring(alone), tostring(beside))
                    end),
                    case("a mage poisons the mobs in sight before they reach it, not one already poisoned", function()
                        local aid = require("brain.tasks.aid")
                        local function offered(poisoned)
                            local snap, bound                          = state("mage91")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 8
                            snap.record.memory.solo                    = "\xec\xa1\xb8\xeb\xb3\xb8\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8\xea\xb5\xb4"
                            local mob                                  = mob_named("\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 13, 3, 901)
                            mob.attack                                 = "AGGRESSIVE"
                            snap.world.mobs                            = { mob }
                            if poisoned then
                                snap.record.memory.marks = { ["901"] = { ["\xec\xa4\x91\xeb\x8f\x85"] = snap.now } }
                            end
                            local found = aid.offer("debuff")(snap, bound)
                            return found ~= nil and found.key or "nil", found ~= nil and found.oid or 0
                        end
                        local fresh, oid = offered(false)
                        local again      = offered(true)
                        return fresh == "\xec\xa4\x91\xeb\x8f\x85" and oid == 901 and again ~= "\xec\xa4\x91\xeb\x8f\x85",
                            string.format("fresh=%s/%s again=%s", fresh, tostring(oid), again)
                    end),
                    case("a poet with mana to spare lays 혼마술 on a mob in sight its warrior is to fight, once and only for a crewmate", function()
                        local aid = require("brain.tasks.aid")
                        local function offered(crew, cursed)
                            local snap, bound                          = state("poet99")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 8
                            snap.record.memory.solo                    = "졸본흑해골굴"
                            local mob                                  = mob_named("흑해골", 13, 3, 901)
                            mob.attack                                 = "AGGRESSIVE"
                            snap.world.mobs                            = { mob }
                            if crew then
                                local warrior                                       = state("warrior99")
                                warrior.world.map, warrior.world.x, warrior.world.y = 5375, 9, 6
                                warrior.world.mobs                                  = { mob }
                                local solo, alone                                   = state("poet99")
                                solo.world.map, solo.world.x, solo.world.y          = 5375, 9, 8
                                solo.record.memory.solo                             = "졸본흑해골굴"
                                snap.party                                          = { party.profile(warrior, bound, nil) }
                                local plan                                          = {}
                                for key, entry in pairs(party.plan(solo, alone)) do
                                    plan[key] = entry
                                end
                                plan.floors        = { { map = 5375, targets = { "흑해골" } } }
                                snap.party[1].plan = plan
                                snap.group         = { warrior.self.name, snap.self.name }
                                snap.leader        = warrior.self.name
                                bound.ally         = function(name)
                                    return name == warrior.self.name and { oid = 9001, x = 9, y = 6, percent = 100 } or nil
                                end
                            end
                            if cursed then
                                snap.record.memory.marks = { ["901"] = { ["혼마술"] = snap.now } }
                            end
                            local found = aid.offer("curse")(snap, bound)
                            return found ~= nil and found.key or "nil", found ~= nil and found.oid or 0
                        end
                        local ahead, oid = offered(true, false)
                        local again      = offered(true, true)
                        local alone      = offered(false, false)
                        return ahead == "혼마술" and oid == 901 and again ~= "혼마술" and alone ~= "혼마술",
                            string.format("ahead=%s/%s again=%s alone=%s", ahead, tostring(oid), again, alone)
                    end),
                    case("a poet whose crew is whole lays 혼마술 ahead in its upkeep, and heals its warrior at 40% first", function()
                        local function chosen(percent)
                            local snap, bound                                   = state("poet99")
                            local warrior                                       = state("warrior99")
                            snap.world.map, snap.world.x, snap.world.y          = 5375, 9, 8
                            warrior.world.map, warrior.world.x, warrior.world.y = 5375, 9, 6
                            warrior.self.hp                                     = warrior.self.max_hp * percent // 100
                            local mob                                           = mob_named("흑해골", 13, 3, 901)
                            mob.attack                                          = "AGGRESSIVE"
                            snap.world.mobs                                     = { mob }
                            warrior.world.mobs                                  = { mob }
                            snap.buffs, warrior.buffs                           = {}, {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                    table.insert(warrior.buffs, learned.name)
                                end
                            end
                            local solo, alone                          = state("poet99")
                            solo.world.map, solo.world.x, solo.world.y = 5375, 9, 8
                            solo.record.memory.solo                    = "졸본흑해골굴"
                            local plan                                 = {}
                            for key, entry in pairs(party.plan(solo, alone)) do
                                plan[key] = entry
                            end
                            plan.floors        = { { map = 5375, targets = { "흑해골" } } }
                            snap.party         = { party.profile(warrior, bound, nil) }
                            snap.party[1].plan = plan
                            snap.party[1].task = "FIELD"
                            snap.group         = { warrior.self.name, snap.self.name }
                            snap.leader        = warrior.self.name
                            bound.ally         = function(name)
                                return name == warrior.self.name and { oid = 9001, x = 9, y = 6, percent = percent } or nil
                            end
                            data.trace         = true
                            local pick         = decide.choose(snap, bound, nil, nil)
                            local rows         = decide.offers[snap.self.name] or {}
                            data.trace         = false
                            return pick ~= nil and pick.key or "nil", rows[1] ~= nil and rows[1].path or ""
                        end
                        local whole, path = chosen(100)
                        local hurt, cure  = chosen(40)
                        return whole == "혼마술" and hurt ~= "혼마술" and hurt ~= "nil",
                            string.format("whole=%s (%s) hurt=%s (%s)", whole, path, hurt, cure)
                    end),
                    case("a 3rd promotion warrior steps off the 흉노전사 its 백호참 left alive while its poets heal", function()
                        local gather                               = require("brain.tasks.gather")
                        local defend                               = require("brain.tasks.defend")
                        local snap, bound                          = state("warrior3")
                        local ox, oy                               = open_ground(bound, 1575)
                        local one                                  = state("poet3")
                        local two                                  = state("poet3")
                        two.self.name                              = two.self.name .. "b"
                        snap.world.map, snap.world.x, snap.world.y = 1575, ox + 1, oy
                        one.world.map, one.world.x, one.world.y    = 1575, ox + 3, oy - 1
                        two.world.map, two.world.x, two.world.y    = 1575, ox + 3, oy + 1
                        local mob                                  = mob_named("흉노전사", ox, oy, 901)
                        mob.attack                                 = "AGGRESSIVE"
                        mob.ratio                                  = 0.6
                        snap.world.mobs                            = { mob }
                        one.world.mobs                             = { mob }
                        two.world.mobs                             = { mob }
                        snap.self.hp                               = math.floor(snap.self.max_hp * 0.5)
                        snap.self.struck                           = 0
                        snap.record.memory.battle                  = { map = 1575, oid = 901 }
                        snap.record.memory.ground                  = "흉노족5-"
                        snap.record.memory.commit                  = "흉노족5-"
                        local names                                = { snap.self.name, one.self.name, two.self.name }
                        snap.group, snap.leader                    = names, names[1]
                        one.group, two.group                       = names, names
                        one.leader, two.leader                     = names[1], names[1]
                        snap.party                                 = { party.profile(one, bound, nil), party.profile(two,
                            bound, nil) }
                        local step                                 = gather.step_worth(snap, bound)
                        local strike                               = defend.value(snap, bound)
                        local moved                                = gather.step_off(snap, bound)
                        local dest                                 = moved ~= nil and moved.dest or {}
                        local off                                  = dest.x ~= nil and math.abs(dest.x - mob.x) + math.abs(dest.y - mob.y) > 1
                        return step ~= nil and step > strike and off,
                            string.format("step=%s strike=%s dest=%s,%s", tostring(step), tostring(strike),
                                tostring(dest.x), tostring(dest.y))
                    end),
                    case("a 3rd promotion warrior shut in by 흉노 on every side takes no tile past them, and one with 비영승보 still may", function()
                        local gather = require("brain.tasks.gather")
                        local function stepped(leaps)
                            local snap, bound, mob = poets_beside(0.5)
                            mob.ratio              = 0.6
                            local x, y             = snap.world.x, snap.world.y
                            for index, side in ipairs({ { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
                                local other  = mob_named("흉노전사", x + side[1], y + side[2], 901 + index)
                                other.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, other)
                            end
                            snap.world.occupied = {}
                            for _, other in ipairs(snap.world.mobs) do
                                table.insert(snap.world.occupied, { x = other.x, y = other.y })
                            end
                            if leaps then
                                table.insert(snap.spells, { name = "비영승보", slot = 90 })
                            end
                            local moved = gather.step_off(snap, bound)
                            local dest  = moved ~= nil and moved.dest or {}
                            local past  = dest.x ~= nil and math.abs(dest.x - x) + math.abs(dest.y - y) > 1
                            return moved, past, string.format("%s,%s", tostring(dest.x), tostring(dest.y))
                        end
                        local shut, _, held     = stepped(false)
                        local leapt, past, over = stepped(true)
                        return shut == nil and leapt ~= nil and past,
                            string.format("shut=%s leap=%s past=%s", held, over, tostring(past))
                    end),
                    case("a 3rd promotion warrior strikes the 흉노전사 beside it and steps to a tile the mob stands beside on its next action", function()
                        local kite             = require("brain.tasks.kite")
                        local snap, bound, mob = poets_beside(0.5)
                        mob.ratio              = 0.6
                        mob.acted              = snap.now
                        local action           = kite.answer(snap, bound)
                        local after            = action ~= nil and action.after or {}
                        local dest             = after.dest or {}
                        local off              = dest.x ~= nil and math.abs(dest.x - mob.x) + math.abs(dest.y - mob.y) >= 2
                        return action ~= nil and action.kind == ACTION.ATTACK and after.oid == mob.oid and off and kite.none(snap, bound) == false,
                            string.format("kind=%s dest=%s,%s", tostring(action ~= nil and action.kind or nil), tostring(dest.x), tostring(dest.y))
                    end),
                    case("a 흉노전사 held by 마비 comes back on no next action, so the warrior beside it neither kites nor waits for it", function()
                        local kite                        = require("brain.tasks.kite")
                        local snap, bound, mob            = poets_beside(0.5)
                        mob.ratio                         = 0.6
                        snap.record.memory.battle.applied = { ["마비"] = snap.now }
                        return kite.answer(snap, bound) == nil and kite.none(snap, bound), "kited"
                    end),
                    case("a 3rd promotion warrior that kited the 흉노전사 waits for it where it stands and strikes it as it steps beside it", function()
                        local kite              = require("brain.tasks.kite")
                        local snap, bound, mob  = poets_beside(0.5)
                        mob.ratio               = 0.6
                        snap.world.x            = mob.x + 2
                        snap.record.memory.kite = { map = 1575, oid = mob.oid, at = snap.now, speed = mob.speed }
                        local armed             = kite.armed(snap, bound)
                        local action            = armed and kite.counter(snap, bound) or nil
                        return action ~= nil and action.kind == ACTION.ATTACK and action.oid == mob.oid and action.counter == true,
                            string.format("armed=%s kind=%s oid=%s", tostring(armed),
                                tostring(action ~= nil and action.kind or nil),
                                tostring(action ~= nil and action.oid or nil))
                    end),
                    case("a 3rd promotion warrior that kited the 흉노전사 stops waiting once the mob's next action is past", function()
                        local kite              = require("brain.tasks.kite")
                        local combat            = require("brain.policies.combat")
                        local snap, bound, mob  = poets_beside(0.5)
                        mob.ratio               = 0.6
                        snap.world.x            = mob.x + 2
                        snap.record.memory.kite = {
                            map = 1575,
                            oid = mob.oid,
                            at = snap.now - (mob.speed or 0) - combat.cast(snap) - 1,
                            speed = mob.speed,
                        }
                        return kite.armed(snap, bound) == false, "still armed"
                    end),
                    case("a 3rd promotion warrior that kited the 흉노전사 waits for it with an attack even where its best blow is a strike", function()
                        local kite              = require("brain.tasks.kite")
                        local snap, bound, mob  = poets_beside(0.95)
                        mob.ratio               = 0.6
                        snap.world.x            = mob.x + 2
                        snap.record.memory.kite = {
                            map = 1575,
                            oid = mob.oid,
                            expect = { mob.oid },
                            at = snap.now,
                            speed = mob.speed
                        }
                        local action            = kite.armed(snap, bound) and kite.counter(snap, bound) or nil
                        return action ~= nil and action.kind == ACTION.ATTACK and action.counter == true and action.oid == mob.oid,
                            string.format("kind=%s maneuver=%s", tostring(action ~= nil and action.kind or nil),
                                tostring(action ~= nil and action.maneuver ~= nil and action.maneuver.kind or nil))
                    end),
                    case("a 3rd promotion warrior waits where it stands for a 흉노전사 two tiles off that stands beside it on its next action", function()
                        local kite             = require("brain.tasks.kite")
                        local snap, bound, mob = poets_beside(0.9)
                        snap.world.x           = mob.x + 2
                        local armed            = kite.armed(snap, bound)
                        local action           = armed and kite.counter(snap, bound) or nil
                        return action ~= nil and action.kind == ACTION.ATTACK and action.counter == true and action.arm ~= nil and action.arm.oid == mob.oid,
                            string.format("armed=%s kind=%s arm=%s", tostring(armed),
                                tostring(action ~= nil and action.kind or nil),
                                tostring(action ~= nil and action.arm ~= nil and action.arm.oid or nil))
                    end),
                    case("a 3rd promotion warrior walks to a 흉노전사 once its wait for it ran out", function()
                        local kite              = require("brain.tasks.kite")
                        local combat            = require("brain.policies.combat")
                        local snap, bound, mob  = poets_beside(0.9)
                        snap.world.x            = mob.x + 2
                        snap.record.memory.kite = {
                            map = 1575,
                            oid = mob.oid,
                            expect = { mob.oid },
                            at = snap.now - (mob.speed or 0) - combat.cast(snap) - 1,
                            speed = mob.speed,
                        }
                        return kite.armed(snap, bound) == false, "still armed"
                    end),
                    case("a 3rd promotion warrior beside a 흉노전사 takes no step in the gap of its swing, and may once no mob is near", function()
                        local kite             = require("brain.tasks.kite")
                        local snap, bound, mob = poets_beside(0.9)
                        local beside           = kite.loose(snap, bound)
                        snap.world.mobs        = {}
                        local clear            = kite.loose(snap, bound)
                        return beside == false and clear == true,
                            string.format("beside=%s clear=%s", tostring(beside), tostring(clear))
                    end),
                    case("a 흉노전사 beside a 진선 under 차폐 cannot step, so the warrior beside it does not wait for it to come", function()
                        local kite                                      = require("brain.tasks.kite")
                        local snap, bound                               = state("warrior3")
                        local ox, oy                                    = open_ground(bound, 1575)
                        local one                                       = state("poet3")
                        local two                                       = state("poet3")
                        two.self.name                                   = two.self.name .. "b"
                        snap.world.map, snap.world.x, snap.world.y      = 1575, ox + 1, oy
                        one.world.map, one.world.x, one.world.y         = 1575, ox, oy - 1
                        two.world.map, two.world.x, two.world.y         = 1575, ox + 3, oy + 1
                        one.buffs                                       = { "차폐" }
                        local mob                                       = mob_named("흉노전사", ox, oy, 901)
                        mob.attack                                      = "AGGRESSIVE"
                        mob.ratio                                       = 0.6
                        snap.world.mobs, one.world.mobs, two.world.mobs = { mob }, { mob }, { mob }
                        snap.self.hp                                    = math.floor(snap.self.max_hp * 0.5)
                        snap.self.struck                                = 0
                        snap.record.memory.battle                       = { map = 1575, oid = 901 }
                        local names                                     = { snap.self.name, one.self.name, two.self.name }
                        snap.group, snap.leader                         = names, names[1]
                        one.group, two.group, one.leader, two.leader    = names, names, names[1], names[1]
                        snap.party                                      = { party.profile(one, bound, nil), party
                            .profile(two, bound, nil) }
                        snap.party[1].buffs                             = { "차폐" }
                        local stepped                                   = kite.arrives(snap, bound,
                            { x = ox + 2, y = oy }, mob)
                        return stepped == false and kite.await(snap, bound) == nil, "the mob was taken to come"
                    end),
                    case("a vanguard takes the mob beside it as its prey though its poets stand nine tiles off", function()
                        local field            = require("brain.tasks.field")
                        local snap, bound, mob = poets_beside(0.9)
                        mob.name               = "흉노평민"
                        for _, profile in ipairs(snap.party) do
                            profile.world.x = profile.world.x + 9
                        end
                        local found = field.target(snap, bound, { "흉노평민" })
                        return found ~= nil and found.mob.oid == mob.oid,
                            string.format("found=%s", tostring(found ~= nil and found.mob.oid or nil))
                    end),
                    case("a strike that ends the mob below frees a step off the 흉노전사 beside, and not where another mob stands behind it", function()
                        local kite                                 = require("brain.tasks.kite")
                        local combat                               = require("brain.policies.combat")
                        local snap, bound                          = state("warrior3")
                        local ox, oy                               = open_ground(bound, 1575)
                        snap.world.map, snap.world.x, snap.world.y = 1575, ox + 1, oy
                        local weak                                 = mob_named("흉노평민", ox + 1, oy + 1, 902)
                        local warrior                              = mob_named("흉노전사", ox + 2, oy, 903)
                        weak.attack, warrior.attack                = "AGGRESSIVE", "AGGRESSIVE"
                        weak.ratio, warrior.ratio                  = 0.06, 0.5
                        snap.world.mobs                            = { weak, warrior }
                        snap.self.struck                           = 0
                        local least, most                          = combat.spread(snap, warrior)
                        local on                                   = { { mob = warrior, least = least, most = most } }
                        local open                                 = kite.freed(snap, bound, weak, on)[warrior.oid] == true
                        local behind                               = mob_named("흉노평민", ox + 1, oy + 2, 904)
                        local north                                = mob_named("흉노평민", ox + 1, oy - 1, 905)
                        local west                                 = mob_named("흉노평민", ox, oy, 906)
                        behind.attack, north.attack, west.attack   = "AGGRESSIVE", "AGGRESSIVE", "AGGRESSIVE"
                        snap.world.mobs                            = { weak, warrior, behind, north, west }
                        local shut                                 = kite.freed(snap, bound, weak, on)[warrior.oid] == true
                        return open and shut == false, string.format("open=%s shut=%s", tostring(open), tostring(shut))
                    end),
                    case("a warrior strikes the full 흉노전사 beside it before the weak one two steps off", function()
                        local snap, bound, mob = poets_beside(0.9)
                        local far              = mob_named("흉노전사", snap.world.x + 1, snap.world.y + 2, 902)
                        far.attack, far.ratio  = "AGGRESSIVE", 0.3
                        snap.world.mobs        = { mob, far }
                        local found            = battle.target(snap, bound, function()
                            return true
                        end)
                        return found ~= nil and found.mob.oid == mob.oid,
                            string.format("found=%s", tostring(found ~= nil and found.mob.oid or nil))
                    end),
                    case("a warrior beside three 흉노전사 ends the weak one first though another mob stands behind it", function()
                        local snap, bound, mob    = poets_beside(0.9)
                        local x, y                = snap.world.x, snap.world.y
                        local weak                = mob_named("흉노전사", x, y - 1, 902)
                        local south               = mob_named("흉노전사", x, y + 1, 903)
                        weak.attack, south.attack = "AGGRESSIVE", "AGGRESSIVE"
                        weak.ratio                = 0.01
                        snap.world.mobs           = { mob, weak, south }
                        local found               = battle.target(snap, bound, function()
                            return true
                        end)
                        return found ~= nil and found.mob.oid == weak.oid,
                            string.format("found=%s key=%s", tostring(found ~= nil and found.mob.oid or nil),
                                tostring(found ~= nil and found.choice.key or nil))
                    end),
                    case("a warrior between two 흉노전사 strikes a third whose opposite tile is free, as the other two would strike its back", function()
                        local snap, bound, mob    = poets_beside(0.9)
                        local x, y                = snap.world.x, snap.world.y
                        local east                = mob_named("흉노전사", x + 1, y, 902)
                        local south               = mob_named("흉노전사", x, y + 1, 903)
                        east.attack, south.attack = "AGGRESSIVE", "AGGRESSIVE"
                        mob.ratio, east.ratio     = 0.9, 0.9
                        snap.world.mobs           = { mob, east, south }
                        local found               = battle.target(snap, bound, function()
                            return true
                        end)
                        return found ~= nil and found.mob.oid == south.oid,
                            string.format("found=%s", tostring(found ~= nil and found.mob.oid or nil))
                    end),
                    case("a warrior standing between its blows turns to a mob whose opposite tile is free, and not at all when ringed", function()
                        local facing               = require("brain.policies.facing")
                        local snap, bound, mob     = poets_beside(0.9)
                        local x, y                 = snap.world.x, snap.world.y
                        local alone                = facing.guard(snap)
                        local east                 = mob_named("흉노전사", x + 1, y, 902)
                        east.attack                = "AGGRESSIVE"
                        snap.world.mobs            = { mob, east }
                        local sides                = facing.guard(snap)
                        local north                = mob_named("흉노전사", x, y - 1, 903)
                        local south                = mob_named("흉노전사", x, y + 1, 904)
                        north.attack, south.attack = "AGGRESSIVE", "AGGRESSIVE"
                        snap.world.mobs            = { mob, east, north, south }
                        local ringed               = facing.guard(snap)
                        snap.world.mobs            = {}
                        local none                 = facing.guard(snap)
                        return alone ~= nil and alone.x == mob.x and alone.y == mob.y and sides ~= nil and sides.x == x and sides.y ~= y and ringed == nil and none == nil,
                            string.format("alone=%s sides=%s ringed=%s none=%s",
                                alone ~= nil and (alone.x .. "," .. alone.y) or "nil",
                                sides ~= nil and (sides.x .. "," .. sides.y) or "nil",
                                ringed ~= nil and (ringed.x .. "," .. ringed.y) or "nil",
                                none ~= nil and (none.x .. "," .. none.y) or "nil")
                    end),
                    case("a warrior kiting the 흉노전사 steps to a tile where no other mob stands behind it as the 흉노전사 comes", function()
                        local kite             = require("brain.tasks.kite")
                        local snap, bound, mob = poets_beside(0.5)
                        mob.ratio              = 0.6
                        local x, y             = snap.world.x, snap.world.y
                        local other            = mob_named("흉노평민", x + 2, y, 902)
                        other.attack           = "AGGRESSIVE"
                        snap.world.mobs        = { mob, other }
                        local action           = kite.answer(snap, bound)
                        local dest             = action ~= nil and (action.after ~= nil and action.after.dest or action.dest) or {}
                        return dest.x ~= nil and not (dest.x == x + 1 and dest.y == y),
                            string.format("dest=%s,%s", tostring(dest.x), tostring(dest.y))
                    end),
                    case("a low warrior swings beside a skeleton its poet's heals keep up with", function()
                        local gather                 = require("brain.tasks.gather")
                        local defend                 = require("brain.tasks.defend")
                        local warrior, guard         = apart_floors("warrior63", "poet65")
                        local partner                = warrior.party[1]
                        partner.world.map            = warrior.world.map
                        partner.world.x              = warrior.world.x + 2
                        partner.world.y              = warrior.world.y
                        local mob                    = mob_named("칼든해골", warrior.world.x - 1, warrior.world.y, 501)
                        mob.attack                   = "AGGRESSIVE"
                        warrior.world.mobs           = { mob }
                        warrior.self.hp              = math.floor(warrior.self.max_hp * 0.8)
                        warrior.self.struck          = 0
                        warrior.record.memory.battle = { map = warrior.world.map, oid = 501 }
                        local step                   = gather.step_worth(warrior, guard)
                        local strike                 = defend.value(warrior, guard)
                        return step == nil or step <= strike,
                            string.format("step=%s strike=%s", tostring(step), tostring(strike))
                    end),
                    case("a low warrior at a third of its hp steps off two skeletons once its poet has no mana to heal it", function()
                        local gather                 = require("brain.tasks.gather")
                        local defend                 = require("brain.tasks.defend")
                        local warrior, guard         = apart_floors("warrior63", "poet65")
                        local partner                = warrior.party[1]
                        partner.world.map            = warrior.world.map
                        partner.world.x              = warrior.world.x + 2
                        partner.world.y              = warrior.world.y
                        partner.self.mp              = 0
                        local a                      = mob_named("칼든해골", warrior.world.x - 1, warrior.world.y, 501)
                        local b                      = mob_named("칼든해골", warrior.world.x, warrior.world.y - 1, 502)
                        a.attack, b.attack           = "AGGRESSIVE", "AGGRESSIVE"
                        warrior.world.mobs           = { a, b }
                        warrior.self.hp              = math.floor(warrior.self.max_hp * 0.35)
                        warrior.self.struck          = 0
                        warrior.record.memory.battle = { map = warrior.world.map, oid = 501 }
                        local step                   = gather.step_worth(warrior, guard)
                        local strike                 = defend.value(warrior, guard)
                        return step ~= nil and step > strike,
                            string.format("step=%s strike=%s", tostring(step), tostring(strike))
                    end),
                    case("a 검성 beside its 진선 holds 백호참 at a 흉노전사 their 혼마술 is still to land on, and casts it once the curse is on it, where they have none to lay or no mana for it, and where it ends the mob either way", function()
                        local spot          = { { "흉노전사", 1, 0 } }
                        local bare, _, held = crowded("warrior4", spot)
                        local laid          = crowded("warrior4", spot, function(snap)
                            snap.record.memory.marks = { ["501"] = { ["혼마술"] = snap.now } }
                        end)
                        local none          = crowded("warrior4", spot, function(snap)
                            for _, member in ipairs(snap.party) do
                                local kept = {}
                                for _, learned in ipairs(member.spells or {}) do
                                    local spell = spells.spells[learned.name]
                                    if spell == nil or spell.role ~= "DEBUFF" then
                                        table.insert(kept, learned)
                                    end
                                end
                                member.spells = kept
                            end
                        end)
                        local dry           = crowded("warrior4", spot, function(snap)
                            for _, member in ipairs(snap.party) do
                                member.self.mp = 0
                            end
                        end)
                        local ends, _, last = crowded("warrior4", spot, function(snap)
                            local mob = snap.world.mobs[1]
                            for _, choice in ipairs(combat.options(snap, mob).strike) do
                                if choice.name == "백호참" then
                                    mob.hp = math.floor(choice.damage / 2 / (mob.ratio or 1))
                                end
                            end
                        end)
                        return
                            bare ~= "백호참" and held ~= nil and held.awaiting ~= nil and held.awaiting.gain > 0 and laid == "백호참" and none == "백호참" and dry == "백호참" and last ~= nil and
                            last.awaiting == nil,
                            string.format("bare=%s awaiting=%s laid=%s none=%s dry=%s ends=%s/%s", bare,
                                tostring(held and held.awaiting and held.awaiting.gain), laid, none, dry, ends,
                                tostring(last and last.awaiting))
                    end),
                    case("a 검성 first on a new floor holds 백호참 at a 흉노전사 for the 혼마술 of the 진선 landing after it, and holds nothing where they head elsewhere", function()
                        local function landing(heading)
                            return crowded("warrior4", { { "흉노전사", 1, 0 } }, function(snap)
                                for _, member in ipairs(snap.party) do
                                    member.world   = { map = 1555, x = 5, y = 5 }
                                    member.heading = { heading }
                                    member.arrives = snap.now + 600
                                    member.task    = "FIELD"
                                end
                            end)
                        end
                        local coming, _, held = landing(1554)
                        local gone, _, free   = landing(1556)
                        return coming ~= "백호참" and held ~= nil and held.awaiting ~= nil and held.awaiting.gain > 0 and free ~= nil and free.awaiting == nil,
                            string.format("coming=%s awaiting=%s gone=%s/%s", coming,
                                tostring(held and held.awaiting and held.awaiting.gain),
                                gone, tostring(free and free.awaiting))
                    end),
                    case("a 검성 that has held 백호참 for its 진선's 혼마술 for a minute without it landing casts it", function()
                        local waited = crowded("warrior4", { { "흉노전사", 1, 0 } }, function(snap)
                            snap.record.memory.battle = {
                                oid = 501,
                                map = 1554,
                                opened = false,
                                awaiting = { gain = 1, since = snap.now - 60000 }
                            }
                        end)
                        return waited == "백호참", string.format("waited=%s", waited)
                    end),
                    case("a 진선 lays 혼마술 on the 흉노평민 its 검황 holds a strike for, before its heals for a 진선 at full hp or at 73%", function()
                        local function picked(mobname, held, hurt)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                             = state("poet3")
                            local mate, seen                              = state("warrior3")
                            local other, viewed                           = state("poet3")
                            other.self.name                               = other.self.name .. "b"
                            snap.world.map, snap.world.x, snap.world.y    = 1554, 19, 22
                            mate.world.map, mate.world.x, mate.world.y    = 1554, 20, 20
                            other.world.map, other.world.x, other.world.y = 1554, 18, 21
                            other.self.hp                                 = math.floor(other.self.max_hp * hurt)
                            snap.buffs, mate.buffs, other.buffs           = buffed(snap), buffed(mate), buffed(other)
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                    table.insert(mate.buffs, learned.name)
                                    table.insert(other.buffs, learned.name)
                                end
                            end
                            local mob                        = mob_named(mobname, 21, 20, 501)
                            mob.attack                       = "AGGRESSIVE"
                            snap.world.mobs, mate.world.mobs = { mob }, { mob }
                            local names                      = { mate.self.name, snap.self.name, other.self.name }
                            mate.group, mate.leader          = names, mate.self.name
                            other.group, other.leader        = names, mate.self.name
                            mate.record.memory.battle        = {
                                oid = 501,
                                map = 1554,
                                opened = false,
                                awaiting = held ~= nil and { gain = held.gain, mobs = held.mobs, since = mate.now } or nil
                            }
                            snap.party                       = { party.profile(mate, seen, { task = "FIELD" }),
                                party.profile(other, viewed, { task = "AID" }) }
                            snap.group, snap.leader          = names, mate.self.name
                            bound.ally                       = function(name)
                                if name == mate.self.name then
                                    return { oid = 9001, x = 20, y = 20, percent = 100 }
                                end
                                if name == other.self.name then
                                    return { oid = 9002, x = 18, y = 21, percent = math.floor(hurt * 100) }
                                end
                                return nil
                            end
                            local pick                       = decide.choose(snap, bound, nil, nil)
                            return pick ~= nil and tostring(pick.key) .. "/" .. tostring(pick.oid) or "nil"
                        end
                        local _, _, best = crowded("warrior3", { { "흉노평민", 1, 0 } })
                        local gain       = best ~= nil and best.awaiting or nil
                        local full       = gain ~= nil and picked("흉노평민", gain, 1) or "nil"
                        local hurt       = gain ~= nil and picked("흉노평민", gain, 0.73) or "nil"
                        return full == "혼마술/501" and hurt == "혼마술/501",
                            string.format("gain=%s full=%s hurt=%s", tostring(gain and gain.gain), full, hurt)
                    end),
                    case("a 3rd promotion warrior beside its poets strikes at 90% of its hp at a mob their 혼마술 has weakened", function()
                        local snap, bound                          = state("warrior3")
                        local ox, oy                               = open_ground(bound, 1575)
                        local one                                  = state("poet3")
                        local two                                  = state("poet3")
                        two.self.name                              = two.self.name .. "b"
                        snap.world.map, snap.world.x, snap.world.y = 1575, ox + 1, oy
                        one.world.map, one.world.x, one.world.y    = 1575, ox + 3, oy - 1
                        two.world.map, two.world.x, two.world.y    = 1575, ox + 3, oy + 1
                        local mob                                  = mob_named("흉노전사", ox, oy, 901)
                        mob.attack                                 = "AGGRESSIVE"
                        snap.world.mobs                            = { mob }
                        one.world.mobs                             = { mob }
                        two.world.mobs                             = { mob }
                        snap.self.hp                               = math.floor(snap.self.max_hp * 0.9)
                        snap.self.struck                           = 0
                        snap.record.memory.battle                  = { map = 1575, oid = 901 }
                        snap.record.memory.marks                   = { ["901"] = { ["혼마술"] = snap.now } }
                        local names                                = { snap.self.name, one.self.name, two.self.name }
                        snap.group, snap.leader                    = names, names[1]
                        one.group, two.group                       = names, names
                        one.leader, two.leader                     = names[1], names[1]
                        snap.party                                 = { party.profile(one, bound, nil), party.profile(two,
                            bound, nil) }
                        local pick                                 = battle.choose(snap, bound, mob, true)
                        return pick ~= nil and pick.kind == "STRIKE", string.format("pick=%s/%s",
                            tostring(pick and pick.kind), tostring(pick and pick.key))
                    end),
                    case("the fight after a 3rd promotion warrior's strike beside its poets steps off the 흉노전사 while its bar fills and ends sooner", function()
                        local snap, bound, mob, crew = poets_beside(0.5)
                        local stand                  = combat.outcome(snap, bound, mob, nil, nil, nil,
                            { crew = crew, crowd = 0, kite = 0 })
                        local kite                   = combat.outcome(snap, bound, mob, nil, nil, nil,
                            { crew = crew, crowd = 0, kite = math.huge })
                        return crew > 0 and kite.time < stand.time,
                            string.format("crew=%.3f stand=%.0f kite=%.0f", crew, stand.time, kite.time)
                    end),
                    case("the fight after a strike beside its poets casts no heal of the warrior's own", function()
                        local snap, bound, mob, crew = poets_beside(0.5)
                        local bare, guard, prey      = poets_beside(0.5)
                        heals_dropped(bare)
                        local ahead   = { crew = crew, crowd = 0, kite = 0 }
                        local healing = combat.outcome(snap, bound, mob, nil, nil, nil, ahead)
                        local without = combat.outcome(bare, guard, prey, nil, nil, nil, ahead)
                        return math.abs(healing.time - without.time) < 1 and math.abs(healing.drained - without.drained) < 1,
                            string.format("time=%.0f/%.0f drained=%.0f/%.0f", healing.time, without.time,
                                healing.drained, without.drained)
                    end),
                    case("the fight after a strike of a warrior alone with no doses still heals it where the blows outrun its bar", function()
                        local function scene(heals)
                            local snap, bound = state("warrior63")
                            local mob         = mob_named("칼든해골", snap.world.x - 1, snap.world.y, 501)
                            mob.attack        = "AGGRESSIVE"
                            snap.world.mobs   = { mob }
                            snap.self.hp      = math.floor(snap.self.max_hp * 0.6)
                            local held        = {}
                            for _, item in ipairs(snap.bag.items) do
                                if (items[item.name] or {}).hp == nil then
                                    table.insert(held, item)
                                end
                            end
                            snap.bag.items, snap.bag.used = held, #held
                            if heals == false then
                                heals_dropped(snap)
                            end
                            local worth = require("brain.policies.value").baseline(snap, bound)
                            local stake = party.death(snap, bound, snap, worth) / worth.value * 1000
                            return combat.outcome(snap, bound, mob, nil, nil, nil,
                                { crew = 0, crowd = 0, kite = 0, stake = stake })
                        end
                        local healing = scene(true)
                        local without = scene(false)
                        return healing.healed > 0 and without.healed == 0,
                            string.format("healed=%.0f/%.0f taken=%.0f/%.0f time=%.0f/%.0f", healing.healed,
                                without.healed, healing.taken, without.taken, healing.time, without.time)
                    end),
                    case("a 3rd promotion warrior beside its poets does not flee the 흉노전사 its 백호참 left it at 15% of its hp against", function()
                        local snap, bound = poets_beside(0.15)
                        local danger      = require("brain.policies.danger")
                        local mob         = danger.fatal(snap, bound)
                        return mob == nil, string.format("fatal=%s", tostring(mob and mob.name))
                    end),
                    case("a 3rd promotion warrior beside its poets kites the 흉노전사 crowding it at 13% of its hp, and flees once it is boxed in", function()
                        local danger = require("brain.policies.danger")
                        local function fatal(boxed)
                            local snap, bound, mob = poets_beside(0.13)
                            local x, y = snap.world.x, snap.world.y
                            local mobs = { mob, mob_named("흉노전사", x, y - 1, 902), mob_named("흉노전사", x - 2, y - 2, 903),
                                mob_named("흉노전사", x - 2, y + 2, 904), mob_named("흉노전사", x - 3, y + 1, 905) }
                            for _, seen in ipairs(mobs) do
                                seen.attack = "AGGRESSIVE"
                            end
                            snap.world.mobs = mobs
                            if boxed then
                                snap.world.occupied = { { x = x + 1, y = y }, { x = x, y = y + 1 } }
                            end
                            local found = danger.fatal(snap, bound)
                            return found ~= nil
                        end
                        local open, boxed = fatal(false), fatal(true)
                        return open == false and boxed == true,
                            string.format("open=%s boxed=%s", tostring(open), tostring(boxed))
                    end),
                    case("the fight a warrior beside its poets weighs holds the 흉노전사 that come for it, not those nearer a poet", function()
                        local survival = require("brain.policies.survival")
                        local function closing(dx)
                            local snap, bound, mob = poets_beside(0.5)
                            local x, y             = snap.world.x, snap.world.y
                            local mobs             = { mob, mob_named("흉노전사", x + dx, y - 3, 902),
                                mob_named("흉노전사", x + dx, y + 3, 903) }
                            for _, seen in ipairs(mobs) do
                                seen.attack = "AGGRESSIVE"
                            end
                            snap.world.mobs = mobs
                            return survival.contact(snap, mob, 60000).extra
                        end
                        local mine, theirs = closing(-1), closing(3)
                        return mine > 1 and theirs == 0, string.format("mine=%.2f theirs=%.2f", mine, theirs)
                    end),
                    case("a 진선 behind its 검성 needs no hp for the 흉노전사 its 검성 fights, and the hp of that fight once the mob comes for it or it hunts alone", function()
                        local function need(crewed, aimed)
                            battle.forget()
                            local snap, bound                          = state("poet4")
                            local lead                                 = state("warrior4")
                            local ox, oy                               = open_ground(bound, 1575)
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox + 3, oy
                            lead.world.map, lead.world.x, lead.world.y = 1575, ox + 1, oy
                            local mob                                  = mob_named("흉노전사", ox, oy, 901)
                            mob.attack                                 = "AGGRESSIVE"
                            snap.world.mobs, lead.world.mobs           = { mob }, { mob }
                            if crewed then
                                local names             = { lead.self.name, snap.self.name }
                                snap.group, snap.leader = names, names[1]
                                lead.group, lead.leader = names, names[1]
                                snap.party              = { party.profile(lead, bound, nil) }
                            end
                            if aimed then
                                snap.record.memory.dealt = { ["901"] = { damage = 1000, map = 1575, at = snap.now } }
                            end
                            return battle.need(snap, bound)
                        end
                        local behind, mine, alone = need(true, false), need(true, true), need(false, false)
                        return behind == 0 and mine > 0 and alone > 0,
                            string.format("behind=%.0f mine=%.0f alone=%.0f", behind, mine, alone)
                    end),
                    case("two 진선 nearly out of mana keep up for their 검성 the heals their full bars keep up, and hold ready only what their mana pays for", function()
                        local escort = require("brain.policies.escort")
                        local function crew(share)
                            local snap, bound                          = state("warrior4")
                            local ox, oy                               = open_ground(bound, 1575)
                            local one, two                             = state("poet4"), state("poet4")
                            two.self.name                              = two.self.name .. "b"
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox + 1, oy
                            one.world.map, one.world.x, one.world.y    = 1575, ox + 3, oy - 1
                            two.world.map, two.world.x, two.world.y    = 1575, ox + 3, oy + 1
                            one.self.mp                                = math.floor(one.self.max_mp * share)
                            two.self.mp                                = math.floor(two.self.max_mp * share)
                            local names                                = { snap.self.name, one.self.name, two.self.name }
                            snap.group, snap.leader                    = names, names[1]
                            one.group, two.group                       = names, names
                            one.leader, two.leader                     = names[1], names[1]
                            snap.party                                 = { party.profile(one, bound, nil),
                                party.profile(two, bound, nil) }
                            local found                                = escort.present(snap, bound)
                            return found.heal, found.stock
                        end
                        local full, held = crew(1)
                        local dry, left  = crew(0.02)
                        return full > 0 and dry == full and left < held,
                            string.format("full=%.0f/%.0f dry=%.0f/%.0f", full, held, dry, left)
                    end),
                    case("a 진선 at the hp its last 공력증강 left it needs the hp the next one takes once its mana is down to the heals that bring it back", function()
                        local rest = require("brain.tasks.rest")
                        local cost = 0
                        local function asked(mana)
                            battle.forget()
                            local snap, bound                          = state("poet4")
                            local ox, oy                               = open_ground(bound, 1575)
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox, oy
                            snap.world.mobs                            = {}
                            cost                                       = combat.buffs(snap).charge.cost
                            snap.self.hp                               = snap.self.max_hp - cost
                            snap.self.mp                               = mana
                            return rest.asked(snap, bound), snap.self.max_mp
                        end
                        local low        = asked(12000)
                        local full, most = asked(1000000)
                        full             = asked(most)
                        return cost > 0 and low >= cost and full < cost,
                            string.format("cost=%.0f low=%.0f full=%.0f", cost, low, full)
                    end),
                    case("a 진선 whose bar no longer holds its 봉황의기원 weighs a 공력증강 by the 봉황의기원 after it on its wounded 검성, and not while the bar holds one", function()
                        local thirst = require("brain.policies.thirst")
                        local function refill(mana)
                            battle.forget()
                            local snap, bound                          = state("poet4")
                            local lead                                 = state("warrior4")
                            local ox, oy                               = open_ground(bound, 1575)
                            snap.world.map, snap.world.x, snap.world.y = 1575, ox + 3, oy
                            lead.world.map, lead.world.x, lead.world.y = 1575, ox + 1, oy
                            lead.self.hp                               = math.floor(lead.self.max_hp * 0.2)
                            local mobs                                 = { mob_named("흉노전사", ox, oy, 901),
                                mob_named("흉노전사", ox + 1, oy - 1, 902), mob_named("흉노전사", ox + 1, oy + 1, 903) }
                            for _, seen in ipairs(mobs) do
                                seen.attack = "AGGRESSIVE"
                            end
                            snap.world.mobs, lead.world.mobs = mobs, mobs
                            lead.record.memory.battle        = { map = 1575, oid = 901 }
                            snap.self.mp                     = mana
                            local kept                       = {}
                            for _, learned in ipairs(snap.spells) do
                                if learned.name ~= "백호의희원" and learned.name ~= "백호의희원'첨" then
                                    table.insert(kept, learned)
                                end
                            end
                            snap.spells             = kept
                            local names             = { lead.self.name, snap.self.name }
                            snap.group, snap.leader = names, names[1]
                            lead.group, lead.leader = names, names[1]
                            snap.party              = { party.profile(lead, bound, nil) }
                            bound.ally              = function(name)
                                return name == lead.self.name and { oid = 9101, x = lead.world.x, y = lead.world.y } or nil
                            end
                            return thirst.refill(snap, bound)
                        end
                        local dry, held = refill(8000), refill(12000)
                        return dry ~= nil and dry > 0 and held == nil,
                            string.format("dry=%s held=%s", tostring(dry), tostring(held))
                    end),
                    case("a mob that strikes no blows leaves no step off to weigh in the fight after a strike", function()
                        local snap, bound, mob, crew = poets_beside(0.5)
                        mob.attack                   = "NONE"
                        local stand                  = combat.outcome(snap, bound, mob, nil, nil, nil,
                            { crew = crew, crowd = 0, kite = 0 })
                        local kite                   = combat.outcome(snap, bound, mob, nil, nil, nil,
                            { crew = crew, crowd = 0, kite = math.huge })
                        return math.abs(kite.time - stand.time) < 1,
                            string.format("stand=%.0f kite=%.0f", stand.time, kite.time)
                    end),
                    case("a low warrior alone waits for full hp before 건곤대나이 at a skeleton it cannot kill in one", function()
                        local crewed              = apart_floors("poet65", "warrior63")
                        local snap, bound         = state("warrior63")
                        snap.world.map            = crewed.world.map
                        local mob                 = mob_named("칼든해골", snap.world.x - 1, snap.world.y, 501)
                        mob.attack                = "AGGRESSIVE"
                        snap.world.mobs           = { mob }
                        snap.self.hp              = math.floor(snap.self.max_hp * 0.7)
                        snap.self.struck          = 0
                        snap.record.memory.battle = { map = snap.world.map, oid = 501 }
                        local pick                = battle.choose(snap, bound, mob, true)
                        local strike              = nil
                        for _, option in ipairs(combat.options(snap, mob).strike) do
                            strike = strike or option
                        end
                        local whole = strike ~= nil and strike.damage >= (mob.hp or 0) * (mob.ratio or 1)
                        return strike ~= nil and whole == false and pick ~= nil and pick.kind ~= "STRIKE",
                            string.format("strike=%s whole=%s pick=%s/%s", tostring(strike and strike.name),
                                tostring(whole),
                                tostring(pick and pick.kind), tostring(pick and pick.key))
                    end),
                    case("a mage struck hard by two mobs steps off before it strikes, and beside one weak mob strikes", function()
                        local function chosen(name, count)
                            local snap, bound                          = state("mage91")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 8
                            local spots                                = { { 9, 9 }, { 10, 8 } }
                            local mobs                                 = {}
                            for index = 1, count do
                                local mob  = mob_named(name, spots[index][1], spots[index][2], 900 + index)
                                mob.attack = "AGGRESSIVE"
                                mob.ratio  = 0.8
                                table.insert(mobs, mob)
                            end
                            snap.world.mobs  = mobs
                            snap.self.struck = 0
                            local step       = require("brain.tasks.gather").step_worth(snap, bound)
                            local strike     = require("brain.tasks.defend").value(snap, bound)
                            return step ~= nil and step > strike,
                                string.format("%s/%s", tostring(step), tostring(strike))
                        end
                        local pressed, how = chosen("\xec\x9d\xbc\xeb\xb3\xb8\xeb\xb0\x80\xec\xa0\x95\x27\xec\x9c\xa0", 2)
                        local weak, why    = chosen("\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 1)
                        return pressed and weak == false, string.format("pressed=%s weak=%s", how, why)
                    end),
                    case("a mage keeps its falling warrior up before it poisons the mobs in sight", function()
                        local support = require("brain.trees.support")
                        local function tended(hp, dps)
                            local snap, bound                          = state("mage91", { hp = 2499, mp = 2810 })
                            local mate                                 = state("warrior93", { hp = hp, mp = 83 })
                            snap.world.map, snap.world.x, snap.world.y = 5245, 15, 23
                            snap.record.memory.commit                  = "평양흑해골굴"
                            mate.world.map, mate.world.x, mate.world.y = 5245, 13, 23
                            snap.buffs                                 = { "무장", "보호" }
                            mate.buffs                                 = { "무장", "보호" }
                            local a                                    = mob_named("\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 12, 23, 901); a.attack = "AGGRESSIVE"; a.ratio = 0.55
                            local b                                    = mob_named("\xec\xa7\x80\xed\x95\xb4\xea\xb3\xa8", 14, 22, 902); b.attack = "AGGRESSIVE"; b.ratio = 0.37
                            local far                                  = {
                                mob_named("\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 10, 18, 911), mob_named("\xec\xa3\xbc\xed\x95\xb4\xea\xb3\xa8", 7, 19, 912), mob_named(
                                "\xec\x9e\x90\xed\x95\xb4\xea\xb3\xa8", 6, 24, 913),
                                mob_named("\xec\xa7\x80\xed\x95\xb4\xea\xb3\xa8", 7, 21, 914), mob_named("\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 9, 26, 915),
                            }
                            snap.world.mobs                            = { a, b }
                            for _, mob in ipairs(far) do
                                mob.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, mob)
                            end
                            snap.party           = { party.profile(mate, bound, nil) }
                            snap.party[1].task   = "DEFEND"
                            snap.party[1].battle = { map = 5245, oid = 901 }
                            local total          = (a.hp or 0) * a.ratio + (b.hp or 0) * b.ratio
                            snap.party[1].peril  = {
                                drain = 120,
                                drains = { ["901"] = 60, ["902"] = 60 },
                                hp = total,
                                dps = dps,
                                attackers = { 901, 902 },
                            }
                            snap.group           = { mate.self.name, snap.self.name }
                            snap.leader          = mate.self.name
                            bound.ally           = function(name)
                                return name == mate.self.name and { oid = 9001, x = 13, y = 23, percent = 100 * hp // mate.self.max_hp } or nil
                            end
                            local found          = require("brain.tree").run(support.tend, snap, bound)
                            local action         = found ~= nil and found.action or {}
                            return tostring(action.key), tostring(action.oid)
                        end
                        local falling, at = tended(1933, 300)
                        local whole       = tended(state("warrior93").self.max_hp, 2000)
                        return falling ~= "\xec\xa4\x91\xeb\x8f\x85" and falling ~= "nil" and whole == "\xec\xa4\x91\xeb\x8f\x85",
                            string.format("falling=%s@%s whole=%s", falling, at, whole)
                    end),
                    case("a fighting crewmate's heal fuels its hp strike without a shared battle", function()
                        local aid = require("brain.tasks.aid")
                        local function healed(shared)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 420, 25, 25
                            mate.world.map, mate.world.x, mate.world.y = 420, 25, 27
                            mate.self.hp                               = 1500
                            snap.world.mobs                            = { mob_named("해골", 25, 28, 701) }
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "DEFEND"
                            if shared then
                                snap.party[1].battle = { map = 420, oid = 701 }
                            end
                            snap.group  = { snap.self.name, mate.self.name }
                            snap.leader = snap.self.name
                            bound.ally  = function(name)
                                return name == mate.self.name and { oid = 9001, percent = 100 * mate.self.hp / mate.self.max_hp } or nil
                            end
                            return aid.worth("heal")(snap, bound)
                        end
                        local shared, unshared = healed(true), healed(false)
                        return shared ~= nil and unshared ~= nil and math.abs(shared - unshared) < 1e-6,
                            string.format("shared=%s unshared=%s", tostring(shared), tostring(unshared))
                    end),
                    case("a poet beside its resting warrior strikes back for its own share without mana, alone or out of sight in full", function()
                        local function strike(percent, mate_map, mate_x)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 420, 25, 26
                            mate.world.map, mate.world.x, mate.world.y = mate_map, mate_x or 25, 26
                            snap.self.hp, snap.self.mp                 = 2500, 1900
                            mate.self.hp                               = mate.self.max_hp * percent // 100
                            snap.self.struck                           = 0
                            snap.world.mobs                            = { mob_named("해골", 24, 26, 701), mob_named("칼든해골", 25, 25, 702),
                                mob_named("해골", 26, 26, 703), mob_named("칼든해골", 25, 27, 704) }
                            snap.record.memory.marks                   = {}
                            for _, mob in ipairs(snap.world.mobs) do
                                snap.record.memory.marks[tostring(mob.oid)] = { ["혼마술"] = snap.now }
                            end
                            snap.party          = { party.profile(mate, bound, nil) }
                            snap.party[1].task  = "REST"
                            snap.party[1].buffs = { "보호", "무장" }
                            snap.buffs          = { "보호", "무장" }
                            snap.group          = { snap.self.name, mate.self.name }
                            snap.leader         = snap.self.name
                            bound.ally          = function(name)
                                return name == mate.self.name and mate_map == 420 and math.abs(mate.world.x - snap.world.x) <= data.sight.x and { oid = 9001, percent = percent } or
                                    nil
                            end
                            local defend        = require("brain.tasks.defend")
                            local found         = battle.target(snap, bound, function(mob)
                                return battle.attacking(snap, mob) and battle.struck(snap, mob)
                            end)
                            local whole         = found.choice.value
                            return defend.value(snap, bound) - math.max(0, whole), defend.strike_back(snap, bound).key
                        end
                        local full, full_key   = strike(100, 420)
                        local hurt, hurt_key   = strike(30, 420)
                        local alone, alone_key = strike(100, 22)
                        local far, far_key     = strike(30, 420, 37)
                        return full_key ~= "화염주" and hurt_key ~= "화염주" and full <= 1e-9 and hurt <= 1e-9 and alone_key == "화염주" and far_key == "화염주",
                            string.format("full=%s/%s hurt=%s/%s alone=%s/%s far=%s/%s", tostring(full), full_key,
                                tostring(hurt), hurt_key, tostring(alone), alone_key, tostring(far), far_key)
                    end),
                    case("a poet hit beside a low warrior heals instead of striking back", function()
                        local snap, bound                          = state("poet65")
                        local mate                                 = state("warrior63")
                        snap.world.map, snap.world.x, snap.world.y = 420, 25, 26
                        mate.world.map, mate.world.x, mate.world.y = 420, 25, 26
                        snap.self.hp, snap.self.mp                 = 2529, 2223
                        mate.self.hp                               = 900
                        snap.self.struck                           = 0
                        snap.world.mobs                            = { mob_named("해골", 25, 25, 601), mob_named("칼든해골", 26,
                            26, 602),
                            mob_named("칼든해골", 24, 26, 603), mob_named("해골", 25, 27, 604) }
                        for _, mob in ipairs(snap.world.mobs) do
                            mob.applied = { ["혼마술"] = true }
                        end
                        snap.party          = { party.profile(mate, bound, nil) }
                        snap.party[1].task  = "DEFEND"
                        snap.party[1].buffs = { "보호", "무장" }
                        snap.buffs          = { "보호", "무장" }
                        snap.group          = { snap.self.name, mate.self.name }
                        snap.leader         = snap.self.name
                        bound.ally          = function(name)
                            return name == mate.self.name and { oid = 9001, percent = 100 * mate.self.hp / mate.self.max_hp } or nil
                        end
                        local pick          = decide.choose(snap, bound, nil, nil)
                        local strike        = require("brain.tasks.defend").value(snap, bound)
                        local care          = require("brain.tasks.aid").value(snap, bound)
                        return pick ~= nil and (pick.task == "AID" or pick.task == "REST") and strike < care,
                            string.format("%s/%s key=%s strike=%s care=%s", tostring(pick and pick.task),
                                tostring(pick and pick.kind), tostring(pick and pick.key), tostring(strike),
                                tostring(care))
                    end),
                    case("a poet beside its fighting warrior leaves the attacker to it with nothing to aid", function()
                        local snap, bound                          = state("poet65")
                        local mate                                 = state("warrior63")
                        snap.world.map, snap.world.x, snap.world.y = 420, 25, 26
                        mate.world.map, mate.world.x, mate.world.y = 420, 25, 27
                        snap.self.struck                           = 0
                        snap.world.mobs                            = { mob_named("해골", 25, 25, 601), mob_named("칼든해골", 25,
                            28, 602) }
                        for _, mob in ipairs(snap.world.mobs) do
                            mob.applied = { ["혼마술"] = true }
                        end
                        snap.party          = { party.profile(mate, bound, nil) }
                        snap.party[1].task  = "DEFEND"
                        snap.party[1].buffs = { "보호", "무장" }
                        snap.buffs          = { "보호", "무장" }
                        snap.group          = { snap.self.name, mate.self.name }
                        snap.leader         = snap.self.name
                        bound.ally          = function(name)
                            return name == mate.self.name and { oid = 9001, percent = 100 } or nil
                        end
                        local strike        = require("brain.tasks.defend").value(snap, bound)
                        local pick          = decide.choose(snap, bound, nil, nil)
                        return strike < 0 and (pick == nil or pick.task ~= "DEFEND"),
                            string.format("strike=%s pick=%s/%s key=%s", tostring(strike), tostring(pick and pick.task),
                                tostring(pick and pick.kind), tostring(pick and pick.key))
                    end),
                    case("a poet's mana is priced as its fighting warrior's fuel", function()
                        local aid = require("brain.tasks.aid")
                        local function fueling(task)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 420, 25, 25
                            mate.world.map, mate.world.x, mate.world.y = 420, 25, 27
                            snap.world.mobs                            = { mob_named("해골", 25, 28, 701) }
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = task
                            snap.group                                 = { snap.self.name, mate.self.name }
                            return aid.fueling(snap, bound)
                        end
                        local fighting, resting = fueling("DEFEND"), fueling("REST")
                        return fighting > 0 and resting == 0, string.format("fighting=%s resting=%s", fighting, resting)
                    end),
                    case("a poet hunting beside its warrior keeps its mana for the warrior's heals", function()
                        local function hunting(mate_map)
                            local snap, bound                          = state("poet65")
                            local lead, seen                           = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 420, 25, 9
                            lead.world.map, lead.world.x, lead.world.y = mate_map, 25, 8
                            snap.world.mobs                            = { mob_named("해골", 25, 13, 801) }
                            snap.world.mobs[1].applied                 = { ["혼마술"] = true }
                            lead.group                                 = { lead.self.name, snap.self.name }
                            lead.leader                                = lead.self.name
                            lead.record.memory.commit                  = "국내해골굴"
                            snap.party                                 = { party.profile(lead, seen, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.party[1].plan                         = {
                                name = "국내해골굴",
                                rate = 1,
                                floors = { { map = 420, targets = { "해골" } }, { map = 421, targets = { "해골" } } },
                                gate = 22
                            }
                            snap.group                                 = { lead.self.name, snap.self.name }
                            snap.leader                                = lead.self.name
                            snap.record.memory.commit                  = "국내해골굴"
                            snap.buffs                                 = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            local found = battle.target(snap, bound, function(mob)
                                return mob.oid == 801
                            end)
                            data.trace = true
                            local pick = decide.choose(snap, bound, nil, nil)
                            local rows = decide.offers[snap.self.name] or {}
                            data.trace = false
                            return found, pick, rows[1] and rows[1].path or "",
                                require("brain.tasks.aid").fueling(snap, bound,
                                    found and found.mob)
                        end
                        local found, pick, path, fuel = hunting(420)
                        local _, _, _, apart          = hunting(22)
                        local struck                  = path:match(">strike$") ~= nil or path:match(">strike>") ~= nil
                        return found ~= nil and found.choice.key ~= "화염주" and fuel > 0 and apart == 0 and struck == false,
                            string.format("key=%s fuel=%s apart=%s pick=%s/%s path=%s",
                                tostring(found and found.choice.key),
                                tostring(fuel), tostring(apart), tostring(pick and pick.task),
                                tostring(pick and pick.kind), path)
                    end),
                    case("a poet leading its warrior names it the vanguard and keeps with it", function()
                        local snap, bound                          = state("poet65")
                        local mate, seen                           = state("warrior63")
                        snap.world.map, snap.world.x, snap.world.y = 420, 25, 9
                        mate.world.map, mate.world.x, mate.world.y = 420, 25, 8
                        snap.world.mobs                            = { mob_named("해골", 25, 13, 802) }
                        snap.world.mobs[1].applied                 = { ["혼마술"] = true }
                        mate.group                                 = { snap.self.name, mate.self.name }
                        mate.leader                                = snap.self.name
                        snap.party                                 = { party.profile(mate, seen, nil) }
                        snap.party[1].task                         = "FIELD"
                        snap.group                                 = { snap.self.name, mate.self.name }
                        snap.leader                                = snap.self.name
                        snap.record.memory.commit                  = "국내해골굴"
                        snap.buffs                                 = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell ~= nil and spell.role == "BUFF" then
                                table.insert(snap.buffs, learned.name)
                            end
                        end
                        data.trace   = true
                        local pick   = decide.choose(snap, bound, nil, nil)
                        local rows   = decide.offers[snap.self.name] or {}
                        data.trace   = false
                        local path   = rows[1] and rows[1].path or ""
                        local posted = party.profile(snap, bound, nil).vanguard
                        mate.party   = { party.profile(snap, bound, nil) }
                        mate.group   = { snap.self.name, mate.self.name }
                        mate.leader  = snap.self.name
                        local read   = party.vanguard_name(mate, seen)
                        return posted == mate.self.name and read == mate.self.name and pick ~= nil and path:match(">strike$") == nil and path:match(">strike>") == nil and
                            path:match("advance_crew") ~= nil,
                            string.format("posted=%s read=%s pick=%s/%s path=%s", tostring(posted), tostring(read),
                                tostring(pick and pick.task), tostring(pick and pick.kind), path)
                    end),
                    case("the vanguard is the melee hitter first, else the crewmate that stands the most blows", function()
                        local function front(me, other, changes)
                            local snap, bound = state(me)
                            local mate        = state(other)
                            for key, value in pairs(changes or {}) do
                                mate.self[key] = value
                            end
                            snap.party  = { party.profile(mate, bound, nil) }
                            snap.group  = { snap.self.name, mate.self.name }
                            snap.leader = snap.self.name
                            return party.vanguard_name(snap, bound), snap.self.name, mate.self.name
                        end
                        local warrior, _, fighter = front("poet65", "warrior63")
                        local rogue, _, stabber   = front("poet65", "rogue50")
                        local sturdy, _, caster   = front("poet65", "poet65", { name = "poet65_b", max_hp = 9000 })
                        return warrior == fighter and rogue == stabber and sturdy == caster,
                            string.format("warrior=%s rogue=%s sturdy=%s", tostring(warrior), tostring(rogue),
                                tostring(sturdy))
                    end),
                    case("a mob I cannot beat is passed alone but never when it keeps up or the pass could end me", function()
                        local danger = require("brain.policies.danger")
                        local function braving(changes, mate_at, steps)
                            local snap, bound                          = state("poet65")
                            snap.world.map, snap.world.x, snap.world.y = 420, 23, 22
                            local mob                                  = mob_named("칼든해골", 21, 22, 901)
                            mob.hp                                     = 100000000
                            for key, value in pairs(changes or {}) do
                                mob[key] = value
                            end
                            snap.world.mobs = { mob }
                            if mate_at ~= nil then
                                local mate = state("warrior63")
                                mate.world.map, mate.world.x, mate.world.y = 420, mate_at.x, mate_at.y
                                snap.party = { party.profile(mate, bound, nil) }
                                snap.group = { snap.self.name, mate.self.name }
                                snap.leader = snap.self.name
                            end
                            return battle.braves(snap, bound, mob, steps or 2), danger.hostile(snap, bound, mob)
                        end
                        local alone, hostile = braving(nil, nil)
                        local chaser         = braving({ speed = 200 }, nil)
                        local crushing       = braving({ damage = 800, least = 700 }, nil, 80)
                        return hostile and alone and chaser == false and crushing == false,
                            string.format("hostile=%s alone=%s chaser=%s crushing=%s", tostring(hostile), tostring(alone),
                                tostring(chaser), tostring(crushing))
                    end),
                    case("a leader kept off its way is fetched, else the crew meets at its vanguard, under blows or not", function()
                        local function rally(stuck, detail, hit)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 420, 23, 22
                            mate.world.map, mate.world.x, mate.world.y = 420, 10, 22
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.group                                 = { snap.self.name, mate.self.name }
                            snap.leader                                = snap.self.name
                            snap.record.memory.commit                  = "국내해골굴"
                            snap.record.memory.spot                    = {
                                map = 420,
                                x = 23,
                                y = 22,
                                at = snap.now - 5000
                            }
                            if stuck then
                                snap.record.memory.blocked = {
                                    map = 420,
                                    at = snap.now - 100,
                                    since = snap.now - 100,
                                    detail = detail
                                }
                            end
                            if hit then
                                snap.world.mobs  = { mob_named("칼든해골", 23, 21, 911) }
                                snap.self.struck = 0
                            end
                            local found = party.rally(snap, bound)
                            return found and found.name, snap.self.name, mate.self.name
                        end
                        local kept, leader   = rally(true, "THREAT")
                        local crowded        = rally(true, "CHARACTER")
                        local struck         = rally(false, nil, true)
                        local free, _, front = rally(false)
                        return kept == leader and crowded == front and struck == front and free == front,
                            string.format("kept=%s leader=%s crowded=%s struck=%s free=%s front=%s",
                                tostring(kept), tostring(leader), tostring(crowded), tostring(struck), tostring(free),
                                tostring(front))
                    end),
                    case("a leader keeps the entrance it came in from once inside the ground", function()
                        local function gate(map, x, y)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = map, x, y
                            mate.world.map, mate.world.x, mate.world.y = map, x, y + 1
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.group                                 = { snap.self.name, mate.self.name }
                            snap.leader                                = snap.self.name
                            snap.record.memory.commit                  = "국내해골굴"
                            local plan                                 = party.plan(snap, bound)
                            return plan and plan.gate, plan
                        end
                        local outside, plan = gate(22, 146, 20)
                        local inside        = gate(420, 25, 20)
                        local floor         = false
                        for _, entry in ipairs(plan and plan.floors or {}) do
                            floor = floor or entry.map == outside
                        end
                        return outside ~= nil and floor == false and inside == outside,
                            string.format("outside=%s inside=%s plan=%s", tostring(outside), tostring(inside),
                                tostring(plan and plan.name))
                    end),
                    case("a warrior short of mana under blows does not weigh a cure against a drink", function()
                        local snap, bound                          = state("warrior63")
                        snap.world.map, snap.world.x, snap.world.y = 420, 25, 20
                        snap.world.mobs                            = { mob_named("칼든해골", 25, 21, 951), mob_named("칼든해골",
                            24, 20, 952),
                            mob_named("칼든해골", 26, 20, 953) }
                        snap.self.struck                           = 0
                        snap.self.hp                               = snap.self.max_hp - 100
                        snap.self.mp                               = 48
                        local kept                                 = {}
                        for _, item in ipairs(snap.bag.items) do
                            if item.name == "동동주" then
                                table.insert(kept, item)
                            end
                        end
                        snap.bag.items = kept
                        data.trace = true
                        decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        data.trace = false
                        local path = rows[1] and rows[1].path or ""
                        return path ~= "" and path:find("replenish", 1, true) == nil, path
                    end),
                    case("a member that followed the crew back in ends its servicing", function()
                        local function serviced(joined)
                            local snap, bound            = apart_floors("poet65", "warrior63")
                            snap.record.memory.servicing = { at = 1000, leave = true }
                            snap.record.memory.joined    = joined
                            snap.record.memory.entry     = { roster = ground.roster_of(snap.world.map), at = joined }
                            decide.lap({ remember = function() end }, 1, snap, { kind = ACTION.HOLD, task = "FIELD" },
                                bound)
                            return snap.record.memory.servicing
                        end
                        local back    = serviced(2000)
                        local leaving = serviced(500)
                        return back == nil and leaving ~= nil,
                            string.format("back=%s leaving=%s", tostring(back ~= nil), tostring(leaving ~= nil))
                    end),
                    case("a warrior beside its poet still strikes back", function()
                        local snap, bound                          = state("warrior63")
                        local mate                                 = state("poet65")
                        snap.world.map, snap.world.x, snap.world.y = 420, 25, 26
                        snap.record.memory.commit                  = "국내해골굴"
                        mate.world.map, mate.world.x, mate.world.y = 420, 25, 27
                        snap.self.struck                           = 0
                        snap.world.mobs                            = { mob_named("해골", 25, 25, 601) }
                        snap.party                                 = { party.profile(mate, bound, nil) }
                        snap.party[1].task                         = "AID"
                        snap.group                                 = { snap.self.name, mate.self.name }
                        snap.leader                                = snap.self.name
                        snap.buffs                                 = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell ~= nil and spell.role == "BUFF" then
                                table.insert(snap.buffs, learned.name)
                            end
                        end
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "DEFEND",
                            string.format("%s/%s key=%s", tostring(pick and pick.task),
                                tostring(pick and pick.kind), tostring(pick and pick.key))
                    end),
                    case("crew that entered after the escape ignores it", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        snap.record.memory.entry = { roster = "floor", at = snap.now - 1000 }
                        snap.party[1].fleeing = {
                            map = snap.party[1].world.map,
                            name = "해골",
                            at = snap.now - 9000,
                            ends = snap.now - 5000
                        }
                        local notice = require("brain.tasks.escape").crew_notice(snap)
                        return notice == nil, tostring(notice and notice.name)
                    end),
                    case("an escape from another ground is not my escape", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        snap.record.memory.entry = { roster = "floor", at = snap.now - 60000 }
                        snap.party[1].fleeing = { map = 14, name = "해골", at = snap.now - 1000, ends = snap.now + 3000 }
                        local notice = require("brain.tasks.escape").crew_notice(snap)
                        return notice == nil, tostring(notice and notice.name)
                    end),
                    case("a member back at the entrance waits there while its leader inside is about to leave for servicing", function()
                        local snap, bound = recorded("member_enters_before_leader_leaves")
                        local lead        = party.leader(snap)
                        local plan        = party.plan(snap, bound)
                        local gate        = party.entry_gate(snap, bound, plan)
                        local before      = party.outbound(snap, gate)
                        local pick        = decide.choose(snap, bound, nil, nil)
                        local dest        = pick ~= nil and pick.dest or {}
                        local stays       = pick ~= nil and (pick.kind == ACTION.HOLD or (dest.maps == nil and dest.map == snap.world.map))
                        lead.joined       = snap.now
                        local led         = party.outbound(snap, gate)
                        lead.joined       = nil
                        lead.servicing    = nil
                        lead.heading      = { gate }
                        local staging     = party.outbound(snap, gate)
                        return before == true and stays == true and led == false and staging == true,
                            string.format("outbound=%s kind=%s dest=%s/%s led=%s staging=%s", tostring(before),
                                tostring(pick and pick.kind), tostring(dest.map), tostring(dest.maps and dest.maps[1]),
                                tostring(led), tostring(staging))
                    end),
                    case("a leader on a floor past the entrance with its crew still outside goes to the entrance", function()
                        local probe, seen = apart_floors("warrior63", "poet65")
                        local gate        = party.plan(probe, seen).gate
                        local function pick(world)
                            local snap, bound = apart_floors("warrior63", "poet65",
                                world ~= nil and { world = world } or nil)
                            data.trace        = true
                            local found       = decide.choose(snap, bound, nil, nil)
                            data.trace        = false
                            local rows        = decide.offers[snap.self.name] or {}
                            local dest        = found ~= nil and found.dest or {}
                            return party.passing_through(snap, bound), rows[1] ~= nil and rows[1].path or "",
                                dest.maps ~= nil and dest.maps[1] or nil
                        end
                        local out, path, to  = pick({ map = gate, x = 1, y = 1 })
                        local inside, within = pick(nil)
                        return
                            ground.floor_at(gate) == nil and out == true and string.find(path, "to_entrance", 1, true) ~= nil and to == gate and inside == false and
                            string.find(within, "to_entrance", 1, true) == nil,
                            string.format("gate=%s out=%s path=%s to=%s inside=%s within=%s", tostring(gate),
                                tostring(out), path,
                                tostring(to), tostring(inside), within)
                    end),
                    case("a regroup ends once the bot enters the ground again", function()
                        local snap = after_flight("rogue50", "poet65")
                        local before = party.regrouping(snap)
                        snap.record.memory.joined = snap.now
                        return before == true and party.regrouping(snap) == false,
                            string.format("before=%s after=%s", tostring(before), tostring(party.regrouping(snap)))
                    end),
                    case("a regroup ends once the leader has gone back in after the flight", function()
                        local snap, _, lead = after_flight("rogue50", "poet65")
                        lead.joined = snap.now
                        return party.regrouping(snap) == false, tostring(party.regrouping(snap))
                    end),
                    case("a poet that heals itself with mana to spare needs no hp supplies", function()
                        local snap, bound = state("poet65")
                        if require("brain.policies.recovery").heal(snap) == nil then
                            return false, "premise: no heal skill"
                        end
                        local need = require("brain.tasks.supply").need_of(snap, bound, "hp")
                        return need == nil, tostring(need and need.usage)
                    end),
                    case("leaving the floor mid-hunt for supplies starts servicing for the group", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        snap.record.memory.servicing, snap.record.memory.serviced = nil, snap.now - 60000
                        decide.lap({ remember = function() end }, 1, snap,
                            { kind = ACTION.MOVE, task = "SUPPLY", dest = { maps = { 14 } } }, bound)
                        local started = snap.record.memory.servicing
                        return started ~= nil and started.leave == true, tostring(started and started.at)
                    end),
                    case("servicing started by a crewmate makes a member on the floor walk out", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        snap.party[1].servicing = { at = snap.now - 1000, leave = true }
                        snap.record.memory.servicing, snap.record.memory.serviced = nil, snap.now - 60000
                        snap.record.memory.entry = { roster = ground.roster_of(snap.world.map), at = snap.now - 60000 }
                        decide.lap({ remember = function() end }, 1, snap, { kind = ACTION.HOLD, task = "FIELD" }, bound)
                        local adopted = snap.record.memory.servicing
                        local gate = party.entry_gate(snap, bound, party.plan(snap, bound))
                        local pick = decide.choose(snap, bound, nil, nil)
                        local maps = pick ~= nil and pick.dest ~= nil and (pick.dest.maps or { pick.dest.map }) or {}
                        return adopted ~= nil and pick ~= nil and pick.kind == ACTION.MOVE and maps[1] == gate,
                            string.format("adopted=%s task=%s kind=%s dest=%s gate=%s", tostring(adopted ~= nil),
                                tostring(pick and pick.task), tostring(pick and pick.kind), tostring(maps[1]),
                                tostring(gate))
                    end),
                    case("a member coming back onto the floor after servicing does not walk straight out again", function()
                        local function path(entry)
                            local snap, bound            = apart_floors("poet65", "warrior63")
                            snap.record.memory.servicing = { at = snap.now - 5000, leave = true }
                            snap.record.memory.serviced  = nil
                            snap.record.memory.entry     = entry ~= nil and { roster = ground.roster_of(snap.world.map), at = snap.now + entry } or nil
                            data.trace                   = true
                            decide.choose(snap, bound, nil, nil)
                            local rows = decide.offers[snap.self.name] or {}
                            data.trace = false
                            return rows[1] ~= nil and rows[1].path or ""
                        end
                        local entering = path(nil)
                        local inside   = path(-60000)
                        return string.find(entering, "service_exit", 1, true) == nil and string.find(inside, "service_exit", 1, true) ~= nil,
                            string.format("entering=%s inside=%s", entering, inside)
                    end),
                    case("the vanguard waits for a crewmate at the edge of walking reach and walks once it closes in", function()
                        local escort = require("brain.policies.escort")
                        local function pick(x, y)
                            local snap, bound                          = apart_floors("warrior63", "poet65")
                            local mate                                 = snap.party[1]
                            snap.world.map, snap.world.x, snap.world.y = 421, 18, 6
                            snap.record.memory.commit                  = "국내해골굴"
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, x, y
                            mate.task                                  = "FIELD"
                            local plan                                 = party.plan(snap, bound)
                            local name                                 = nil
                            for _, floor in ipairs(plan.floors) do
                                if floor.map == snap.world.map then
                                    name = floor.targets[1]
                                end
                            end
                            snap.world.mobs = { mob_named(name, 22, 3, 777) }
                            local walk      = bound.steps(snap.world.map, x, y, { { x = 18, y = 6, range = 0 } })[1]
                            return decide.choose(snap, bound, nil, nil), walk
                        end
                        local far        = pick(14, 9)
                        local near, walk = pick(16, 8)
                        local dest       = near ~= nil and near.dest or {}
                        return far ~= nil and far.kind == ACTION.HOLD and far.leashed == true and near ~= nil and near.kind == ACTION.MOVE and dest.steps == escort.reach() - walk,
                            string.format("far=%s/%s near=%s steps=%s walk=%s", tostring(far and far.kind),
                                tostring(far and far.leashed), tostring(near and near.kind), tostring(dest.steps),
                                tostring(walk))
                    end),
                    case("the vanguard walks its step of a traffic plan though the step takes it past a crewmate's walking reach", function()
                        local function pick(planned)
                            local snap, bound                          = apart_floors("warrior63", "poet65")
                            local mate                                 = snap.party[1]
                            local me                                   = snap.self.name
                            snap.world.map, snap.world.x, snap.world.y = 421, 18, 6
                            snap.record.memory.commit                  = "국내해골굴"
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, 14, 9
                            mate.task                                  = "FIELD"
                            local plan                                 = party.plan(snap, bound)
                            local name                                 = nil
                            for _, floor in ipairs(plan.floors) do
                                if floor.map == snap.world.map then
                                    name = floor.targets[1]
                                end
                            end
                            snap.world.mobs = { mob_named(name, 22, 3, 777) }
                            local here      = bound.steps(snap.world.map, 14, 9, { { x = 18, y = 6, range = 0 } })[1]
                            local away      = nil
                            for _, tile in ipairs({ { x = 19, y = 6 }, { x = 18, y = 5 }, { x = 17, y = 6 }, { x = 18, y = 7 } }) do
                                local walk = bound.steps(snap.world.map, 14, 9, { { x = tile.x, y = tile.y, range = 0 } })
                                    [1]
                                if away == nil and type(walk) == "number" and type(here) == "number" and walk > here and walk < math.huge then
                                    away = tile
                                end
                            end
                            if planned and away ~= nil then
                                bound.direct(me, {
                                    id = "v",
                                    map = snap.world.map,
                                    steps = { { x = 18, y = 6 }, away },
                                    done = 1,
                                    made = snap.now,
                                    members = { me }
                                })
                            end
                            local found = decide.choose(snap, bound, nil, nil)
                            bound.direct(me, nil)
                            return found, away
                        end
                        local held       = pick(false)
                        local step, away = pick(true)
                        local dest       = step ~= nil and step.dest or {}
                        return held ~= nil and held.leashed == true and away ~= nil and step ~= nil and step.kind == ACTION.MOVE and step.leashed == nil and dest.traffic == "v" and
                            dest.x == away
                            .x and dest.y == away.y,
                            string.format("held=%s/%s away=%s,%s step=%s/%s dest=%s,%s traffic=%s",
                                tostring(held and held.kind), tostring(held and held.leashed), tostring(away and away.x),
                                tostring(away and away.y), tostring(step and step.kind), tostring(step and step.leashed),
                                tostring(dest.x), tostring(dest.y), tostring(dest.traffic))
                    end),
                    case("a member closes in to the vanguard waiting for it, counted in walking steps", function()
                        local escort                               = require("brain.policies.escort")
                        local snap, bound                          = apart_floors("poet65", "rogue50")
                        local lead                                 = snap.party[1]
                        lead.world.map, lead.world.x, lead.world.y = snap.world.map, snap.world.x + 6, snap.world.y
                        lead.leashed, lead.task                    = true, "FIELD"
                        local pick                                 = decide.choose(snap, bound, nil, nil)
                        local dest                                 = pick ~= nil and pick.dest or {}
                        local walk                                 = bound.steps(snap.world.map, snap.world.x,
                            snap.world.y, { { x = lead.world.x, y = lead.world.y, range = 0 } })[1]
                        local walled, seen                         = recorded("poet_behind_leashed_rogue")
                        local rogue                                = walled.party[1]
                        local round                                = escort.steps(walled, seen, walled,
                            { { x = rogue.world.x, y = rogue.world.y } })[1]
                        local fetch                                = decide.choose(walled, seen, nil, nil)
                        local goal                                 = fetch ~= nil and fetch.dest or {}
                        return
                            pick ~= nil and pick.kind == ACTION.MOVE and dest.x == lead.world.x and dest.y == lead.world.y and type(walk) == "number" and
                            dest.steps == math.min(escort.reach(), walk) - data.adjacent and type(round) == "number" and round > data.adjacent and fetch ~= nil and
                            fetch.kind == ACTION.MOVE and goal.x == rogue.world.x and goal.y == rogue.world.y,
                            string.format("task=%s kind=%s dest=%s,%s steps=%s walk=%s walled=%s/%s %s,%s rogue=%s,%s round=%s",
                                tostring(pick and pick.task), tostring(pick and pick.kind), tostring(dest.x),
                                tostring(dest.y), tostring(dest.steps), tostring(walk), tostring(fetch and fetch.task),
                                tostring(fetch and fetch.kind), tostring(goal.x), tostring(goal.y),
                                tostring(rogue.world.x), tostring(rogue.world.y), tostring(round))
                    end),
                    case("the gap between casts walks the steps that fit toward a far crewmate", function()
                        local gather                               = require("brain.tasks.gather")
                        local snap, bound                          = apart_floors("poet65", "rogue50")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + data.adjacent + 4,
                            snap.world.y
                        local step                                 = gather.closer(snap, bound, combat.interval() - 100)
                        local short                                = gather.closer(snap, bound, data.walk / 4)
                        local dest                                 = step ~= nil and step.dest or {}
                        local walks                                = bound.steps(snap.world.map, mate.world.x,
                            mate.world.y, {
                                { x = dest.x or snap.world.x, y = dest.y or snap.world.y, range = 0 },
                                { x = snap.world.x, y = snap.world.y, range = 0 },
                            })
                        return step ~= nil and step.kind == ACTION.MOVE and dest.steps == 1 and type(walks[1]) == "number" and walks[1] < walks[2] and short == nil,
                            string.format("kind=%s steps=%s walk=%s/%s short=%s", tostring(step and step.kind),
                                tostring(dest.steps), tostring(walks[1]), tostring(walks[2]),
                                tostring(short and short.kind))
                    end),
                    case("off the ground the gap between casts waits at the entrance and never jumps", function()
                        local gather                               = require("brain.tasks.gather")
                        local go                                   = require("brain.trees.go")
                        local snap, bound                          = apart_floors("poet65", "rogue50")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + data.adjacent + 4,
                            snap.world.y
                        local inside                               = gather.closer(snap, bound, combat.interval() - 100)
                        local detour                               = { avoid = {}, closed = {} }
                        go.choose(snap, bound, inside ~= nil and inside.dest or {}, detour)
                        local stepped = #detour.jumps
                        local trip    = { avoid = {}, closed = {} }
                        go.choose(snap, bound, { maps = { 22 } }, trip)
                        local tripped = #trip.jumps
                        snap.world.map, mate.world.map = 22, 22
                        snap.world.x, snap.world.y = 146, 20
                        mate.world.x, mate.world.y = 48, 150
                        local outside = gather.closer(snap, bound, combat.interval() - 100)
                        return inside ~= nil and stepped == 0 and tripped > 0 and outside == nil,
                            string.format("inside=%s jumps=%s trip=%s outside=%s", tostring(inside and inside.kind),
                                tostring(stepped), tostring(tripped), tostring(outside and outside.kind))
                    end),
                    case("a crewmate beside me keeps the gap between casts still, and a mob beside me keeps a striker", function()
                        local gather                               = require("brain.tasks.gather")
                        local snap, bound                          = apart_floors("poet65", "rogue50")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x - 1, snap.world.y
                        local near                                 = gather.closer(snap, bound, combat.interval())
                        local warrior, guard                       = apart_floors("warrior63", "poet65")
                        local partner                              = warrior.party[1]
                        partner.world.map                          = warrior.world.map
                        partner.world.x                            = warrior.world.x + data.adjacent + 4
                        partner.world.y                            = warrior.world.y
                        warrior.world.mobs                         = { mob_named("칼든해골", warrior.world.x - 1,
                            warrior.world.y, 501) }
                        local fighting                             = gather.closer(warrior, guard, combat.interval())
                        return near == nil and fighting == nil,
                            string.format("near=%s fighting=%s", tostring(near and near.kind),
                                tostring(fighting and fighting.kind))
                    end),
                    case("a poet the skeleton beside it comes for steps off it between casts", function()
                        local gather                               = require("brain.tasks.gather")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 3, snap.world.y
                        local skeleton                             = mob_named("칼든해골", snap.world.x - 1, snap.world.y,
                            501)
                        snap.world.mobs                            = { skeleton }
                        local chaser                               = party.chaser(snap, skeleton, snap.world)
                        local step                                 = gather.closer(snap, bound, combat.interval())
                        local dest                                 = step ~= nil and step.dest or {}
                        local off                                  = dest.x ~= nil and math.abs(dest.x - skeleton.x) + math.abs(dest.y - skeleton.y) > 1
                        return chaser ~= nil and chaser.name == snap.self.name and step ~= nil and step.kind == ACTION.MOVE and off,
                            string.format("chaser=%s kind=%s dest=%s,%s", tostring(chaser and chaser.name),
                                tostring(step and step.kind), tostring(dest.x), tostring(dest.y))
                    end),
                    case("a poet whose swing outdoes its spell still steps off the mob that comes for it", function()
                        local gather                               = require("brain.tasks.gather")
                        local score                                = require("brain.policies.score")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 3, snap.world.y
                        local skeleton                             = mob_named("칼든해골", snap.world.x - 1, snap.world.y,
                            501)
                        snap.world.mobs                            = { skeleton }
                        local blow                                 = score.capability(snap, bound).blow
                        for _ = 1, 200 do
                            if blow.adjacent < blow.ranged then
                                snap.self.dam = (snap.self.dam or 0) + 10
                                blow          = score.capability(snap, bound).blow
                            end
                        end
                        local step = gather.closer(snap, bound, combat.interval())
                        local dest = step ~= nil and step.dest or {}
                        local off  = dest.x ~= nil and math.abs(dest.x - skeleton.x) + math.abs(dest.y - skeleton.y) > 1
                        return blow.adjacent >= blow.ranged and blow.heal > blow.adjacent and step ~= nil and off,
                            string.format("adjacent=%.0f ranged=%.0f heal=%.0f kind=%s dest=%s,%s", blow.adjacent,
                                blow.ranged,
                                blow.heal or -1, tostring(step and step.kind), tostring(dest.x), tostring(dest.y))
                    end),
                    case("a mage alone steps off the mob that comes for it between casts", function()
                        local gather      = require("brain.tasks.gather")
                        local crewed      = apart_floors("poet65", "warrior63")
                        local snap, bound = state("mage60")
                        snap.world.map    = crewed.world.map
                        local skeleton    = mob_named("칼든해골", snap.world.x - 1, snap.world.y, 501)
                        snap.world.mobs   = { skeleton }
                        local step        = gather.closer(snap, bound, combat.interval())
                        local dest        = step ~= nil and step.dest or {}
                        local off         = dest.x ~= nil and math.abs(dest.x - skeleton.x) + math.abs(dest.y - skeleton.y) > 1
                        return step ~= nil and step.kind == ACTION.MOVE and off,
                            string.format("kind=%s dest=%s,%s", tostring(step and step.kind), tostring(dest.x),
                                tostring(dest.y))
                    end),
                    case("a bot with no heal strikes the weak mob on it while its hp stays over what it needs, and strikes and steps off once a blow takes it under", function()
                        local rest = require("brain.tasks.rest")
                        local function commoner(hp)
                            decide.forget()
                            local snap, bound                                              = state("warrior10")
                            snap.self.class, snap.self.level                               = "WARRIOR", 5
                            snap.self.max_hp, snap.self.hp, snap.self.max_mp, snap.self.mp = 100, hp, 0, 0
                            snap.gear, snap.spells, snap.bag.items                         = {}, {}, {}
                            snap.world.mobs                                                = {
                                mob_named("다람쥐", snap.world.x + 1, snap.world.y, 102)
                            }
                            snap.world.mobs[1].acted                                       = snap.now
                            snap.world.mobs[1].ratio                                       = 0.9
                            snap.record.memory.battle                                      = { map = snap.world.map, oid = 102 }
                            snap.self.struck                                               = 100
                            return snap, bound
                        end
                        local full, bound = commoner(100)
                        local asked       = rest.asked(full, bound)
                        local struck      = decide.choose(full, bound, nil, nil)
                        local thin, guard = commoner(math.floor(asked))
                        local stepped     = decide.choose(thin, guard, nil, nil)
                        local dest        = stepped ~= nil and stepped.after ~= nil and stepped.after.dest or {}
                        return asked < 99 and struck ~= nil and struck.kind == ACTION.ATTACK and stepped ~= nil and stepped.kind == ACTION.ATTACK and dest.placed == true,
                            string.format("asked=%.1f full=%s/%s thin=%s/%s placed=%s", asked,
                                tostring(struck and struck.task),
                                tostring(struck and struck.kind), tostring(stepped and stepped.task),
                                tostring(stepped and stepped.kind), tostring(dest.placed))
                    end),
                    case("a warrior alone keeps by the mob it swings at, a step off it at most, and a mage alone with no mob about stays", function()
                        local gather         = require("brain.tasks.gather")
                        local crewed         = apart_floors("poet65", "warrior63")
                        local warrior, guard = state("warrior63")
                        warrior.world.map    = crewed.world.map
                        warrior.world.mobs   = { mob_named("칼든해골", warrior.world.x - 1, warrior.world.y, 501) }
                        local fighting       = gather.closer(warrior, guard, combat.interval())
                        local mage, bound    = state("mage60")
                        mage.world.map       = crewed.world.map
                        local idle           = gather.closer(mage, bound, combat.interval())
                        local dest           = fighting ~= nil and fighting.dest or {}
                        local stepped        = fighting ~= nil and fighting.kind == ACTION.MOVE and dest.map == warrior.world.map and dest.x ~= nil and
                            math.abs(dest.x - warrior.world.x) + math.abs(dest.y - warrior.world.y) <= 1
                        return (fighting == nil or stepped) and idle == nil,
                            string.format("fighting=%s idle=%s", tostring(fighting and fighting.kind),
                                tostring(idle and idle.kind))
                    end),
                    case("a mage shoots a mob its warrior sees though the warrior is more than seven tiles from it", function()
                        local field = require("brain.tasks.field")
                        local function found(dy)
                            local snap, bound                          = state("mage95")
                            snap.world.map, snap.world.x, snap.world.y = 5375, 9, 8
                            local mate                                 = state("warrior93")
                            mate.world.map, mate.world.x, mate.world.y = 5375, 9, 8 + dy
                            snap.party, snap.group                     = { party.profile(mate, bound, nil) },
                                { mate.self.name }
                            snap.leader                                = mate.self.name
                            local mob                                  = mob_named("\xed\x9d\x91\xed\x95\xb4\xea\xb3\xa8", 15, 8, 902)
                            mob.attack                                 = "AGGRESSIVE"
                            snap.world.mobs                            = { mob }
                            local target                               = field.target(snap, bound, { mob.name })
                            return target ~= nil and target.mob.oid or 0
                        end
                        local near = found(1)
                        local far  = found(2)
                        local out  = found(8)
                        return near == 902 and far == 902 and out == 0,
                            string.format("near=%s far=%s out=%s", tostring(near), tostring(far), tostring(out))
                    end),
                    case("a 진선 steps off where the 흉노전사 coming for it would stand beside its 검성's corpse, and not beside its 검성 alive", function()
                        local spacing = require("brain.policies.spacing")
                        local raise   = require("brain.policies.raise")
                        local function placed(ghost)
                            battle.forget()
                            party.forget()
                            local snap, bound                          = state("poet4")
                            local mate                                 = state("warrior4")
                            local x, y                                 = open_ground(bound, 1576)
                            snap.world.map, snap.world.x, snap.world.y = 1576, x, y
                            mate.world.map, mate.world.x, mate.world.y = 1576, x + 2, y
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost                         = ghost
                            profile.self.hp                            = ghost and 0 or profile.self.hp
                            profile.fallen                             = ghost and { map = 1576, at = snap.now - 1000 } or nil
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { mate.self.name, snap.self.name },
                                mate.self.name
                            snap.world.mobs                            = { mob_named("흉노전사", x + 2, y + 1, 501) }
                            return spacing.place(snap, bound, 1), mate.world, raise.soonest(snap, profile)
                        end
                        local off, corpse, soon = placed(true)
                        local alive             = placed(false)
                        local apart             = off ~= nil and math.abs(off.x - corpse.x) + math.abs(off.y - corpse.y) >= 3
                        return soon ~= nil and apart and off.spared > 0 and (alive == nil or alive.spared <= 0),
                            string.format("soon=%s off=%s spared=%s alive=%s/%s", tostring(soon),
                                off and (off.x .. "," .. off.y) or "stay", tostring(off and off.spared),
                                alive and (alive.x .. "," .. alive.y) or "stay", tostring(alive and alive.spared))
                    end),
                    case("a 진선 that promised a raise walks to see its 검성's corpse, not when it sees it nor when another 진선 is sooner", function()
                        local raise = require("brain.policies.raise")
                        local function walked(seen, rival)
                            battle.forget()
                            party.forget()
                            local snap, bound                          = state("poet4")
                            local mate                                 = state("warrior4")
                            local x, y                                 = open_ground(bound, 1576)
                            snap.world.map, snap.world.x, snap.world.y = 1576, x - 1, y
                            mate.world.map, mate.world.x, mate.world.y = 1576, x + 3, y
                            local profile                              = party.profile(mate, bound, nil)
                            profile.self.ghost                         = true
                            profile.self.hp                            = 0
                            profile.fallen                             = { map = 1576, at = snap.now - 1000 }
                            snap.party                                 = { profile }
                            snap.group, snap.leader                    = { mate.self.name, snap.self.name },
                                mate.self.name
                            if rival then
                                local other                                   = state("poet4b")
                                other.world.map, other.world.x, other.world.y = 1576, x + 3, y + 1
                                local posted                                  = party.profile(other, bound, nil)
                                posted.raising                                = { name = mate.self.name, at = snap.now, eta = 1 }
                                table.insert(snap.party, posted)
                                table.insert(snap.group, other.self.name)
                            end
                            bound.ally   = function(name)
                                return seen and name == mate.self.name and { oid = 9100, x = x + 3, y = y, percent = 0 } or nil
                            end
                            local action = raise.approach(snap, bound)
                            local gain   = action ~= nil and raise.approached(snap, bound) or nil
                            return action, gain, raise.promise(snap, bound)
                        end
                        local walk, gain, promise = walked(false, false)
                        local sighted             = walked(true, false)
                        local beaten              = walked(false, true)
                        local toward              = walk ~= nil and walk.kind == ACTION.MOVE and walk.dest.range >= 1 and walk.dest.x ~= nil
                        return toward and gain ~= nil and gain > 0 and sighted == nil and beaten == nil,
                            string.format("promise=%s walk=%s gain=%s sighted=%s beaten=%s",
                                tostring(promise and (promise.eta or (promise.refused and "refused"))),
                                tostring(walk and walk.kind), tostring(gain), tostring(sighted ~= nil),
                                tostring(beaten ~= nil))
                    end),
                    case("a 진선 with a crewmate dying weighs the raise of its fallen 검성 among its urgent answers and takes the greater", function()
                        local support = require("brain.trees.support")
                        local raise   = require("brain.policies.raise")
                        local aid     = require("brain.tasks.aid")
                        battle.forget()
                        party.forget()
                        local snap, bound                             = state("poet4")
                        local mate                                    = state("warrior4")
                        local rogue                                   = state("rogue99")
                        local x, y                                    = open_ground(bound, 1576)
                        snap.world.map, snap.world.x, snap.world.y    = 1576, x, y
                        mate.world.map, mate.world.x, mate.world.y    = 1576, x + 3, y
                        rogue.world.map, rogue.world.x, rogue.world.y = 1576, x, y + 2
                        rogue.self.hp                                 = math.floor(rogue.self.max_hp * 0.05)
                        local fallen                                  = party.profile(mate, bound, nil)
                        fallen.self.ghost, fallen.self.hp             = true, 0
                        fallen.fallen                                 = { map = 1576, at = snap.now - 1000 }
                        snap.party                                    = { fallen, party.profile(rogue, bound, nil) }
                        snap.group, snap.leader                       = { mate.self.name, rogue.self.name, snap.self
                            .name }, mate.self.name
                        bound.ally                                    = function(name)
                            if name == mate.self.name then
                                return { oid = 9100, x = x + 3, y = y, percent = 0 }
                            elseif name == rogue.self.name then
                                return { oid = 9101, x = x, y = y + 2, percent = 5 }
                            end
                            return nil
                        end
                        local mob                                     = mob_named("흉노전사", x, y + 3, 501)
                        mob.attack                                    = "AGGRESSIVE"
                        snap.world.mobs                               = { mob }
                        local urgent                                  = aid.urgent(snap, bound)
                        local heal                                    = urgent ~= nil and aid.worth("urgent")(snap, bound, urgent) or nil
                        local cast                                    = raise.cast(snap, bound)
                        local worth                                   = cast ~= nil and raise.raised(snap, bound, cast) or nil
                        local found                                   = require("brain.tree").run(support.urgent, snap,
                            bound)
                        local key                                     = found ~= nil and found.name or nil
                        local raised                                  = found ~= nil and found.action ~= nil and found.action.raise ~= nil
                        local want                                    = worth ~= nil and heal ~= nil and worth > heal
                        return urgent ~= nil and cast ~= nil and raised == want,
                            string.format("urgent=%s heal=%s raise=%s picked=%s raised=%s", tostring(urgent ~= nil),
                                tostring(heal),
                                tostring(worth), tostring(key), tostring(raised))
                    end),
                    case("a 진선 fallen with all its crew walks once from where it fell to the tile farthest from the mobs before it raises itself", function()
                        local raise = require("brain.policies.raise")
                        local function fallen(alive, moved)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("poet4")
                            snap.world.map, snap.world.x, snap.world.y = 1554, 24, 20
                            snap.world.occupied                        = {}
                            snap.self.ghost                            = true
                            snap.record.death                          = { map = 1554, x = moved and 25 or 24, y = 20, age = 1 }
                            local mate, seen                           = state("warrior4")
                            mate.world.map, mate.world.x, mate.world.y = 1554, 24, 21
                            local posted                               = party.profile(mate, seen, { task = "REVIVE" })
                            posted.self                                = setmetatable({ ghost = alive == false }, { __index = posted.self })
                            snap.party                                 = { posted }
                            snap.group                                 = { snap.self.name, mate.self.name }
                            for index, spot in ipairs({ { 24, 19 }, { 26, 20 } }) do
                                local mob  = mob_named("흉노평민", spot[1], spot[2], 500 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, mob)
                                table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                            end
                            local step = raise.withdraw(snap, bound)
                            local dest = step ~= nil and step.dest or nil
                            return dest ~= nil and math.min(math.abs(dest.x - 24) + math.abs(dest.y - 19), math.abs(dest.x - 26) + math.abs(dest.y - 20)) or -1
                        end
                        local far, held, stayed = fallen(false, false), fallen(true, false), fallen(false, true)
                        return far > 2 and held == -1 and stayed == -1, string.format("far=%d held=%d stayed=%d", far, held, stayed)
                    end),
                    case("a striker in the gap of its cast walks to the mob it cast at and swings at it once it stands beside it", function()
                        local function gap(x, y, swung)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("warrior63nogg")
                            snap.world.map, snap.world.x, snap.world.y = 1554, 24, 20
                            snap.world.occupied                        = {}
                            snap.buffs                                 = buffed(snap)
                            local mob                                  = mob_named("칼든해골", x, y, 501)
                            mob.attack                                 = "AGGRESSIVE"
                            table.insert(snap.world.mobs, mob)
                            table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                            snap.self.struck = 100
                            snap.self.casted = 50
                            snap.self.swung  = swung
                            snap.gap         = { span = 283, casting = true, task = "DEFEND", oid = 501 }
                            local found      = require("brain.tree").run(require("brain.trees.gap"), snap, bound)
                            return found ~= nil and found.action or {}
                        end
                        local walk, swing, held = gap(24, 13, 10000), gap(24, 19, 10000), gap(24, 19, 100)
                        return walk.kind == ACTION.MOVE and walk.dest.x == 24 and walk.dest.y == 13 and walk.dest.range == 1 and
                            swing.kind == ACTION.ATTACK and swing.maneuver.kind == MANEUVER.SWING and held.kind == nil,
                            string.format("walk=%s swing=%s held=%s", tostring(walk.kind), tostring(swing.kind), tostring(held.kind))
                    end),
                    case("a 진선 takes no tile beside its 검성 under blows and steps off the one it stands on", function()
                        local spacing = require("brain.policies.spacing")
                        local function beside(x, y, pressed)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("poet4")
                            snap.world.map, snap.world.x, snap.world.y = 1554, x, y
                            snap.world.occupied                        = {}
                            snap.buffs                                 = {}
                            local mate, seen                           = state("warrior4")
                            mate.world.map, mate.world.x, mate.world.y = 1554, 19, 18
                            mate.buffs                                 = buffed(mate)
                            snap.party                                 = { party.profile(mate, seen, { task = "DEFEND" }) }
                            snap.group                                 = { snap.self.name, mate.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(asked)
                                return asked == mate.self.name and { oid = 9001, x = 19, y = 18, percent = 40 } or nil
                            end
                            for index, spot in ipairs(pressed and { { 19, 17 }, { 20, 18 } } or {}) do
                                local mob  = mob_named("흉노평민", spot[1], spot[2], 500 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, mob)
                                table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                            end
                            snap.record.memory.ground = "흉노족4-"
                            snap.record.memory.commit = "흉노족4-"
                            local place = spacing.place(snap, bound, 2)
                            return place ~= nil and math.abs(place.x - 19) + math.abs(place.y - 18) or -1
                        end
                        local off, kept, idle = beside(19, 19, true), beside(19, 20, true), beside(19, 19, false)
                        return off > 2 and kept > 2 and idle == -1, string.format("off=%d kept=%d idle=%d", off, kept, idle)
                    end),
                    case("a 진선 whose 파력무참 is on steps to within its three tiles of its 검성 past a 흉노전사 it keeps off with none on", function()
                        local spacing = require("brain.policies.spacing")
                        local function gap(held)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("poet4")
                            snap.world.map, snap.world.x, snap.world.y = 1554, 23, 18
                            snap.world.occupied                        = {}
                            snap.buffs                                 = held and { "파력무참" } or {}
                            local mate, seen                           = state("warrior4")
                            mate.world.map, mate.world.x, mate.world.y = 1554, 19, 18
                            mate.buffs                                 = buffed(mate)
                            snap.party                                 = { party.profile(mate, seen, { task = "DEFEND" }) }
                            snap.group                                 = { snap.self.name, mate.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(asked)
                                return asked == mate.self.name and { oid = 9001, x = 19, y = 18, percent = 100 } or nil
                            end
                            local mob                                  = mob_named("흉노전사", 21, 18, 501)
                            mob.attack                                 = "AGGRESSIVE"
                            table.insert(snap.world.mobs, mob)
                            table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                            snap.record.memory.ground = "흉노족4-"
                            snap.record.memory.commit = "흉노족4-"
                            local place = spacing.place(snap, bound, 2)
                            return place ~= nil and math.max(math.abs(place.x - 19), math.abs(place.y - 18)) or 4
                        end
                        local on, off = gap(true), gap(false)
                        return on == 3 and off == 4, string.format("on=%d off=%d", on, off)
                    end),
                    case("a 검성 that fronts its crew plans its area cast for the floor and posts it: the mobs it can end first, then its crew's curses, then the aura it is cast in, then the cast, walking on for more only with no mob coming for it, none while a buff that raises it is cooling or was laid before the plan, or on a floor the crew is done with", function()
                        local sweep = require("brain.policies.sweep")
                        local near  = { { 3, -2 }, { -3, 2 }, { 4, 3 }, { -4, -3 }, { 0, 5 }, { 5, -1 }, { -2, -4 } }
                        local function planned(spots, tune)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("warrior4")
                            snap.world.map, snap.world.x, snap.world.y = 1554, 20, 20
                            snap.world.occupied                        = {}
                            snap.buffs                                 = {}
                            snap.group                                 = { snap.self.name }
                            for index, name in ipairs({ "poet4", "poet4b" }) do
                                local mate, seen                           = state(name)
                                mate.world.map, mate.world.x, mate.world.y = 1554, 19, 19 + index
                                mate.buffs                                 = {}
                                table.insert(snap.party, party.profile(mate, seen, { task = "AID" }))
                                table.insert(snap.group, mate.self.name)
                            end
                            snap.leader = snap.self.name
                            for index, spot in ipairs(spots) do
                                local mob  = mob_named("흉노평민", 20 + spot[1], 20 + spot[2], 500 + index)
                                mob.attack = "AGGRESSIVE"
                                mob.speed  = spot[3] or mob.speed
                                table.insert(snap.world.mobs, mob)
                            end
                            snap.record.memory.ground = "흉노족4-"
                            snap.record.memory.commit = "흉노족4-"
                            if tune ~= nil then
                                tune(snap)
                            end
                            local plan                                 = sweep.plan(snap, bound)
                            local post                                 = party.profile(snap, bound, nil)
                            local poet                                 = state("poet4")
                            poet.world.map, poet.world.x, poet.world.y = 1554, 19, 20
                            poet.party                                 = { post }
                            local read                                 = sweep.posted(poet)
                            return plan == nil and "none" or
                                string.format("%s/%s/%d/%d/%d/%s", plan.spell, plan.stage, #plan.caught, plan.more, #plan.buffs, plan.search ~= nil and "walk" or "stay"),
                                read ~= nil and read.spell or "none"
                        end
                        local function cursed(snap)
                            snap.record.memory.marks = {}
                            for _, mob in ipairs(snap.world.mobs) do
                                snap.record.memory.marks[tostring(mob.oid)] = { ["혼마술"] = snap.now }
                            end
                        end
                        local function calm(snap)
                            for _, mob in ipairs(snap.world.mobs) do
                                mob.attack = "RETALIATE"
                            end
                        end
                        local gather, read = planned(near, calm)
                        local chased       = planned(near)
                        local other        = planned(near, function(snap)
                            calm(snap)
                            snap.buff_left = { ["포효검황"] = 100000 }
                        end)
                        local curve        = planned({ { 1, 1 }, { -2, 0 }, { 0, -3 }, { 7, 0 }, { 0, 6 }, { 8, 7, 100000000 } }, function(snap)
                            calm(snap)
                            snap.buff_left = { ["포효검황"] = 100000 }
                        end)
                        local whole        = {}
                        for index = 0, 39 do
                            table.insert(whole, { index % 8 - 4, index // 8 + 2 })
                        end
                        local curse           = planned(whole)
                        local join            = planned(whole, cursed)
                        local cast            = planned(whole, function(snap)
                            cursed(snap)
                            snap.buffs                  = { "진백호령", "파력무참진" }
                            snap.buff_left              = { ["파력무참진"] = 2000 }
                            snap.record.memory.sweeping = "포효검황"
                        end)
                        local laid            = planned(whole, function(snap)
                            snap.buffs = { "진백호령" }
                        end)
                        local cooling, unread = planned(near, function(snap)
                            snap.buff_left = { ["포효검황"] = 100000, ["혈겁만파"] = 100000 }
                        end)
                        local fallen          = planned(near, function(snap)
                            snap.self.ghost = true
                        end)
                        local dry             = planned(near, function(snap)
                            snap.self.mp, snap.self.max_mp = 100, 100
                        end)
                        local empty           = planned({})
                        local short           = planned(whole, function(snap)
                            snap.buff_left = { ["진백호령"] = 30000 }
                        end)
                        return gather == "포효검황/gather/7/0/2/walk" and read == "포효검황" and chased == "포효검황/curse/7/0/2/stay" and other == "혈겁만파/gather/7/0/2/walk" and
                            curve == "혈겁만파/gather/3/2/2/walk" and
                            curse == "포효검황/curse/40/0/2/stay" and join == "포효검황/join/40/0/2/stay" and cast == "포효검황/cast/40/0/0/stay" and cooling == "none" and
                            unread == "none" and fallen == "none" and dry == "none" and empty == "none" and short == "none" and laid == "none",
                            string.format("gather=%s read=%s chased=%s other=%s curve=%s curse=%s join=%s cast=%s cooling=%s/%s fallen=%s dry=%s empty=%s short=%s laid=%s", gather,
                                read, chased, other, curve, curse,
                                join, cast, cooling, unread, fallen, dry, empty, short, laid)
                    end),
                    case("a 검성 with a plan for its area cast strikes the farthest mob that is not on it with 백열장, walks on for more while none comes for it and stands where it is once they do, lays 진백호령 once its pack is cursed and the aura is on it, casts with both on and the aura lasting past the cast's way to the server, and drops a plan whose curses and aura did not come in their time", function()
                        local sweeping = require("brain.tasks.sweep")
                        local function acted(spots, tune)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("warrior4")
                            snap.world.map, snap.world.x, snap.world.y = 1554, 20, 20
                            snap.world.occupied                        = {}
                            snap.buffs                                 = {}
                            snap.group                                 = { snap.self.name }
                            local mates                                = {}
                            for index, name in ipairs({ "poet4", "poet4b" }) do
                                local mate, seen                           = state(name)
                                mate.world.map, mate.world.x, mate.world.y = 1554, 19, 19 + index
                                mate.buffs                                 = {}
                                table.insert(snap.party, party.profile(mate, seen, { task = "AID" }))
                                table.insert(snap.group, mate.self.name)
                                mates[mate.self.name] = { oid = 9000 + index, x = mate.world.x, y = mate.world.y, percent = 100 }
                            end
                            snap.leader = snap.self.name
                            bound.ally  = function(asked)
                                return mates[asked]
                            end
                            for index, spot in ipairs(spots) do
                                local mob  = mob_named("흉노평민", 20 + spot[1], 20 + spot[2], 500 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, mob)
                                table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                            end
                            snap.record.memory.ground = "흉노족4-"
                            snap.record.memory.commit = "흉노족4-"
                            if tune ~= nil then
                                tune(snap)
                            end
                            local action = sweeping.step(snap, bound) or (sweeping.gathering(snap, bound) and sweeping.gather(snap, bound)) or {}
                            return string.format("%s/%s/%s/%s", tostring(action.kind), tostring(action.key or action.buff), tostring(action.oid), tostring(action.abandon == true))
                        end
                        local function cursed(snap)
                            snap.record.memory.marks = {}
                            for _, mob in ipairs(snap.world.mobs) do
                                snap.record.memory.marks[tostring(mob.oid)] = { ["혼마술"] = snap.now }
                            end
                        end
                        local near  = { { 3, -2 }, { -3, 2 }, { 4, 3 }, { -4, -3 }, { 0, 5 }, { 5, -1 }, { -2, -4 } }
                        local whole = {}
                        for index = 0, 39 do
                            table.insert(whole, { index % 8 - 4, index // 8 + 2 })
                        end
                        local function calm(snap)
                            for _, mob in ipairs(snap.world.mobs) do
                                mob.attack = "RETALIATE"
                            end
                        end
                        local tag     = acted(near, calm)
                        local roam    = acted(near, function(snap)
                            calm(snap)
                            snap.self.mp = 1100
                        end)
                        local held    = acted(near)
                        local buff    = acted(whole, function(snap)
                            cursed(snap)
                            snap.buffs                  = { "파력무참진" }
                            snap.buff_left              = { ["파력무참진"] = 2000 }
                            snap.record.memory.sweeping = "포효검황"
                        end)
                        local cast    = acted(whole, function(snap)
                            cursed(snap)
                            snap.buffs                  = { "진백호령", "파력무참진" }
                            snap.buff_left              = { ["파력무참진"] = 2000 }
                            snap.record.memory.sweeping = "포효검황"
                        end)
                        local lapsing = acted(whole, function(snap)
                            cursed(snap)
                            snap.buffs                  = { "진백호령", "파력무참진" }
                            snap.buff_left              = { ["파력무참진"] = 50 }
                            snap.pace.latency           = 100
                            snap.record.memory.sweeping = "포효검황"
                        end)
                        local lapsed  = acted(whole, function(snap)
                            snap.record.memory.sweep = snap.now - 60000
                        end)
                        local expect  = {
                            string.format("%s/백열장/503/false", tostring(ACTION.ATTACK)),
                            string.format("%s/nil/nil/false", tostring(ACTION.MOVE)),
                            string.format("%s/진백호령/nil/false", tostring(ACTION.CAST)),
                            string.format("%s/포효검황/nil/false", tostring(ACTION.CAST)),
                        }
                        return
                            tag == expect[1] and roam == expect[2] and held == string.format("%s/nil/nil/false", tostring(ACTION.HOLD)) and buff == expect[3] and cast == expect[4] and
                            lapsing:find("포효검황", 1, true) == nil and
                            lapsed:find("/true$") ~= nil,
                            string.format("tag=%s roam=%s held=%s buff=%s cast=%s lapsing=%s lapsed=%s", tag, roam, held, buff, cast, lapsing, lapsed)
                    end),
                    case("a 진인 keeps the 파력무참 its 검황's plan counts on while the mobs gather and are cursed, and lays it where it stands once they are", function()
                        local aid = require("brain.tasks.aid")
                        local function offered(stage, gap)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("poet3")
                            local mate                                 = state("warrior3")
                            local x, y                                 = snap.world.x, snap.world.y
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, x, y - gap
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].plan                         = {
                                name = "흉노족5",
                                rate = 30000,
                                floors = { { map = snap.world.map, targets = { "흉노전사" } } },
                            }
                            snap.party[1].sweep                        = stage ~= nil and
                                { spell = "포효검황", stage = stage, buffs = { "파력무참진" }, caught = { 599 }, more = 0, spot = { map = snap.world.map, x = x, y = y - gap } } or nil
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9001, x = x, y = y - gap, percent = 100 } or nil
                            end
                            table.insert(snap.world.mobs, mob_named("흉노전사", x, y - gap - 1, 599))
                            local found = aid.offer("aura")(snap, bound)
                            if found == nil then
                                return "none"
                            elseif found.kind == ACTION.MOVE then
                                return "walk"
                            end
                            return tostring(found.key)
                        end
                        local gather, curse, join, far = offered("gather", 1), offered("curse", 1), offered("join", 1), offered("join", 5)
                        return gather == "none" and curse == "none" and join == "파력무참" and far == "파력무참",
                            string.format("gather=%s curse=%s join=%s far=%s", gather, curse, join, far)
                    end),
                    case("a 검성 shut in while it gathers casts where the cast ends every mob beside it, the cursed 흉노 at once, and otherwise drops its plan for the fight", function()
                        local sweeping = require("brain.tasks.sweep")
                        local function shut(curse)
                            battle.forget()
                            party.forget()
                            decide.forget()
                            local snap, bound                          = state("warrior4")
                            snap.world.map, snap.world.x, snap.world.y = 1554, 20, 20
                            snap.world.occupied                        = {}
                            snap.buffs                                 = { "진백호령", "파력무참진" }
                            snap.group                                 = { snap.self.name }
                            for index, name in ipairs({ "poet4", "poet4b" }) do
                                local mate, seen                           = state(name)
                                mate.world.map, mate.world.x, mate.world.y = 1554, 19, 19 + index
                                mate.buffs                                 = {}
                                table.insert(snap.party, party.profile(mate, seen, { task = "AID" }))
                                table.insert(snap.group, mate.self.name)
                            end
                            snap.leader = snap.self.name
                            for index, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                                local mob  = mob_named("흉노평민", 20 + side[1], 20 + side[2], 500 + index)
                                mob.attack = "AGGRESSIVE"
                                table.insert(snap.world.mobs, mob)
                                table.insert(snap.world.occupied, { x = mob.x, y = mob.y })
                            end
                            snap.record.memory.ground   = "흉노족4-"
                            snap.record.memory.commit   = "흉노족4-"
                            snap.record.memory.marks    = {}
                            snap.record.memory.sweeping = "포효검황"
                            for _, mob in ipairs(curse and snap.world.mobs or {}) do
                                snap.record.memory.marks[tostring(mob.oid)] = { ["혼마술"] = snap.now }
                            end
                            local action = sweeping.step(snap, bound) or {}
                            return string.format("%s/%s/%s", tostring(action.kind), tostring(action.key or action.buff), tostring(action.abandon == true))
                        end
                        local weak, strong = shut(true), shut(false)
                        return weak == string.format("%s/포효검황/false", tostring(ACTION.CAST)) and strong:find("/true$") ~= nil, string.format("weak=%s strong=%s", weak, strong)
                    end),

                    case("a bot takes no place a crewmate is walking to", function()
                        local spacing = require("brain.policies.spacing")
                        local function placed(going)
                            local snap, bound                          = apart_floors("poet65", "warrior63")
                            local mate                                 = snap.party[1]
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                            mate.going                                 = going
                            snap.world.mobs                            = {
                                mob_named("칼든해골", snap.world.x - 1, snap.world.y, 501) }
                            return spacing.place(snap, bound, 1), snap.world.map
                        end
                        local first, map = placed(nil)
                        if first == nil then
                            return false, "premise: no place without the crewmate's walk"
                        end
                        local second = placed({ map = map, x = first.x, y = first.y })
                        return second == nil or second.x ~= first.x or second.y ~= first.y,
                            string.format("first=%s,%s second=%s", first.x, first.y,
                                second ~= nil and (second.x .. "," .. second.y) or "stay")
                    end),
                    case("within its crew's reach a poet steps off the mob on it though the step is a tile farther", function()
                        local spacing                              = require("brain.policies.spacing")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                        local skeleton                             = mob_named("칼든해골", snap.world.x - 1, snap.world.y,
                            501)
                        snap.world.mobs                            = { skeleton }
                        local place                                = spacing.place(snap, bound, 1)
                        local off                                  = place ~= nil and math.abs(place.x - skeleton.x) + math.abs(place.y - skeleton.y) > 1
                        local farther                              = place ~= nil and math.abs(place.x - mate.world.x) + math.abs(place.y - mate.world.y) > 1
                        return off and farther and place.spared > 0 and place.closer < 0,
                            string.format("place=%s spared=%s closer=%s", place and (place.x .. "," .. place.y) or "stay",
                                tostring(place and place.spared), tostring(place and place.closer))
                    end),
                    case("a poet whose warrior holds its wards casts them on itself under a skeleton", function()
                        local aid                                  = require("brain.tasks.aid")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                        mate.buffs                                 = { "무장", "보호" }
                        local kept                                 = {}
                        for _, name in ipairs(snap.buffs) do
                            if name ~= "무장" and name ~= "보호" then
                                table.insert(kept, name)
                            end
                        end
                        snap.buffs      = kept
                        snap.world.mobs = { mob_named("칼든해골", snap.world.x - 1, snap.world.y, 501) }
                        local action    = aid.offer("ward")(snap, bound)
                        return action ~= nil and action.kind == ACTION.CAST and action.oid == nil and (action.key == "보호" or action.key == "무장") and action.ward ~= nil,
                            string.format("kind=%s key=%s oid=%s ward=%s", tostring(action and action.kind),
                                tostring(action and action.key), tostring(action and action.oid),
                                tostring(action and action.ward))
                    end),
                    case("within its crew's reach a poet's step off the mob on it is worth the blows it spares", function()
                        local spacing                              = require("brain.policies.spacing")
                        local gather                               = require("brain.tasks.gather")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                        snap.world.mobs                            = { mob_named("칼든해골", snap.world.x - 1,
                            snap.world.y, 501) }
                        local place                                = spacing.place(snap, bound, 1)
                        local worth                                = gather.close_worth(snap, bound)
                        return place ~= nil and place.spared > 0 and place.closer < 0 and worth ~= nil and worth > 0,
                            string.format("place=%s spared=%s closer=%s worth=%s",
                                place and (place.x .. "," .. place.y) or "stay", tostring(place and place.spared),
                                tostring(place and place.closer), tostring(worth))
                    end),
                    case("past its crew's reach a poet closes in before it steps off a mob", function()
                        local spacing                              = require("brain.policies.spacing")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        local reach                                = require("brain.policies.escort").reach()
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + reach + 3,
                            snap.world.y
                        local skeleton                             = mob_named("칼든해골", snap.world.x + 1, snap.world.y,
                            501)
                        snap.world.mobs                            = { skeleton }
                        local place                                = spacing.place(snap, bound, 1)
                        return place == nil or place.closer > 0,
                            string.format("place=%s spared=%s closer=%s", place and (place.x .. "," .. place.y) or "stay",
                                tostring(place and place.spared), tostring(place and place.closer))
                    end),
                    case("with its crew on another floor a poet takes no step off the mob on it", function()
                        local spacing     = require("brain.policies.spacing")
                        local snap, bound = apart_floors("poet65", "warrior63")
                        local skeleton    = mob_named("칼든해골", snap.world.x - 1, snap.world.y, 501)
                        snap.world.mobs   = { skeleton }
                        local place       = spacing.place(snap, bound, 1)
                        return place == nil, string.format("place=%s", place and (place.x .. "," .. place.y) or "stay")
                    end),
                    case("stairs four tiles off behind a wall are walked to before the crew crosses", function()
                        local snap, bound                                      = recorded("stairs_behind_wall")
                        snap.buffs                                             = buffed(snap)
                        snap.world.map, snap.world.x, snap.world.y             = 93, 3, 9
                        snap.world.mobs, snap.world.occupied, snap.world.items = {}, {}, {}
                        snap.record.memory.leg                                 = nil
                        snap.record.memory.battle                              = nil
                        snap.record.memory.blocked                             = nil
                        for index, member in ipairs(snap.party) do
                            member.world                                = { map = 93, x = 3, y = 9 + index }
                            member.heading, member.going, member.battle = nil, nil, nil
                        end
                        local exit     = bound.route({ 94 }).path[1]
                        local straight = math.abs(exit.x - snap.world.x) + math.abs(exit.y - snap.world.y)
                        local walk     = bound.steps(snap.world.map, snap.world.x, snap.world.y,
                            { { x = exit.x, y = exit.y, range = 0 } })[1]
                        data.trace     = true
                        local result   = decide.choose(snap, bound, nil, nil)
                        local rows     = decide.offers[snap.self.name] or {}
                        data.trace     = false
                        local path     = rows[1] ~= nil and rows[1].path or ""
                        local dest     = result ~= nil and result.dest or {}
                        return straight <= data.adjacent and walk > data.adjacent and string.find(path, "next_floor", 1, true) ~= nil and dest.maps == nil and dest.x == exit.x and
                            dest.y == exit.y,
                            string.format("exit=%s,%s straight=%s walk=%s dest=%s,%s maps=%s steps=%s path=%s",
                                tostring(exit.x),
                                tostring(exit.y), tostring(straight), tostring(walk), tostring(dest.x), tostring(dest.y),
                                tostring(dest.maps and dest.maps[1]), tostring(dest.steps), path)
                    end),
                    case("an entrance four tiles off behind a wall is walked to before the member waits at it", function()
                        local snap, bound = recorded("member_waits_behind_door")
                        local door        = bound.route({ party.plan(snap, bound).floors[1].map }).path[1]
                        local straight    = math.abs(door.x - snap.world.x) + math.abs(door.y - snap.world.y)
                        local walk        = bound.steps(snap.world.map, snap.world.x, snap.world.y,
                            { { x = door.x, y = door.y, range = 0 } })[1]
                        data.trace        = true
                        local result      = decide.choose(snap, bound, nil, nil)
                        local rows        = decide.offers[snap.self.name] or {}
                        data.trace        = false
                        local path        = rows[1] ~= nil and rows[1].path or ""
                        local dest        = result ~= nil and result.dest or {}
                        return
                            straight <= data.adjacent and walk > data.adjacent and string.find(path, "follow_entry", 1, true) ~= nil and result.kind == ACTION.MOVE and
                            dest.x == door.x and dest.y == door.y,
                            string.format("door=%s,%s straight=%s walk=%s kind=%s dest=%s,%s steps=%s path=%s",
                                tostring(door.x), tostring(door.y), tostring(straight), tostring(walk),
                                tostring(result and result.kind), tostring(dest.x), tostring(dest.y),
                                tostring(dest.steps),
                                path)
                    end),
                    case("a step off the mobs is not taken through a crewmate's tile", function()
                        local spacing     = require("brain.policies.spacing")
                        local snap, bound = recorded("poet_steps_through_crewmate")
                        local mate        = snap.party[1].world
                        local place       = spacing.place(snap, bound, 2)
                        local routes      = place ~= nil and select(2, bound.steps(snap.world.map, snap.world.x, snap.world.y,
                            { { x = place.x, y = place.y, range = 0 } }, true)) or {}
                        local way         = {}
                        local through     = false
                        for _, at in ipairs(routes[1] or {}) do
                            table.insert(way, at.x .. "," .. at.y)
                            through = through or (at.x == mate.x and at.y == mate.y)
                        end
                        return through == false, string.format("place=%s mate=%s,%s way=%s",
                            place and (place.x .. "," .. place.y) or "stay", tostring(mate.x), tostring(mate.y),
                            table.concat(way, ">"))
                    end),
                    case("making way I do not take the tile my crewmate walks to", function()
                        local snap, bound = recorded("striker_takes_goal_tile")
                        local going       = snap.party[1].going or {}
                        local pick        = decide.choose(snap, bound, nil, nil)
                        local dest        = pick ~= nil and pick.kind == ACTION.MOVE and pick.dest or {}
                        return going.x ~= nil and (dest.x ~= going.x or dest.y ~= going.y),
                            string.format("going=%s,%s dest=%s,%s", tostring(going.x), tostring(going.y),
                                tostring(dest.x), tostring(dest.y))
                    end),
                    case("the tile a crewmate's walk stopped at is no place of mine", function()
                        local spacing = require("brain.policies.spacing")
                        local function pick(stopped)
                            local snap, bound                          = apart_floors("poet65", "warrior63")
                            local mate                                 = snap.party[1]
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                            mate.blocker                               = stopped
                            snap.world.mobs                            = { mob_named("칼든해골", snap.world.x - 1,
                                snap.world.y, 501) }
                            return spacing.place(snap, bound, 1)
                        end
                        local free = pick(nil)
                        local kept = free ~= nil and pick({ x = free.x, y = free.y }) or nil
                        return free ~= nil and (kept == nil or kept.x ~= free.x or kept.y ~= free.y),
                            string.format("free=%s kept=%s", free and (free.x .. "," .. free.y) or "stay",
                                kept and (kept.x .. "," .. kept.y) or "stay")
                    end),
                    case("a poet does not step onto its rogue's only way out of a dead end", function()
                        local spacing                              = require("brain.policies.spacing")
                        local snap, bound                          = apart_floors("poet65", "rogue50")
                        local mate                                 = snap.party[1]
                        snap.world.map, snap.world.x, snap.world.y = 91, 28, 23
                        mate.world.map, mate.world.x, mate.world.y = 91, 29, 20
                        snap.world.mobs                            = {}
                        local place                                = spacing.place(snap, bound, 1)
                        local shut                                 = bound.detour(91, mate.world, snap.world,
                            { x = 29, y = 23 })
                        return shut == math.huge and (place == nil or place.x ~= 29 or place.y ~= 23),
                            string.format("place=%s shut=%s", place and (place.x .. "," .. place.y) or "stay",
                                tostring(shut))
                    end),
                    case("a walk stopped at a crewmate keeps its goal in my profile", function()
                        local snap, bound               = apart_floors("warrior63", "poet65")
                        local x, y                      = snap.world.x, snap.world.y
                        snap.record.memory.spot         = { map = snap.world.map, x = x, y = y, at = snap.now - 1000 }
                        snap.record.memory.blocked      = {
                            at = snap.now - 500,
                            since = snap.now - 500,
                            map = snap.world.map,
                            detail = "CHARACTER",
                            by = { x = x, y = y + 1 },
                            dest = { map = snap.world.map, x = x, y = y + 6, range = 1 }
                        }
                        local posted                    = party.profile(snap, bound,
                            { task = "FIELD", kind = ACTION.HOLD })
                        local going                     = posted.going or {}
                        snap.record.memory.blocked.dest = { map = snap.world.map, x = x, y = y + 1, range = 0 }
                        local at_goal                   = party.profile(snap, bound,
                            { task = "FIELD", kind = ACTION.HOLD })
                        return posted.blocker ~= nil and going.x == x and going.y == y + 6 and at_goal.blocker ~= nil and at_goal.going == nil,
                            string.format("blocker=%s going=%s,%s at_goal=%s", tostring(posted.blocker ~= nil),
                                tostring(going.x), tostring(going.y), tostring(at_goal.going ~= nil))
                    end),
                    case("a low warrior whose spell outdoes one swing still fights from a mob's side, and casters do not", function()
                        local score = require("brain.policies.score")
                        local seen  = {}
                        for _, name in ipairs({ "warrior10", "warrior63", "rogue50", "mage60", "poet65" }) do
                            local snap, bound = state(name)
                            local blow        = score.capability(snap, bound).blow
                            seen[name]        = score.melee(snap, bound)
                            seen[name .. "!"] = string.format("%s:%.0f/%.0f", tostring(seen[name]), blow.adjacent,
                                blow.ranged)
                        end
                        return seen.warrior10 and seen.warrior63 and seen.rogue50 and seen.mage60 == false and seen.poet65 == false,
                            table.concat({ seen["warrior10!"], seen["warrior63!"], seen["rogue50!"], seen["mage60!"], seen
                                    ["poet65!"] },
                                " ")
                    end),
                    case("a mob comes for the crewmate that hurt it most, else for the nearest", function()
                        local function chased(dealt)
                            local snap, _                              = apart_floors("poet65", "warrior63")
                            local mate                                 = snap.party[1]
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 3, snap.world.y
                            mate.dealt                                 = dealt
                            local skeleton                             = mob_named("칼든해골", snap.world.x - 1, snap.world
                                .y, 501)
                            snap.world.mobs                            = { skeleton }
                            local found                                = party.chaser(snap, skeleton, snap.world)
                            return found ~= nil and (found.name == snap.self.name and "me" or found.name == mate.self.name and "mate") or "none"
                        end
                        local near = chased(nil)
                        local hurt = chased({ ["501"] = { damage = 500, at = 1000, since = 0 } })
                        return near == "me" and hurt == "mate", string.format("near=%s hurt=%s", near, hurt)
                    end),
                    case("a healer between two crewmates stays between them and one off to a side walks in", function()
                        local spacing = require("brain.policies.spacing")
                        local function placed(x, y)
                            local snap, bound                                                     = apart_floors("poet65", "warrior63")
                            local rogue                                                           = state("rogue50")
                            rogue.world.map                                                       = snap.world.map
                            snap.party[1].world.map, snap.party[1].world.x, snap.party[1].world.y = snap.world.map, 4, 10
                            rogue.world.x, rogue.world.y                                          = 16, 10
                            table.insert(snap.party, party.profile(rogue, bound, nil))
                            table.insert(snap.group, rogue.self.name)
                            snap.world.x, snap.world.y = x, y
                            return spacing.place(snap, bound, 2)
                        end
                        local middle = placed(10, 9)
                        local side   = placed(22, 10)
                        return (middle == nil or math.abs(middle.x - 10) <= 1) and side ~= nil and side.x < 22,
                            string.format("middle=%s side=%s", middle and (middle.x .. "," .. middle.y) or "stay",
                                side and (side.x .. "," .. side.y) or "stay")
                    end),
                    case("a healer closing in never steps on a warp tile", function()
                        local spacing = require("brain.policies.spacing")
                        local function placed(query)
                            local snap, bound                                                     = apart_floors("poet65", "warrior63")
                            local rogue                                                           = state("rogue50")
                            rogue.world.map                                                       = snap.world.map
                            snap.party[1].world.map, snap.party[1].world.x, snap.party[1].world.y = snap.world.map, 4, 10
                            rogue.world.x, rogue.world.y                                          = 16, 10
                            table.insert(snap.party, party.profile(rogue, bound, nil))
                            table.insert(snap.group, rogue.self.name)
                            snap.world.x, snap.world.y = 22, 10
                            return spacing.place(snap, query ~= nil and setmetatable(query, { __index = bound }) or bound,
                                2)
                        end
                        local free   = placed(nil)
                        local warped = free ~= nil and placed({
                            warp = function(_, x, y)
                                return x == free.x and y == free.y
                            end,
                        }) or nil
                        return free ~= nil and (warped == nil or warped.x ~= free.x or warped.y ~= free.y),
                            string.format("free=%s warped=%s", free and (free.x .. "," .. free.y) or "stay",
                                warped and (warped.x .. "," .. warped.y) or "stay")
                    end),
                    case("the vanguard's walk toward a crewmate at the edge of walking reach is not shortened", function()
                        local escort                               = require("brain.policies.escort")
                        local snap, bound                          = apart_floors("warrior63", "poet65")
                        local mate                                 = snap.party[1]
                        snap.world.map, snap.world.x, snap.world.y = 421, 18, 6
                        snap.record.memory.commit                  = "국내해골굴"
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, 14, 9
                        mate.task                                  = "FIELD"
                        local plan                                 = party.plan(snap, bound)
                        local name                                 = nil
                        for _, floor in ipairs(plan.floors) do
                            if floor.map == snap.world.map then
                                name = floor.targets[1]
                            end
                        end
                        snap.world.mobs = { mob_named(name, 15, 8, 777) }
                        local walk      = bound.steps(snap.world.map, 14, 9, { { x = 18, y = 6, range = 0 } })[1]
                        local pick      = decide.choose(snap, bound, nil, nil)
                        local dest      = pick ~= nil and pick.dest or {}
                        return walk == escort.reach() and pick ~= nil and pick.kind == ACTION.MOVE and dest.x == 15 and dest.y == 8 and (dest.steps or 0) == 0,
                            string.format("walk=%s kind=%s task=%s dest=%s,%s steps=%s", tostring(walk),
                                tostring(pick and pick.kind), tostring(pick and pick.task), tostring(dest.x),
                                tostring(dest.y), tostring(dest.steps))
                    end),
                    case("a poet on a pile picks it up before it closes on its vanguard that walked off", function()
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        snap.world.map, snap.world.x, snap.world.y = 421, 18, 6
                        snap.record.memory.commit                  = "국내해골굴"
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, 14, 9
                        mate.task                                  = "FIELD"
                        snap.world.mobs                            = {}
                        snap.world.items                           = { { oid = 951, x = 18, y = 6, names = { "여우모피" } } }
                        local close                                = require("brain.tasks.gather").gather(snap, bound)
                        local pick                                 = decide.choose(snap, bound, nil, nil)
                        return close ~= nil and pick ~= nil and pick.kind == ACTION.PICK,
                            string.format("close=%s pick=%s/%s", tostring(close and close.kind),
                                tostring(pick and pick.task),
                                tostring(pick and pick.kind))
                    end),
                    case("a vanguard under blows with the crew meeting on it fights instead of standing", function()
                        local snap, bound = apart_floors("warrior63", "poet65")
                        surround(snap, "칼든해골", 1)
                        snap.self.struck = 0
                        local pick       = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.kind ~= ACTION.HOLD,
                            string.format("task=%s kind=%s", tostring(pick and pick.task), tostring(pick and pick.kind))
                    end),
                    case("a member that crossed first waits for the vanguard coming to its floor", function()
                        local together = require("brain.trees.together")
                        local function rally(heading)
                            local snap, bound     = apart_floors("poet65", "warrior63")
                            snap.party[1].task    = "FIELD"
                            snap.party[1].heading = heading and { snap.world.map } or nil
                            return together.to_rally(snap, bound)
                        end
                        local away   = rally(false)
                        local coming = rally(true)
                        return away ~= nil and away.kind == ACTION.MOVE and coming ~= nil and coming.kind == ACTION.HOLD,
                            string.format("away=%s coming=%s", tostring(away and away.kind),
                                tostring(coming and coming.kind))
                    end),
                    case("with no tile aside a member makes way one step ahead toward the crewmate's goal", function()
                        local together                             = require("brain.trees.together")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                        mate.task, mate.going                      = "FIELD",
                            { map = snap.world.map, x = snap.world.x - 6, y = snap.world.y }
                        local row                                  = snap.world.y
                        local corridor                             = setmetatable({
                            floor = function(_, _, y)
                                return y == row
                            end,
                            steps = function(_, x, y, goals)
                                local found = {}
                                for index, goal in ipairs(goals) do
                                    found[index] = goal.y == y and math.abs(goal.x - x) or false
                                end
                                return found
                            end,
                            detour = function(_, from, to, avoided)
                                local between = (avoided.x - from.x) * (avoided.x - to.x) <= 0
                                return avoided.y == row and between and math.huge or 0
                            end,
                        }, { __index = bound })
                        local found                                = require("brain.tree").run(together.make_way, snap,
                            corridor)
                        local dest                                 = found ~= nil and found.action ~= nil and found.action.dest or {}
                        return dest.x == snap.world.x - 1 and dest.y == snap.world.y and dest.steps == 1,
                            string.format("dest=%s,%s steps=%s", tostring(dest.x), tostring(dest.y), tostring(dest.steps))
                    end),
                    case("a member steps no step ahead of a crewmate walking at a mob, though the mob has left the tile", function()
                        local together                             = require("brain.trees.together")
                        local snap, bound                          = apart_floors("poet65", "warrior63")
                        local mate                                 = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                        mate.task, mate.going                      = "FIELD",
                            { map = snap.world.map, x = snap.world.x - 6, y = snap.world.y, mob = 77 }
                        local row                                  = snap.world.y
                        local corridor                             = setmetatable({
                            floor = function(_, _, y)
                                return y == row
                            end,
                            steps = function(_, x, y, goals)
                                local found = {}
                                for index, goal in ipairs(goals) do
                                    found[index] = goal.y == y and math.abs(goal.x - x) or false
                                end
                                return found
                            end,
                            detour = function(_, from, to, avoided)
                                local between = (avoided.x - from.x) * (avoided.x - to.x) <= 0
                                return avoided.y == row and between and math.huge or 0
                            end,
                        }, { __index = bound })
                        local found                                = require("brain.tree").run(together.make_way, snap,
                            corridor)
                        local dest                                 = found ~= nil and found.action ~= nil and found.action.dest or nil
                        return dest == nil,
                            string.format("dest=%s,%s", tostring(dest and dest.x), tostring(dest and dest.y))
                    end),
                    case("a member four tiles from the rally but a long walk round a wall walks to it", function()
                        local together                             = require("brain.trees.together")
                        local snap, bound                          = state("rogue50")
                        local lead                                 = state("warrior63")
                        snap.world.map, snap.world.x, snap.world.y = 92, 22, 14
                        lead.world.map, lead.world.x, lead.world.y = 92, 21, 17
                        snap.group                                 = { lead.self.name, snap.self.name }
                        snap.leader                                = lead.self.name
                        snap.party                                 = { party.profile(lead, bound, nil) }
                        snap.party[1].rally                        = { name = lead.self.name, map = 92, x = 21, y = 17 }
                        local found                                = together.to_rally(snap, bound)
                        local dest                                 = found ~= nil and found.dest or {}
                        return found ~= nil and found.kind == ACTION.MOVE and dest.range == 1,
                            string.format("kind=%s range=%s", tostring(found and found.kind), tostring(dest.range))
                    end),
                    case("a member on the way to the stairs makes way for a crewmate walking to the next map", function()
                        local together = require("brain.trees.together")
                        local function made(goal)
                            local snap, bound                          = state("poet94")
                            local mate                                 = state("warrior93")
                            snap.world.map, snap.world.x, snap.world.y = 22, 31, 29
                            mate.world.map, mate.world.x, mate.world.y = 22, 31, 28
                            mate.record.memory.spot                    = { map = 22, at = mate.now - 1000 }
                            mate.record.memory.blocked                 = {
                                detail = "CHARACTER",
                                at = mate.now,
                                since = mate.now,
                                map = 22,
                                dest = { maps = { 2376 } },
                                by = { x = 31, y = 29 },
                                goal = goal,
                            }
                            mate.group                                 = { mate.self.name, snap.self.name }
                            snap.group                                 = mate.group
                            snap.leader                                = mate.self.name
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            local found                                = require("brain.tree").run(together.make_way,
                                snap, bound)
                            return found ~= nil and found.action ~= nil and found.action.dest or {}
                        end
                        local told  = made({ map = 22, x = 31, y = 30 })
                        local blind = made(nil)
                        local onto  = told.x ~= nil and told.y == 30 and (told.x == 30 or told.x == 31)
                        return told.x ~= nil and onto == false and blind.x == nil,
                            string.format("told=%s,%s blind=%s,%s", tostring(told.x), tostring(told.y),
                                tostring(blind.x), tostring(blind.y))
                    end),
                    case("a member making way does not step onto the tile a mob stands on", function()
                        local together = require("brain.trees.together")
                        local function aside(mobbed)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 964, 3, 1
                            mate.world.map, mate.world.x, mate.world.y = 964, 2, 1
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.party[1].going                        = { map = 964, x = 8, y = 5 }
                            snap.world.mobs                            = mobbed ~= nil and { mob_named("해골", mobbed.x, mobbed.y, 771) } or {}
                            local found                                = require("brain.tree").run(together.make_way,
                                snap, bound)
                            return found ~= nil and found.action ~= nil and found.action.dest or {}
                        end
                        local free  = aside(nil)
                        local taken = aside(free.x ~= nil and { x = free.x, y = free.y } or nil)
                        return free.x ~= nil and (taken.x ~= free.x or taken.y ~= free.y),
                            string.format("free=%s,%s taken=%s,%s", tostring(free.x), tostring(free.y), tostring(taken.x),
                                tostring(taken.y))
                    end),
                    case("a member at the only way out of a dead end makes way ahead, not past the crewmate", function()
                        local together                             = require("brain.trees.together")
                        local snap, bound                          = state("poet65")
                        local mate                                 = state("warrior63")
                        snap.world.map, snap.world.x, snap.world.y = 964, 3, 1
                        mate.world.map, mate.world.x, mate.world.y = 964, 2, 1
                        snap.group                                 = { mate.self.name, snap.self.name }
                        snap.leader                                = mate.self.name
                        snap.party                                 = { party.profile(mate, bound, nil) }
                        snap.party[1].task                         = "FIELD"
                        snap.party[1].going                        = { map = 964, x = 8, y = 5 }
                        local found                                = require("brain.tree").run(together.make_way, snap,
                            bound)
                        local dest                                 = found ~= nil and found.action ~= nil and found.action.dest or {}
                        local ahead                                = (dest.x == 4 and dest.y == 1) or (dest.x == 3 and dest.y == 2)
                        return ahead and dest.steps == 1,
                            string.format("dest=%s,%s steps=%s", tostring(dest.x), tostring(dest.y), tostring(dest.steps))
                    end),
                    case("a member on open floor does not step aside for a crewmate that can walk round it", function()
                        local together                             = require("brain.trees.together")
                        local snap, bound                          = state("poet65")
                        local mate                                 = state("rogue50")
                        snap.world.map, snap.world.x, snap.world.y = 92, 17, 11
                        mate.world.map, mate.world.x, mate.world.y = 92, 16, 11
                        snap.group                                 = { mate.self.name, snap.self.name }
                        snap.leader                                = mate.self.name
                        snap.party                                 = { party.profile(mate, bound, nil) }
                        snap.party[1].task                         = "FIELD"
                        snap.party[1].going                        = { map = 92, x = 27, y = 19 }
                        local found                                = require("brain.tree").run(together.make_way, snap,
                            bound)
                        local dest                                 = found ~= nil and found.action ~= nil and found.action.dest or nil
                        return dest == nil,
                            string.format("dest=%s,%s", tostring(dest and dest.x), tostring(dest and dest.y))
                    end),
                    case("a member its crewmate's walk stopped at makes way though a walk round it looks short", function()
                        local together = require("brain.trees.together")
                        local going    = { map = 5246, x = 16, y = 8 }
                        local function made(stopped)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 5246, 21, 9
                            mate.world.map, mate.world.x, mate.world.y = 5246, 21, 8
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            mate.group, mate.leader                    = snap.group, snap.leader
                            mate.record.memory.spot                    = {
                                map = 5246,
                                x = 21,
                                y = 8,
                                at = mate.now - 2000
                            }
                            mate.record.memory.blocked                 = stopped and {
                                map = 5246,
                                at = mate.now,
                                since = mate.now,
                                detail = "CHARACTER",
                                dest = going,
                                by = { x = 21, y = 9 }
                            } or nil
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = "FIELD"
                            snap.party[1].going                        = going
                            local found                                = require("brain.tree").run(together.make_way,
                                snap, bound)
                            local dest                                 = found ~= nil and found.action ~= nil and found.action.dest or nil
                            return dest, dest ~= nil and bound.detour(5246, mate.world, going, dest) or nil,
                                bound.detour(5246, mate.world, going, snap.world)
                        end
                        local free               = made(false)
                        local dest, after, round = made(true)
                        return free == nil and dest ~= nil and round > 0 and after == 0,
                            string.format("free=%s dest=%s,%s round=%s after=%s", tostring(free ~= nil),
                                tostring(dest and dest.x), tostring(dest and dest.y), tostring(round), tostring(after))
                    end),
                    case("a member makes way for a crewmate whose walk stopped at it while that crewmate fights back", function()
                        local together = require("brain.trees.together")
                        local going    = { map = 5246, x = 16, y = 8 }
                        local function made(task)
                            local snap, bound                          = state("poet65")
                            local mate                                 = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y = 5246, 21, 9
                            mate.world.map, mate.world.x, mate.world.y = 5246, 21, 8
                            snap.group                                 = { mate.self.name, snap.self.name }
                            snap.leader                                = mate.self.name
                            mate.group, mate.leader                    = snap.group, snap.leader
                            mate.record.memory.spot                    = {
                                map = 5246,
                                x = 21,
                                y = 8,
                                at = mate.now - 2000
                            }
                            mate.record.memory.blocked                 = {
                                map = 5246,
                                at = mate.now,
                                since = mate.now,
                                detail = "CHARACTER",
                                dest = going,
                                by = { x = 21, y = 9 }
                            }
                            snap.party                                 = { party.profile(mate, bound, nil) }
                            snap.party[1].task                         = task
                            snap.party[1].going                        = going
                            local found                                = require("brain.tree").run(together.make_way,
                                snap, bound)
                            local dest                                 = found ~= nil and found.action ~= nil and found.action.dest or nil
                            return dest, dest ~= nil and bound.detour(5246, mate.world, going, dest) or nil,
                                bound.detour(5246, mate.world, going, snap.world)
                        end
                        local hunting         = made("FIELD")
                        local fighting, after = made("DEFEND")
                        local resting         = made("REST")
                        return hunting ~= nil and fighting ~= nil and after == 0 and resting == nil,
                            string.format("hunting=%s fighting=%s,%s after=%s resting=%s", tostring(hunting ~= nil),
                                tostring(fighting and fighting.x), tostring(fighting and fighting.y), tostring(after),
                                tostring(resting ~= nil))
                    end),
                    case("a member whose moves keep failing beside its crew is posted pinned", function()
                        local snap, bound                          = state("rogue50")
                        local lead                                 = state("warrior63")
                        lead.world.map, lead.world.x, lead.world.y = snap.world.map, snap.world.x + 2, snap.world.y
                        snap.group                                 = { lead.self.name, snap.self.name }
                        snap.leader                                = lead.self.name
                        snap.party                                 = { party.profile(lead, bound, nil) }
                        snap.record.memory.spot                    = {
                            map = snap.world.map,
                            x = snap.world.x,
                            y = snap.world.y,
                            at = snap.now - 5000
                        }
                        snap.record.memory.blocked                 = {
                            map = snap.world.map,
                            at = snap.now - 100,
                            since = snap.now - 100
                        }
                        local walking                              = party.profile(snap, bound,
                            { kind = ACTION.MOVE, task = "FIELD" })
                        local drinking                             = party.profile(snap, bound,
                            { kind = ACTION.ITEM or ACTION.HOLD, task = "REST" })
                        return walking.pinned == true and drinking.pinned == true,
                            string.format("walking=%s drinking=%s", tostring(walking.pinned), tostring(drinking.pinned))
                    end),
                    case("a crew inside meets a member that cannot move at the entrance outside", function()
                        local snap, bound                             = state("warrior63")
                        local poet                                    = state("poet65")
                        local rogue                                   = state("rogue50")
                        snap.world.map, snap.world.x, snap.world.y    = 91, 26, 25
                        poet.world.map, poet.world.x, poet.world.y    = 91, 27, 25
                        rogue.world.map, rogue.world.x, rogue.world.y = 14, 129, 43
                        snap.group                                    = { snap.self.name, poet.self.name, rogue.self
                            .name }
                        snap.leader                                   = snap.self.name
                        snap.party                                    = { party.profile(poet, bound, nil), party.profile(rogue, bound, nil) }
                        snap.party[1].task                            = "FIELD"
                        snap.party[2].task, snap.party[2].pinned      = "FIELD", true
                        local rally                                   = party.rally(snap, bound)
                        return rally ~= nil and rally.name == rogue.self.name,
                            string.format("rally=%s", tostring(rally and rally.name))
                    end),
                    case("a warrior keeps 건곤대나이's mana for it instead of casting 백열장, healed, alone or under 운기", function()
                        local value = require("brain.policies.value")
                        local function pick(grouped, surging)
                            local snap, bound = state("warrior63")
                            local mob         = mob_named("칼든해골", snap.world.x + 1, snap.world.y, 801)
                            snap.world.mobs   = { mob }
                            snap.self.hp      = snap.self.max_hp // 3
                            snap.self.mp      = snap.self.max_mp // 2
                            if surging then
                                local known = false
                                for _, learned in ipairs(snap.spells) do
                                    known = known or learned.name == "운기"
                                end
                                if known == false then
                                    table.insert(snap.spells, { name = "운기", slot = 99 })
                                end
                            end
                            if grouped then
                                local poet                                 = state("poet65")
                                poet.world.map, poet.world.x, poet.world.y = snap.world.map, snap.world.x - 1,
                                    snap.world.y
                                snap.group                                 = { snap.self.name, poet.self.name }
                                snap.leader                                = snap.self.name
                                snap.party                                 = { party.profile(poet, bound, nil) }
                            end
                            local choice = battle.choose(snap, bound, mob, true)
                            return choice and choice.key, value.held(snap, bound, mob)
                        end
                        local alone, kept    = pick(false)
                        local beside, held   = pick(true)
                        local surged, banked = pick(false, true)
                        return beside ~= "백열장" and held > 0 and alone ~= "백열장" and kept > 0 and surged ~= "백열장" and banked > 0,
                            string.format("alone=%s kept=%.1f beside=%s held=%.1f surged=%s banked=%.1f", tostring(alone),
                                kept, tostring(beside), held, tostring(surged), banked)
                    end),
                    case("a poet beside its warrior takes no prey it must walk to, only one beside it", function()
                        local function prey(gap)
                            local snap, bound                                   = state("poet65")
                            local warrior                                       = state("warrior63")
                            snap.world.map, snap.world.x, snap.world.y          = 420, 25, 26
                            warrior.world.map, warrior.world.x, warrior.world.y = 420, 24, 26
                            snap.world.mobs                                     = { mob_named("해골", 25 + gap, 26, 903) }
                            snap.world.mobs[1].applied                          = { ["혼마술"] = true }
                            snap.record.memory.marks                            = { ["903"] = { ["혼마술"] = snap.now } }
                            snap.party                                          = { party.profile(warrior, bound, nil) }
                            snap.group                                          = { warrior.self.name, snap.self.name }
                            snap.leader                                         = warrior.self.name
                            if party.vanguard_name(snap, bound) ~= warrior.self.name then
                                return false, "premise: the warrior is not the vanguard"
                            end
                            local found = require("brain.tasks.field").target(snap, bound, { "해골" })
                            return found ~= nil, found ~= nil and found.choice.key or nil
                        end
                        local far, far_key   = prey(4)
                        local near, near_key = prey(1)
                        return far == false and near == true,
                            string.format("far=%s/%s near=%s/%s", tostring(far), tostring(far_key), tostring(near),
                                tostring(near_key))
                    end),
                    case("a crewmate's peril counts the damage it has dealt its attackers, not the spells it could cast", function()
                        local function peril(dealt)
                            local snap, bound         = state("poet65")
                            local skeleton            = mob_named("해골", snap.world.x + 1, snap.world.y, 781)
                            snap.world.mobs           = { skeleton }
                            snap.self.struck          = 0
                            snap.record.memory.battle = { oid = 781, map = snap.world.map }
                            snap.record.memory.dealt  = dealt ~= nil and { ["781"] = { damage = dealt.damage, at = dealt.at, since = dealt.since, map = snap.world.map } } or nil
                            return party.peril(snap, bound)
                        end
                        local swung = peril({ damage = 330, at = 1000, since = 1000 - 3000 })
                        local none  = peril(nil)
                        return swung ~= nil and math.abs(swung.dps - 110) < 1e-6 and none ~= nil and none.dps == 0,
                            string.format("swung=%s none=%s", tostring(swung and swung.dps), tostring(none and none.dps))
                    end),
                    case("a walk round mobs standing in the way counts the way round, and the bare walk when none is left", function()
                        local snap, bound = state("poet65")
                        local map         = snap.world.map
                        local cx, cy      = open_ground(bound, map)
                        if cx == nil then
                            return false, "no open ground on map " .. tostring(map)
                        end
                        local goal                 = { { x = cx + 3, y = cy, range = 0 } }
                        snap.world.x, snap.world.y = cx, cy
                        snap.world.occupied        = {}
                        local bare                 = bound.steps(map, cx, cy, goal)[1]
                        snap.world.occupied        = { { x = cx + 1, y = cy - 1 }, { x = cx + 1, y = cy }, { x = cx + 1, y = cy + 1 },
                            { x = cx + 3, y = cy } }
                        local round                = bound.steps(map, cx, cy, goal)[1]
                        snap.world.occupied        = { { x = cx + 1, y = cy }, { x = cx - 1, y = cy }, { x = cx, y = cy - 1 },
                            { x = cx, y = cy + 1 } }
                        local sealed               = bound.steps(map, cx, cy, goal)[1]
                        return bare == 3 and type(round) == "number" and round > bare and sealed == bare,
                            string.format("map=%d at=%d,%d bare=%s round=%s sealed=%s", map, cx, cy, tostring(bare),
                                tostring(round), tostring(sealed))
                    end),
                    case("a crewmate's walk to me does not go round the mobs I see about", function()
                        local escort      = require("brain.policies.escort")
                        local snap, bound = apart_floors("poet65", "warrior63")
                        local map         = snap.world.map
                        local cx, cy      = open_ground(bound, map)
                        if cx == nil then
                            return false, "no open ground on map " .. tostring(map)
                        end
                        local mate                                 = snap.party[1]
                        snap.world.x, snap.world.y                 = cx, cy
                        mate.world.map, mate.world.x, mate.world.y = map, cx + 3, cy
                        snap.world.occupied                        = { { x = cx + 2, y = cy - 1 }, { x = cx + 2, y = cy },
                            { x = cx + 2, y = cy + 1 } }
                        local member                               = party.members(snap)[1]
                        local theirs                               = escort.steps(snap, bound, member,
                            { { x = cx, y = cy } })[1]
                        local mine                                 = escort.steps(snap, bound, snap,
                            { { x = cx + 3, y = cy } })[1]
                        return theirs == 3 and type(mine) == "number" and mine > 3,
                            string.format("theirs=%s mine=%s", tostring(theirs), tostring(mine))
                    end),
                    case("a heal out of a fight is worth what it outweighs the strike at my prey it gives up", function()
                        local aid = require("brain.tasks.aid")
                        local function weighed(prey, strong)
                            local snap, bound = apart_floors("poet65", "warrior63")
                            local mate        = snap.party[1]
                            if strong == false then
                                local kept = {}
                                for _, learned in ipairs(mate.spells) do
                                    if learned.name ~= "건곤대나이" then
                                        table.insert(kept, learned)
                                    end
                                end
                                mate.spells = kept
                            end
                            without(snap, "혼마술")
                            local floor                                = party.plan(snap, bound).floors[1]
                            local names                                = floor.targets
                            snap.world.map                             = floor.map
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 1, snap.world.y
                            mate.self.hp                               = math.floor(mate.self.max_hp * 0.3)
                            bound.ally                                 = function(name)
                                return name == mate.self.name and { oid = 9001, percent = 30 } or nil
                            end
                            if prey then
                                snap.world.mobs = { mob_named(names[1], snap.world.x - 2, snap.world.y, 761) }
                            end
                            return aid.worth("heal")(snap, bound), aid.spared("heal")(snap, bound),
                                aid.forgone(snap, bound)
                        end
                        local heal, alone, none  = weighed(false, false)
                        local _, beside, forgone = weighed(true, false)
                        local _, fueled, held    = weighed(true, true)
                        return heal ~= nil and alone == heal and none == 0 and forgone > 0 and beside ~= nil and math.abs(beside - (heal - forgone)) < 1e-6 and held < forgone,
                            string.format("heal=%s alone=%s none=%s beside=%s forgone=%s fueled=%s held=%s",
                                tostring(heal),
                                tostring(alone), tostring(none), tostring(beside), tostring(forgone), tostring(fueled),
                                tostring(held))
                    end),
                    case("a mob beside me that a crewmate hurt most is no attacker of mine", function()
                        local function perilous(dealt)
                            local snap, bound                          = apart_floors("poet65", "warrior63")
                            local mate                                 = snap.party[1]
                            mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + 2, snap.world.y
                            mate.dealt                                 = dealt
                            snap.world.mobs                            = { mob_named("칼든해골", snap.world.x + 1,
                                snap.world.y, 781) }
                            snap.self.struck                           = 0
                            return party.peril(snap, bound)
                        end
                        local mine   = perilous(nil)
                        local theirs = perilous({ ["781"] = { damage = 900, at = 1000, since = 0 } })
                        return mine ~= nil and #mine.attackers == 1 and theirs == nil,
                            string.format("mine=%s theirs=%s", tostring(mine and #mine.attackers),
                                tostring(theirs and #theirs.attackers))
                    end),
                    case("a warrior's hp a poet heals costs the warrior's cast of its own heal as well as its mana", function()
                        local value       = require("brain.policies.value")
                        local recovery    = require("brain.policies.recovery")
                        local poet, bound = state("poet65")
                        local warrior     = state("warrior63")
                        without(warrior, "건곤대나이")
                        local worth = value.baseline(poet, bound)
                        local mana  = value.spend(poet, bound, nil)
                        local mend  = recovery.heal(warrior)
                        local alone = mend.mp / mend.hp * mana
                        local cast  = combat.cast(warrior) / 1000 * worth.value / mend.hp
                        local food  = value.food(warrior, bound, worth)
                        local price = value.vigor(warrior, bound, worth, mana)
                        return price > alone and math.abs(price - math.min(food, alone + cast)) < 1e-6,
                            string.format("price=%s mana_only=%s cast=%s food=%s", tostring(price), tostring(alone),
                                tostring(cast), tostring(food))
                    end),
                    case("a poet struck beside the warrior its heals feed keeps its mana from 화염주, and spends it alone", function()
                        local function pick(crewed)
                            local snap, bound         = state("poet65")
                            local mob                 = mob_named("칼든해골", snap.world.x + 1, snap.world.y, 811)
                            snap.world.mobs           = { mob }
                            snap.self.mp              = snap.self.max_mp
                            snap.record.memory.battle = {
                                oid = mob.oid, map = snap.world.map, applied = { ["혼마술"] = snap.now }
                            }
                            if crewed then
                                local warrior                                       = state("warrior63")
                                warrior.world.map, warrior.world.x, warrior.world.y = snap.world.map, snap.world.x - 1,
                                    snap.world.y
                                snap.group                                          = { snap.self.name, warrior.self
                                    .name }
                                snap.leader                                         = warrior.self.name
                                snap.party                                          = { party.profile(warrior, bound, nil) }
                            end
                            local choice = battle.choose(snap, bound, mob)
                            return choice and choice.key
                        end
                        local alone, beside = pick(false), pick(true)
                        return alone == "화염주" and beside ~= "화염주",
                            string.format("alone=%s beside=%s", tostring(alone), tostring(beside))
                    end),
                    case("a side swing splashes the mobs at my sides, as the server swings, not the ones round the mob", function()
                        local snap, bound = state("rogue50")
                        local x, y        = snap.world.x, snap.world.y
                        local front       = mob_named("불여우", x - 1, y, 901)
                        local side        = mob_named("불여우", x, y - 1, 902)
                        local round       = mob_named("불여우", x - 1, y - 1, 903)
                        snap.world.mobs   = { front, side, round }
                        snap.buffs        = { "측면공격" }
                        snap.spells       = {}
                        snap.self.hp      = snap.self.max_hp
                        local choice      = battle.choose(snap, bound, front)
                        local hit         = {}
                        for _, splash in ipairs(choice ~= nil and choice.key == "SWING" and choice.extra or {}) do
                            hit[splash.mob.oid] = true
                        end
                        return choice ~= nil and choice.key == "SWING" and hit[902] == true and hit[903] == nil,
                            string.format("key=%s side=%s round=%s", tostring(choice and choice.key), tostring(hit[902]),
                                tostring(hit[903]))
                    end),
                    case("a warrior losing to a crab at full mana swings rather than casting 백열장 that hits no harder", function()
                        local snap, bound = recorded("solo_crab_full_mana")
                        local crab        = nil
                        for _, mob in ipairs(snap.world.mobs) do
                            if mob.oid == 50 then
                                crab = mob
                            end
                        end
                        if crab == nil or snap.self.mp < snap.self.max_mp then
                            return false, "premise: no crab beside a full mana bar"
                        end
                        local choice = battle.choose(snap, bound, crab)
                        return choice ~= nil and choice.key ~= "백열장", tostring(choice and choice.key)
                    end),
                    case("a mob turns on whoever hurt it most, keeps its target on a tie and holds a lure", function()
                        local engine = require("sim.world.engine")
                        local open   = string.rep("\0", 20 * 20)
                        local world  = engine.new({ map = 1, grid = { width = 20, height = 20, blocked = open, collisions = open, spawns = {} }, seed = 1 })
                        local data   = nil
                        for _, mob in pairs(hunting.mobs) do
                            if mob.attack == "AGGRESSIVE" and data == nil then
                                data = mob
                            end
                        end
                        local mob                                         = world:spawn({ spawn = {}, data = data, alive = 0 }, 5, 5)
                        local poet                                        = { oid = 1, x = 5, y = 6, dead = false }
                        local warrior                                     = { oid = 2, x = 5, y = 9, dead = false }
                        world.characters[poet], world.characters[warrior] = true, true
                        mob.locked                                        = world:sighted(mob)
                        local nearest                                     = mob.locked
                        world:remember(mob, warrior, 280)
                        local drawn = mob.locked
                        world:remember(mob, poet, 100)
                        local kept = mob.locked
                        world:remember(mob, poet, 180)
                        local tied = mob.locked
                        world:provoke(mob, poet)
                        world:remember(mob, warrior, 1000)
                        local lured = mob.locked
                        world.now = 6000
                        world:remember(mob, warrior, 1)
                        local after = mob.locked
                        return nearest == poet and drawn == warrior and kept == warrior and tied == warrior and lured == poet and after == warrior,
                            string.format("nearest=%s drawn=%s kept=%s tied=%s lured=%s after=%s",
                                tostring(nearest and nearest.oid),
                                tostring(drawn and drawn.oid), tostring(kept and kept.oid), tostring(tied and tied.oid),
                                tostring(lured and lured.oid), tostring(after and after.oid))
                    end),
                    case("a bot tallies the damage it dealt each mob for blows that landed until the mob dies or it leaves the floor", function()
                        local blow   = { damage = 300 }
                        local dealt  = battle.tally(nil, 901, blow, "DONE", 1000, 5)
                        dealt        = battle.tally(dealt, 901, blow, "REFUSED", 1500, 5)
                        dealt        = battle.tally(dealt, 901, blow, "DONE", 100000, 5)
                        dealt        = battle.tally(dealt, 902, blow, "DONE", 100000, 5)
                        local kept   = dealt["901"] ~= nil and dealt["901"].damage or 0
                        local killed = battle.tally(dealt, 902, blow, "KILLED", 100500, 5)
                        local moved  = battle.tally(killed, 903, blow, "DONE", 101000, 6)
                        return kept == 600 and killed["902"] == nil and killed["901"] ~= nil and moved["901"] == nil and moved["903"] ~= nil,
                            string.format("kept=%s killed=%s moved=%s/%s", tostring(kept), tostring(killed["902"] ~= nil),
                                tostring(moved["901"] ~= nil), tostring(moved["903"] ~= nil))
                    end),
                    case("a leader keeps its floor while a crewmate there is walled in, not while it can walk", function()
                        local function pick(walled)
                            local first, seen                          = state("rogue50")
                            local team                                 = state("poet65")
                            first.party                                = { party.profile(team, seen, nil) }
                            first.group                                = { team.self.name, first.self.name }
                            first.leader                               = first.self.name
                            first.record.memory.commit                 = apart_grounds["rogue50+poet65"]
                            local plan                                 = party.plan(first, seen)
                            local ox, oy                               = open_ground(seen, plan.floors[1].map)
                            local snap, bound                          = state("rogue50")
                            local crew                                 = state("poet65")
                            snap.world.map, snap.world.x, snap.world.y = plan.floors[1].map, ox, oy
                            crew.world.map, crew.world.x, crew.world.y = snap.world.map, ox + 2, oy
                            crew.group                                 = { crew.self.name, snap.self.name }
                            local sides                                = walled and { { ox + 3, oy }, { ox + 1, oy }, { ox + 2, oy - 1 }, { ox + 2, oy + 1 } } or { { ox + 3, oy } }
                            local still                                = nil
                            for _, mob in pairs(hunting.mobs) do
                                if mob.attack == "RETALIATE" and (still == nil or mob.name < still.name) then
                                    still = mob
                                end
                            end
                            crew.world.mobs = {}
                            for index, side in ipairs(sides) do
                                table.insert(crew.world.mobs, mob_named(still.name, side[1], side[2], 900 + index))
                            end
                            snap.party                = { party.profile(crew, bound,
                                { task = "FIELD", kind = ACTION.HOLD }) }
                            snap.group                = { crew.self.name, snap.self.name }
                            snap.leader               = snap.self.name
                            snap.record.memory.commit = plan.name
                            snap.world.mobs           = {}
                            snap.buffs                = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            data.trace = true
                            decide.choose(snap, bound, nil, nil)
                            local rows = decide.offers[snap.self.name] or {}
                            data.trace = false
                            return rows[1] ~= nil and rows[1].path or "", snap.party[1].walled == true, #plan.floors
                        end
                        local free, open, floors = pick(false)
                        local held, shut         = pick(true)
                        local moved              = string.find(free, "next_floor", 1, true) ~= nil
                        local stayed             = string.find(held, "next_floor", 1, true) == nil
                        return floors > 1 and open == false and shut and moved and stayed,
                            string.format("floors=%d open=%s shut=%s free=%s held=%s", floors, tostring(open),
                                tostring(shut),
                                free, held)
                    end),
                    case("a hitter frees a crewmate walled in by mobs that are no prey, a poet does not spend a heal on it", function()
                        local function pick(me, mate)
                            local first, seen                          = state(me)
                            local team                                 = state(mate)
                            first.party                                = { party.profile(team, seen, nil) }
                            first.group                                = { team.self.name, first.self.name }
                            first.leader                               = first.self.name
                            first.record.memory.commit                 = apart_grounds[me .. "+" .. mate]
                            local plan                                 = party.plan(first, seen)
                            local ox, oy                               = open_ground(seen, plan.floors[1].map)
                            local snap, bound                          = state(me)
                            local crew                                 = state(mate)
                            snap.world.map, snap.world.x, snap.world.y = plan.floors[1].map, ox, oy
                            crew.world.map, crew.world.x, crew.world.y = snap.world.map, ox + 2, oy
                            crew.group                                 = { crew.self.name, snap.self.name }
                            local prey                                 = {}
                            for _, name in ipairs(plan.floors[1].targets or {}) do
                                prey[name] = true
                            end
                            local still = nil
                            for _, mob in pairs(hunting.mobs) do
                                if mob.attack == "RETALIATE" and prey[mob.name] == nil and (still == nil or mob.name < still.name) then
                                    still = mob
                                end
                            end
                            local walls = {}
                            for index, side in ipairs({ { ox + 3, oy }, { ox + 1, oy }, { ox + 2, oy - 1 }, { ox + 2, oy + 1 } }) do
                                table.insert(walls, mob_named(still.name, side[1], side[2], 900 + index))
                            end
                            crew.world.mobs           = walls
                            snap.party                = { party.profile(crew, bound,
                                { task = "FIELD", kind = ACTION.HOLD }) }
                            snap.group                = { crew.self.name, snap.self.name }
                            snap.leader               = snap.self.name
                            snap.record.memory.commit = plan.name
                            snap.world.mobs           = walls
                            snap.buffs                = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            data.trace = true
                            decide.choose(snap, bound, nil, nil)
                            local rows = decide.offers[snap.self.name] or {}
                            data.trace = false
                            local path = rows[1] ~= nil and rows[1].path or ""
                            return snap.party[1].walled == true and string.find(path, "free_member", 1, true) ~= nil,
                                path
                        end
                        local hitter, struck = pick("rogue50", "poet65")
                        local healer, healed = pick("poet65", "warrior63")
                        return hitter and healer == false,
                            string.format("hitter=%s healer=%s | %s | %s", tostring(hitter), tostring(healer), struck,
                                healed)
                    end),
                    case("a poet walled in beside its 건곤대나이 warrior keeps its mana for heals, alone it casts its way out", function()
                        local defend = require("brain.tasks.defend")
                        local function clear(grouped)
                            local snap, bound = state("poet65")
                            snap.world.mobs   = { mob_named("칼든해골", snap.world.x + 1, snap.world.y, 801) }
                            if grouped then
                                local warrior                                       = state("warrior63")
                                warrior.world.map, warrior.world.x, warrior.world.y = snap.world.map, snap.world.x - 1,
                                    snap.world.y
                                warrior.group                                       = { warrior.self.name, snap.self
                                    .name }
                                snap.group                                          = warrior.group
                                snap.leader                                         = warrior.self.name
                                snap.party                                          = { party.profile(warrior, bound, nil) }
                            end
                            return defend.clear_path(snap, bound)
                        end
                        local alone  = clear(false)
                        local crewed = clear(true)
                        return alone ~= nil and alone.key ~= "SWING" and (crewed == nil or crewed.key == "SWING"),
                            string.format("alone=%s crewed=%s", tostring(alone and alone.key),
                                tostring(crewed and crewed.key))
                    end),
                    case("a leader keeps its floor while a crewmate there cannot move, whatever the crewmate does", function()
                        local function pick(pinned)
                            local first, seen                          = state("rogue50")
                            local team                                 = state("poet65")
                            first.party                                = { party.profile(team, seen, nil) }
                            first.group                                = { team.self.name, first.self.name }
                            first.leader                               = first.self.name
                            first.record.memory.commit                 = apart_grounds["rogue50+poet65"]
                            local plan                                 = party.plan(first, seen)
                            local ox, oy                               = open_ground(seen, plan.floors[1].map)
                            local snap, bound                          = state("rogue50")
                            local crew                                 = state("poet65")
                            snap.world.map, snap.world.x, snap.world.y = plan.floors[1].map, ox, oy
                            crew.world.map, crew.world.x, crew.world.y = snap.world.map, ox + 1, oy
                            crew.world.mobs                            = {}
                            crew.group                                 = { crew.self.name, snap.self.name }
                            snap.party                                 = { party.profile(crew, bound,
                                { task = "FIELD", kind = ACTION.HOLD }) }
                            snap.party[1].pinned                       = pinned or nil
                            snap.group                                 = { crew.self.name, snap.self.name }
                            snap.leader                                = snap.self.name
                            snap.record.memory.commit                  = plan.name
                            snap.world.mobs                            = {}
                            snap.buffs                                 = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(snap.buffs, learned.name)
                                end
                            end
                            data.trace = true
                            decide.choose(snap, bound, nil, nil)
                            local rows = decide.offers[snap.self.name] or {}
                            data.trace = false
                            return rows[1] ~= nil and rows[1].path or "", #plan.floors
                        end
                        local free, floors = pick(false)
                        local held         = pick(true)
                        return floors > 1 and string.find(free, "next_floor", 1, true) ~= nil and string.find(held, "next_floor", 1, true) == nil,
                            string.format("floors=%d free=%s held=%s", floors, free, held)
                    end),
                    case("a leader at the entrance waits for a crewmate that cannot move instead of fetching it", function()
                        local snap, bound                          = state("warrior63")
                        local poet, seen                           = state("poet65")
                        snap.world.map, snap.world.x, snap.world.y = 22, 147, 17
                        poet.world.map, poet.world.x, poet.world.y = 22, 60, 150
                        snap.group                                 = { snap.self.name, poet.self.name }
                        snap.leader                                = snap.self.name
                        snap.record.memory.commit                  = "국내해골굴"
                        snap.party                                 = { party.profile(poet, seen, nil) }
                        snap.party[1].task                         = "FIELD"
                        snap.buffs                                 = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell ~= nil and spell.role == "BUFF" then
                                table.insert(snap.buffs, learned.name)
                            end
                        end
                        local function pick(pinned)
                            snap.party[1].pinned = pinned or nil
                            data.trace           = true
                            local chosen         = decide.choose(snap, bound, nil, nil)
                            local rows           = decide.offers[snap.self.name] or {}
                            data.trace           = false
                            return chosen, rows[1] ~= nil and rows[1].path or ""
                        end
                        local held, path = pick(true)
                        local dest       = held ~= nil and held.dest or {}
                        return
                            held ~= nil and string.find(path, "lead_gate", 1, true) ~= nil and
                            (held.kind == ACTION.HOLD or (dest.x ~= nil and math.abs(dest.x - 147) + math.abs(dest.y - 17) <= data.adjacent)),
                            string.format("%s/%s dest=%s(%s,%s) path=%s", tostring(held and held.task),
                                tostring(held and held.kind), tostring(dest.map), tostring(dest.x), tostring(dest.y),
                                path)
                    end),
                    case("a member that cannot move walks its blocked walk again instead of waiting for its crew", function()
                        local function pick(pinned)
                            local first, seen                          = state("rogue50")
                            local team                                 = state("poet65")
                            first.party                                = { party.profile(team, seen, nil) }
                            first.group                                = { team.self.name, first.self.name }
                            first.leader                               = first.self.name
                            first.record.memory.commit                 = apart_grounds["rogue50+poet65"]
                            local plan                                 = party.plan(first, seen)
                            local ox, oy                               = open_ground(seen, plan.floors[1].map)
                            local lead                                 = state("rogue50")
                            local snap, bound                          = state("poet65")
                            lead.world.map, lead.world.x, lead.world.y = plan.floors[1].map, ox, oy
                            snap.world.map, snap.world.x, snap.world.y = lead.world.map, ox + 1, oy
                            lead.world.mobs, snap.world.mobs           = {}, {}
                            lead.group                                 = { lead.self.name, snap.self.name }
                            lead.leader                                = lead.self.name
                            lead.party                                 = first.party
                            lead.record.memory.commit                  = plan.name
                            local buffs                                = {}
                            for _, learned in ipairs(snap.spells) do
                                local spell = spells.spells[learned.name]
                                if spell ~= nil and spell.role == "BUFF" then
                                    table.insert(buffs, learned.name)
                                end
                            end
                            lead.buffs, snap.buffs    = buffs, buffs
                            snap.party                = { party.profile(lead, seen,
                                { task = "FIELD", kind = ACTION.HOLD }) }
                            snap.group                = lead.group
                            snap.leader               = lead.self.name
                            snap.record.memory.commit = plan.name
                            if pinned then
                                snap.record.memory.spot    = { map = snap.world.map, x = 11, y = 10, at = snap.now - 5000 }
                                snap.record.memory.blocked = {
                                    map = snap.world.map,
                                    at = snap.now - 1000,
                                    since = snap.now - 5000,
                                    dest = { map = snap.world.map, x = 11, y = 12, range = 0 }
                                }
                            end
                            data.trace   = true
                            local chosen = decide.choose(snap, bound, nil, nil)
                            local rows   = decide.offers[snap.self.name] or {}
                            data.trace   = false
                            return chosen, rows[1] ~= nil and rows[1].path or ""
                        end
                        local free, waited  = pick(false)
                        local held, retried = pick(true)
                        local dest          = held ~= nil and held.dest or {}
                        return string.find(waited, "retry_walk", 1, true) == nil and string.find(retried, "retry_walk", 1, true) ~= nil and dest.x == 11 and dest.y == 12,
                            string.format("free=%s/%s held=%s/%s", tostring(free and free.kind), waited,
                                tostring(held and held.kind), retried)
                    end),
                    case("walker beside a threat that strikes it does not wait for it to move off", function()
                        local walker, threat = threatened_walk(9, 1, { from = { 1, 0 }, speed = 1000 })
                        walker.me.x = 0
                        local walked, reason = walker:walk({ map = 1, x = 8, y = 0, range = 0 }, { [7] = true })
                        return walked == false and reason == "THREATENED" and walker.clock == 0 and threat.x == 1,
                            string.format("%s:%s:clock=%d", tostring(walked), reason, walker.clock)
                    end),
                    case("a healer far from its hurt crewmate steps toward it between heals", function()
                        local snap = apart_floors("poet65", "rogue50")
                        local mate = snap.party[1]
                        mate.world.map, mate.world.x, mate.world.y = snap.world.map, snap.world.x + data.adjacent + 4,
                            snap.world.y
                        mate.self.hp = mate.self.max_hp * 2 // 5
                        mate.task = "DEFEND"
                        snap.leader = mate.self.name
                        local _, brain_ = shared()
                        local bound = require("sim.facts").bind(brain_, snap, {
                            ally = function(name)
                                return name == mate.self.name and { oid = 9001, x = mate.world.x, y = mate.world.y, percent = 40 } or nil
                            end
                        })
                        snap.self.casted = nil
                        local ready = decide.choose(snap, bound, nil, nil)
                        if ready == nil or combat.casting(ready) == false then
                            return false, "premise: no cast when ready " .. tostring(ready and ready.task)
                        end
                        snap.self.casted = 100
                        local gap        = decide.choose(snap, bound, nil, nil)
                        local dest       = gap ~= nil and gap.dest or {}
                        local walks      = bound.steps(snap.world.map, mate.world.x, mate.world.y, {
                            { x = dest.x or snap.world.x, y = dest.y or snap.world.y, range = 0 },
                            { x = snap.world.x, y = snap.world.y, range = 0 },
                        })
                        return gap ~= nil and gap.kind == ACTION.MOVE and dest.steps == 1 and type(walks[1]) == "number" and walks[1] < walks[2],
                            string.format("task=%s kind=%s steps=%s walk=%s/%s", tostring(gap and gap.task),
                                tostring(gap and gap.kind), tostring(dest.steps), tostring(walks[1]), tostring(walks[2]))
                    end),
                    case("crewmates are watched so their blows decide again during a walk", function()
                        local snap = apart_floors("poet65", "rogue50")
                        local seen = nil
                        require("brain.policies.alert").watch({
                            concern = function(_, _, value)
                                seen = value
                            end
                        }, nil, snap)
                        local mate = snap.party[1].self.name
                        local floor = seen ~= nil and seen.crew ~= nil and seen.crew[mate] or nil
                        return type(floor) == "number" and floor >= 0 and floor <= 100, tostring(floor)
                    end),
                    case("a member beside the vanguard waits for it to cross and follows once it is over", function()
                        local probe, probed = apart_floors("poet65", "rogue50")
                        local plan = party.plan(probe, probed)
                        local first, second = plan.floors[1].map, plan.floors[2] and plan.floors[2].map
                        local snap, bound = apart_floors("poet65", "rogue50")
                        local lead = snap.party[1]
                        snap.world.map, snap.world.x, snap.world.y, snap.world.mobs = first, 10, 10, {}
                        lead.world.map, lead.world.x, lead.world.y = first, 11, 10
                        lead.heading, lead.task = { second }, "FIELD"
                        local waiting = decide.choose(snap, bound, nil, nil)
                        local after, followed = apart_floors("poet65", "rogue50")
                        local over = after.party[1]
                        after.world.map, after.world.x, after.world.y, after.world.mobs = first, 10, 10, {}
                        over.world.map, over.world.x, over.world.y = second, 5, 5
                        over.heading, over.task = nil, "FIELD"
                        local pick = decide.choose(after, followed, nil, nil)
                        local maps = pick ~= nil and pick.dest ~= nil and (pick.dest.maps or { pick.dest.map }) or {}
                        return second ~= nil and waiting ~= nil and waiting.kind == ACTION.HOLD and pick ~= nil and pick.kind == ACTION.MOVE and maps[1] == second,
                            string.format("waiting=%s task=%s kind=%s dest=%s next=%s",
                                tostring(waiting and waiting.kind),
                                tostring(pick and pick.task), tostring(pick and pick.kind), tostring(maps[1]),
                                tostring(second))
                    end),
                    case("after a flight a member walks to the gate, not to the leader inside", function()
                        local snap, bound, lead, plan = after_flight("rogue50", "poet65")
                        lead.world.map, lead.world.x, lead.world.y = plan.floors[#plan.floors].map, 5, 5
                        lead.heading = nil
                        local gate = plan.gate
                        local pick = decide.choose(snap, bound, nil, nil)
                        local maps = pick ~= nil and pick.dest ~= nil and (pick.dest.maps or { pick.dest.map }) or {}
                        return pick ~= nil and pick.kind == ACTION.MOVE and maps[1] == gate,
                            string.format("task=%s kind=%s dest=%s gate=%s", tostring(pick and pick.task),
                                tostring(pick and pick.kind), tostring(maps[1]), tostring(gate))
                    end),
                    case("after a flight a member at the gate waits for the leader coming out", function()
                        local snap, bound, lead, plan = after_flight("rogue50", "poet65")
                        local gate = plan.gate
                        snap.world.map = gate
                        lead.world.map, lead.world.x, lead.world.y = plan.floors[1].map, 5, 5
                        lead.heading = { gate }
                        local pick = decide.choose(snap, bound, nil, nil)
                        local maps = pick ~= nil and pick.dest ~= nil and (pick.dest.maps or { pick.dest.map }) or {}
                        return pick ~= nil and (pick.kind == ACTION.HOLD or maps[1] == gate),
                            string.format("task=%s kind=%s dest=%s gate=%s", tostring(pick and pick.task),
                                tostring(pick and pick.kind), tostring(maps[1]), tostring(gate))
                    end),
                    case("after a flight the vanguard at the gate leads its crew in", function()
                        local snap, bound, lead, plan = after_flight("rogue50", "poet65")
                        local gate = party.entry_gate(snap, bound, plan)
                        snap.world.map = gate
                        lead.world.map, lead.world.x, lead.world.y = gate, snap.world.x + 1, snap.world.y
                        lead.heading, lead.task = nil, "FIELD"
                        data.trace = true
                        local pick = decide.choose(snap, bound, nil, nil)
                        data.trace = false
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        return pick ~= nil and pick.kind == ACTION.MOVE and string.find(path, "lead_gate", 1, true) ~= nil,
                            string.format("task=%s kind=%s path=%s", tostring(pick and pick.task),
                                tostring(pick and pick.kind), path)
                    end),
                    case("healthy bot in a hard fight does not escape", function()
                        local snap, bound = state("poet65")
                        surround(snap, "해골", 4)
                        snap.self.struck = 0
                        snap.record.memory.spot = {
                            map = snap.world.map,
                            x = snap.world.x,
                            y = snap.world.y,
                            at = snap
                                .now
                        }
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task ~= "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("watch: idle fires when nothing changes", function()
                        local snap, bound = state("poet65")
                        return dogged(snap, bound,
                                repeated(5, 20000, { task = "FIELD", kind = ACTION.HOLD }, "x>wait_crew")).idle == true,
                            "no idle"
                    end),
                    case("a hook a test adds fires each time its expression turns true, not while it stays true", function()
                        local busy  = { task = "FIELD", kind = ACTION.MOVE }
                        local fired = hooked({ { name = "low", when = "me.hp < 50" } }, {
                            { at = 1000, me = { hp = 100 }, decision = busy },
                            { at = 2000, me = { hp = 40 }, decision = busy },
                            { at = 3000, me = { hp = 30 }, decision = busy },
                            { at = 4000, me = { hp = 80 }, decision = busy },
                            { at = 5000, me = { hp = 20 }, decision = busy },
                        })
                        return fired == "low low", fired
                    end),
                    case("a hook held by lasted fires once its condition went on that long and starts over when it breaks", function()
                        local busy  = { task = "FIELD", kind = ACTION.MOVE }
                        local fired = hooked({ { name = "stuck", when = "me.x == 5 and lasted(5)" } }, {
                            { at = 1000, me = { x = 5 }, decision = busy },
                            { at = 5000, me = { x = 5 }, decision = busy },
                            { at = 6500, me = { x = 5 }, decision = busy },
                            { at = 7000, me = { x = 6 }, decision = busy },
                            { at = 8000, me = { x = 5 }, decision = busy },
                            { at = 12000, me = { x = 5 }, decision = busy },
                        })
                        return fired == "stuck", fired
                    end),
                    case("a hook whose expression fails is told once and turned off while the others go on", function()
                        local busy  = { task = "FIELD", kind = ACTION.MOVE }
                        local fired = hooked({
                            { name = "wrong", when = "me.nothing.there > 1" },
                            { name = "cut", when = "me.hp <" },
                            { name = "late", when = "t >= 2", once = true },
                        }, {
                            { at = 1000, decision = busy },
                            { at = 2000, decision = busy },
                            { at = 3000, decision = busy },
                        })
                        return fired == "hook_error:wrong hook_error:cut late", fired
                    end),
                    case("a basic hook takes a setting of the test and is not checked once the test turns it off", function()
                        local idle    = {
                            { at = 1000 }, { at = 3000 }, { at = 5000 }, { at = 7000 },
                        }
                        local sooner  = hooked({ { name = "nothing", seconds = 5 } }, idle)
                        local usual   = hooked({}, idle)
                        local skipped = hooked({ { name = "nothing", seconds = 5, off = true } }, idle)
                        return sooner == "nothing" and usual == "" and skipped == "",
                            string.format("sooner=%s usual=%s skipped=%s", sooner, usual, skipped)
                    end),
                    case("watch: long waiting fires", function()
                        local snap, bound = state("poet65")
                        local fired = dogged(snap, bound,
                            repeated(31, 10000, { task = "FIELD", kind = ACTION.HOLD }, "x>wait_leader",
                                function(s, actor)
                                    s.self.mp = actor.clock % 100
                                end))
                        return fired["waiting:wait_leader"] == true, "no waiting"
                    end),
                    case("watch: split fires", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        return dogged(snap, bound,
                            repeated(6, 10000, { task = "FIELD", kind = ACTION.HOLD }, "x>weigh", function(s, actor)
                                s.self.mp = actor.clock % 100
                            end)).split == true, "no split"
                    end),
                    case("watch: a member walking to its crewmate's floor is not split", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        local there       = snap.party[1].world.map
                        return dogged(snap, bound,
                            repeated(6, 10000, { task = "FIELD", kind = ACTION.MOVE, dest = { maps = { there } } },
                                "x>rally", function(s, actor)
                                    s.self.mp = actor.clock % 100
                                end)).split == nil, "split"
                    end),
                    case("watch: stuck escape fires", function()
                        local snap, bound = state("poet65")
                        return dogged(snap, bound,
                                repeated(8, 400, { task = "ESCAPE", kind = ACTION.MOVE }, "x>IMMINENT")).escape_stuck == true,
                            "no alarm"
                    end),
                    case("watch: no kills fires", function()
                        local snap, bound = state("poet65")
                        return dogged(snap, bound,
                            repeated(4, 100000, { task = "FIELD", kind = ACTION.HOLD }, "x>strike", function(_, actor)
                                actor.me.stats.kills = 0
                            end)).no_kills == true, "no alarm"
                    end),
                    case("watch: frail fires", function()
                        local snap, bound = state("poet65", { hp = 100 })
                        surround(snap, "양철인형", 2)
                        return dogged(snap, bound,
                            repeated(14, 10000, { task = "FIELD", kind = ACTION.HOLD }, "x>weigh", function(s, actor)
                                s.self.mp = actor.clock % 100
                            end)).frail == true, "no alarm"
                    end),
                    case("watch: errand in group fires", function()
                        local snap, bound = apart_floors("rogue50", "poet65")
                        return
                            dogged(snap, bound,
                                { { at = 1000, decision = { task = "OUTFIT", kind = ACTION.HOLD }, path = "x>buy_gear" } })
                            .errand_in_group == true, "no alarm"
                    end),
                    case("watch: early supply fires on a profile", function()
                        local snap, bound = state("poet65")
                        snap.record.memory.untaught = {}
                        return
                            dogged(snap, bound,
                                { { at = 1000, decision = { task = "SUPPLY", kind = ACTION.MOVE }, path = "x>to_supply" } })
                            .supply_early == true, "no alarm"
                    end),
                    case("watch: ground flips fire", function()
                        local snap, bound = state("poet65")
                        local names = { "a", "b", "c", "d", "e" }
                        local index = 0
                        return dogged(snap, bound,
                            repeated(5, 10000, { task = "FIELD", kind = ACTION.HOLD }, "x>weigh", function(s)
                                index = index + 1
                                s.record.memory.solo = names[index]
                            end)).ground_flip == true, "no alarm"
                    end),
                    case("watch: a flight after an unready entry fires", function()
                        local snap = recorded("rogue_no_food")
                        local _, bound = recorded("rogue_no_food")
                        local roster = require("brain.policies.ground").roster_of(snap.world.map)
                        snap.record.memory.entry = { roster = roster, ready = false, at = 1 }
                        snap.record.memory.fled = {}
                        return
                            dogged(snap, bound,
                                { { at = 1000, decision = { task = "ESCAPE", kind = ACTION.MOVE }, path = "x>DOOMED" } })
                            .unready_flight == true, "no alarm"
                    end),
                    case("watch: a flight from a ground already given up fires", function()
                        local snap, bound = recorded("rogue_no_food")
                        local roster = require("brain.policies.ground").roster_of(snap.world.map)
                        snap.record.memory.entry = { roster = roster, ready = true, at = 1 }
                        snap.record.memory.fled = { ["r:" .. roster] = { power = require("brain.policies.danger").power(snap), strikes = 2, at = 0, map = snap.world.map } }
                        return
                            dogged(snap, bound,
                                { { at = 1000, decision = { task = "ESCAPE", kind = ACTION.MOVE }, path = "x>DOOMED" } })
                            .repeat_flight == true, "no alarm"
                    end),
                    case("watch: a first flight after a ready entry stays quiet", function()
                        local snap, bound = recorded("rogue_no_food")
                        local roster = require("brain.policies.ground").roster_of(snap.world.map)
                        snap.record.memory.entry = { roster = roster, ready = true, at = 1 }
                        snap.record.memory.fled = {}
                        local hits = dogged(snap, bound,
                            { { at = 1000, decision = { task = "ESCAPE", kind = ACTION.MOVE }, path = "x>DOOMED" } })
                        return hits.unready_flight == nil and hits.repeat_flight == nil, "fired"
                    end),
                    case("watch: waiting counts after a root ends", function()
                        local snap, bound       = state("poet65")
                        local fired             = {}
                        local dog               = require("sim.hooks")
                        local actor             = {
                            clock = 0,
                            me = { stats = { kills = 1, exp = 0 } },
                            session = { actors = {} },
                            rooted = { from = 0, to = 10000 },
                            fire = function(_, rule) fired[rule] = true end
                        }
                        actor.session.actors[1] = actor
                        for index = 1, 40 do
                            actor.clock = index * 10000
                            snap.self.mp = index
                            dog.check(actor, snap, bound, { task = "FIELD", kind = ACTION.HOLD }, "x>wait_leader")
                        end
                        return fired["waiting:wait_leader"] == true, "no alarm"
                    end),
                    case("watch: bare rogue swings fire", function()
                        local snap, bound = state("rogue50")
                        surround(snap, "해골", 1)
                        return
                            dogged(snap, bound,
                                repeated(6, 500, { task = "DEFEND", kind = ACTION.ATTACK, key = "SWING" }, "x>weigh"))
                            .swing_with_spell == true, "no alarm"
                    end),
                    case("watch: cloaked rogue swings are quiet", function()
                        local snap, bound = state("rogue50")
                        snap.self.cloaked = true
                        surround(snap, "해골", 1)
                        return
                            dogged(snap, bound,
                                repeated(6, 500, { task = "DEFEND", kind = ACTION.ATTACK, key = "SWING" }, "x>weigh"))
                            .swing_with_spell ~= true, "fired"
                    end),
                    case("watch: quiet play fires nothing", function()
                        local snap, bound = state("poet65")
                        local fired = dogged(snap, bound,
                            repeated(10, 5000, { task = "FIELD", kind = ACTION.MOVE }, "x>strike", function(s, actor)
                                s.world.x = 10 + actor.clock % 7
                            end))
                        local names = {}
                        for rule in pairs(fired) do
                            table.insert(names, rule)
                        end
                        return #names == 0, table.concat(names, ",")
                    end),
                    case("safe fighter does not spend its mana on tiny self heals", function()
                        local snap, bound = recorded("fighter_tiny_self_heal")
                        snap.self.mp = 57
                        local pick = require("brain.tasks.aid").urgent(snap, bound)
                        return pick == nil, tostring(pick and pick.key)
                    end),
                    case("bot already out of the ground ignores the crew escape notice", function()
                        local snap, bound = recorded("notice_after_leaving")
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick == nil or pick.task ~= "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("standing still long after the last hit is not stuck", function()
                        local snap = state("poet65")
                        snap.self.struck = 600000
                        snap.record.memory.spot = { map = snap.world.map, x = snap.world.x, y = snap.world.y, at = 0 }
                        local idle = party.stalled(snap, data.swing)
                        snap.self.struck = 100
                        local hit = party.stalled(snap, data.swing)
                        return idle == false and hit == true, "idle=" .. tostring(idle) .. " hit=" .. tostring(hit)
                    end),
                    case("a crew escape near the gate leaps where the whole crew lands, not to a random town", function()
                        local snap, bound = recorded("crew_escape_walks")
                        local go = require("brain.trees.go")
                        local dest = require("brain.tasks.escape").flee(snap, bound, { name = "x" }, "CREW").dest
                        local chosen = go.choose(snap, bound, dest,
                            { closed = {}, perilous = {}, shunned = {}, spent = {} })
                        return chosen ~= nil and chosen.name == "비영사천문", tostring(chosen and chosen.name) .. ":" .. tostring(chosen and chosen.cost)
                    end),
                    case("hurt bot with mana heals before walking to the ground", function()
                        local snap, bound = recorded("hurt_walks_to_ground")
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task ~= "FIELD",
                            tostring(pick and pick.task) .. " low=" .. tostring(require("brain.tasks.rest").low(snap, bound))
                            .. " reach=" ..
                            math.floor(battle.reachable(snap)) .. " peak=" .. tostring(party.plan(snap, bound).peak) .. " need=" .. math.floor(ground.need(snap, bound))
                            .. " bneed=" .. math.floor(battle.need(snap, bound)) .. " hp=" .. snap.self.hp .. "/" .. snap.self.max_hp
                    end),
                    case("low hp bot does not drink mana first", function()
                        local snap, bound = recorded("tiny_heal_over_food")
                        snap.self.mp = 407
                        snap.self.hp = 100
                        local pick = decide.choose(snap, bound, nil, nil)
                        local foods = {}
                        for _, dose in ipairs(require("brain.tasks.rest").edible(snap, bound)) do
                            table.insert(foods, dose.name .. ":" .. dose.amount)
                        end
                        local food = pick ~= nil and (pick.kind ~= ACTION.USE or (items[pick.item] ~= nil and recovery.restored(snap, items[pick.item], "hp") > 0))
                        return food == true,
                            tostring(pick and pick.task) .. " " .. tostring(pick and pick.kind) .. " " .. tostring(pick and pick.item)
                            .. " edible=[" .. table.concat(foods, ",") .. "] hp=" .. snap.self.hp .. "/" .. snap.self.max_hp
                    end),
                    case("a crew escape one step from the door to where the crew lands walks out", function()
                        local snap, bound = recorded("leap_one_step_from_gate")
                        local go = require("brain.trees.go")
                        local dest = require("brain.tasks.escape").flee(snap, bound, { name = "x" }, "CREW").dest
                        local chosen = go.choose(snap, bound, dest,
                            { closed = {}, perilous = {}, shunned = {}, spent = {} })
                        local gate = party.plan(snap, bound).gate
                        return dest.maps ~= nil and dest.maps[1] == gate and chosen == nil,
                            tostring(chosen and chosen.name) ..
                            ":" .. tostring(chosen and chosen.cost) .. " gate=" .. tostring(gate) .. " dest=" .. tostring(dest.maps and dest.maps[1])
                    end),
                    case("a leader stopped on 애팬시아 between two floors of 천상계제이계 goes on to its floor, not back to the entrance", function()
                        local function walk(setup)
                            local lead, bound                          = state("warrior3")
                            local mate                                 = state("poet3")
                            lead.world.map, lead.world.x, lead.world.y = 649, 16, 0
                            mate.world.map, mate.world.x, mate.world.y = 643, 10, 10
                            lead.party                                 = { party.profile(mate, bound, nil) }
                            lead.group                                 = { lead.self.name, mate.self.name }
                            lead.leader                                = lead.self.name
                            lead.record.memory.ground                  = "천상계제이계"
                            lead.record.memory.commit                  = "천상계제이계"
                            local plan                                 = party.plan(lead, bound)
                            local beyond                               = nil
                            for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
                                beyond = beyond or (floor.map > 649 and floor.map) or nil
                            end
                            lead.record.memory.entry = {
                                roster = ground.roster_of(649),
                                ready = true,
                                at = lead.now - 60000,
                                map = 643
                            }
                            lead.record.memory.leg   = { name = plan ~= nil and plan.name or "", map = beyond }
                            setup(lead)
                            local found, path = require("brain.tree").run(require("brain.trees.hunt").tree, lead, bound)
                            local action      = found ~= nil and found.action or nil
                            local dest        = action ~= nil and action.dest or {}
                            return table.concat(path or {}, ">"), dest.maps ~= nil and dest.maps[1] or dest.map, beyond
                        end
                        local inside, onto, beyond = walk(function() end)
                        local serviced             = walk(function(snap)
                            snap.record.memory.servicing = { at = snap.now - 1000, leave = true }
                        end)
                        local outside              = walk(function(snap)
                            snap.record.memory.entry = nil
                        end)
                        return beyond ~= nil and string.find(inside, "cross_on", 1, true) ~= nil and string.find(serviced, "cross_on", 1, true) == nil and
                            string.find(outside, "cross_on", 1, true) == nil,
                            string.format("inside=%s->%s beyond=%s | serviced=%s | outside=%s", inside, tostring(onto),
                                tostring(beyond), serviced, outside)
                    end),
                    case("no self-spending strike while the healer is out of mana", function()
                        local snap, bound = recorded("fighter_low_keeps_attacking")
                        snap.self.hp = 1853
                        snap.party[1].self.mp = 232
                        local picked = {}
                        for _, mob in ipairs(snap.world.mobs) do
                            if math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 and mob.hp ~= nil then
                                local choice = battle.choose(snap, bound, mob, true)
                                if choice ~= nil and choice.key == "건곤대나이" then
                                    table.insert(picked, mob.name)
                                end
                            end
                        end
                        return #picked == 0, table.concat(picked, ",")
                    end),
                    case("dying beside a healer out of mana escapes", function()
                        local snap, bound = recorded("fighter_low_keeps_attacking")
                        snap.self.hp = 294
                        snap.party[1].self.mp = 232
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("self-spending strike stays while the healer has mana", function()
                        local snap, bound = recorded("fighter_low_keeps_attacking")
                        snap.self.hp = 5557
                        snap.party[1].self.mp = 3142
                        local mob = require("brain.tasks.escape").adjacent_hitter(snap)
                        local choice = battle.choose(snap, bound, mob, true)
                        return choice ~= nil and (choice.hp or 0) < 0 and (choice.damage or 0) > 0,
                            tostring(choice and choice.key)
                    end),
                    case("healer spends the charge reserve on a dying ally", function()
                        local snap = recorded("fighter_dying_with_ready_healer")
                        snap.self.hp = 427
                        local view, query = as_healer(snap)
                        view.self.casted = nil
                        local pick = decide.choose(view, query, nil, nil)
                        return pick ~= nil and pick.task == "AID", tostring(pick and pick.task)
                    end),
                    case("healer keeps the charge reserve for a healthy ally", function()
                        local snap = recorded("fighter_dying_with_ready_healer")
                        snap.self.hp = 6000
                        local view, query = as_healer(snap)
                        view.self.casted = nil
                        local pick = decide.choose(view, query, nil, nil)
                        return pick == nil or pick.task ~= "AID", tostring(pick and pick.task)
                    end),
                    case("a vanguard stays with a crewmate shooting a mob across a wall, not walking round nor moving on", function()
                        local function pick(shooting)
                            local probe, sight = recorded("healer_waits_beside_leader")
                            local rate         = 0
                            for _, floor in ipairs(party.plan(probe, sight).floors) do
                                if floor.map ~= probe.world.map then
                                    rate = math.max(rate, floor.rate or 0)
                                end
                            end
                            local snap, bound = recorded("healer_waits_beside_leader")
                            snap.bag          = driver.stocked(snap.bag.capacity)
                            local mate        = snap.party[1]
                            local shot        = nil
                            for _, mob in ipairs(snap.world.mobs or {}) do
                                if mob.oid == mate.battle.oid then
                                    shot = mob
                                end
                            end
                            local gain   = shot ~= nil and combat.gain(shot, mate) or 0
                            mate.dealt   = {}
                            mate.prey    = shooting and shot ~= nil and {
                                map = mate.world.map,
                                oid = shot.oid,
                                gain = gain,
                                time = gain / math.max(rate, 1) * 500
                            } or nil
                            data.trace   = true
                            local chosen = decide.choose(snap, bound, nil, nil)
                            local rows   = decide.offers[snap.self.name] or {}
                            data.trace   = false
                            local dest   = chosen ~= nil and chosen.dest or {}
                            local far    = dest.x ~= nil and math.abs(dest.x - mate.world.x) + math.abs(dest.y - mate.world.y) > data.adjacent
                            return rows[1] ~= nil and rows[1].path or "", dest.maps == nil and far == false
                        end
                        local stayed, kept = pick(true)
                        local cursed       = pick(false)
                        return
                            stayed ~= "" and string.find(stayed, "next_floor", 1, true) == nil and string.find(stayed, "strike", 1, true) == nil and kept and
                            string.find(cursed, "wait_leader", 1, true) == nil,
                            string.format("shooting=%s cursed=%s", stayed, cursed)
                    end),
                    case("a leader takes the rally to a crewmate walled in four tiles off, strikes the mobs that hold it and walks to it with none to strike", function()
                        local function pick(mobs)
                            local snap, bound = recorded("rogue_waits_walled_poet")
                            local poet        = party.members(snap)[1]
                            if mobs == false then
                                snap.world.mobs = {}
                            end
                            data.trace   = true
                            local rally  = party.rally(snap, bound)
                            local chosen = decide.choose(snap, bound, nil, nil)
                            local rows   = decide.offers[snap.self.name] or {}
                            data.trace   = false
                            local dest   = chosen ~= nil and chosen.dest or {}
                            local nearer = dest.x ~= nil and
                                math.abs(dest.x - poet.world.x) + math.abs(dest.y - poet.world.y) < math.abs(snap.world.x - poet.world.x) + math.abs(snap.world.y - poet.world.y)
                            return party.shut(poet) and rally ~= nil and rally.name == poet.self.name, rows[1] ~= nil and rows[1].path or "", nearer
                        end
                        local held, freed           = pick(true)
                        local alone, walked, nearer = pick(false)
                        return held and alone and string.find(freed, "free_member", 1, true) ~= nil and nearer,
                            string.format("held=%s/%s freed=%s walked=%s nearer=%s", tostring(held), tostring(alone), freed, walked, tostring(nearer))
                    end),
                    case("a member a floor ahead on its vanguard's way waits there, and walks back only to one that cannot move", function()
                        local function pick(pinned)
                            local snap, bound    = recorded("swap_pass_through")
                            snap.self.hp         = snap.self.max_hp
                            snap.world.map       = 3002
                            snap.world.x         = 2
                            snap.world.y         = 17
                            snap.world.mobs      = {}
                            snap.party[1].pinned = pinned or nil
                            data.trace           = true
                            local chosen         = decide.choose(snap, bound, nil, nil)
                            local rows           = decide.offers[snap.self.name] or {}
                            data.trace           = false
                            local dest           = chosen ~= nil and chosen.dest or {}
                            return rows[1] ~= nil and rows[1].path or "", dest.maps ~= nil and dest.maps[1] == 3001
                        end
                        local waited, left  = pick(false)
                        local fetched, went = pick(true)
                        return left == false and went, string.format("waited=%s fetched=%s", waited, fetched)
                    end),
                    case("hurt leader stays by its healer instead of walking on, and casts no heal of its own beside it", function()
                        local snap, bound = recorded("leader_walks_from_healer")
                        snap.self.hp = 150
                        if require("brain.tasks.rest").low(snap, bound) == false then
                            return false, "premise: not low"
                        end
                        data.trace = true
                        local pick = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        return pick ~= nil and pick.task ~= "FIELD" and string.find(path, "cure", 1, true) == nil,
                            tostring(pick and pick.task) .. " " .. path
                    end),
                    case("hurt leader with no healer in sight does not wait for one", function()
                        local snap, bound = recorded("leader_walks_from_healer")
                        snap.self.hp = 150
                        snap.party[1].world.x = snap.world.x + 40
                        data.trace = true
                        decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        return path ~= "" and string.find(path, "await_heal", 1, true) == nil, path
                    end),
                    case("doomed flight leaves the ground instead of walking to the crew", function()
                        local snap, bound = recorded("rooted_healer_dies")
                        snap.self.hp = 727
                        local escape = require("brain.tasks.escape")
                        local mob = escape.adjacent_hitter(snap)
                        local dest = escape.flee(snap, bound, mob, "DOOMED").dest
                        return dest.maps ~= nil and dest.urgent == true and dest.x == nil,
                            tostring(dest.map) .. " " .. tostring(dest.x) .. " urgent=" .. tostring(dest.urgent)
                    end),
                    case("swinging is not flagged when the swing outhits every spell", function()
                        local snap, bound = recorded("weak_swing_over_spell")
                        local hits = swings_watched(snap, bound)
                        return hits.swing_with_spell == nil, "flagged"
                    end),
                    case("swinging is flagged when a spell outhits the swing", function()
                        local snap, bound = recorded("weak_swing_over_spell")
                        snap.self.dam = 0
                        snap.self.str = 0
                        snap.spells = driver.versed(snap.spells)
                        table.insert(snap.spells, { name = "백열참주", slot = 90 })
                        local hits = swings_watched(snap, bound)
                        return hits.swing_with_spell ~= nil, "not flagged"
                    end),
                    case("long approach to a mob stops to decide again on the way", function()
                        local snap = recorded("fighter_healer_walking_away")
                        snap.self.hp = snap.self.max_hp
                        snap.party[1].self.hp = snap.party[1].self.max_hp
                        snap.party[1].self.mp = snap.party[1].self.max_mp
                        snap.self.struck = nil
                        local mob = snap.world.mobs[1]
                        mob.x, mob.y = snap.world.x, snap.world.y - 1
                        snap.world.mobs = { mob }
                        local view, query = as_healer(snap)
                        local kept = {}
                        for _, learned in ipairs(view.spells) do
                            local spell = require("brain.data.spells").spells[learned.name]
                            if spell == nil or (spell.role ~= "DEBUFF" and spell.role ~= "BUFF") then
                                table.insert(kept, learned)
                            end
                        end
                        view.spells = kept
                        data.trace = true
                        local pick = decide.choose(view, query, nil, nil)
                        local rows = decide.offers[view.self.name] or {}
                        local path = tostring(rows[1] and rows[1].path)
                        local detail = path .. " key=" .. tostring(pick and pick.key) .. " kind=" .. tostring(pick and pick.kind)
                        return pick ~= nil and pick.kind == ACTION.MOVE and pick.dest.range > 1, detail
                    end),
                    case("no self-spending strike that leaves too little for the next volley", function()
                        local snap, bound = recorded("fighter_spends_into_volley")
                        snap.self.hp      = snap.self.max_hp
                        data.trace        = true
                        local weighed     = 0
                        local struck      = {}
                        for _, mob in ipairs(snap.world.mobs) do
                            if math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
                                local choice = battle.choose(snap, bound, mob, true)
                                for _, rival in ipairs(choice and choice.rivals or {}) do
                                    weighed = weighed + (rival.key == "건곤대나이" and 1 or 0)
                                end
                                if choice ~= nil and choice.key == "건곤대나이" then
                                    table.insert(struck, mob.name)
                                end
                            end
                        end
                        data.trace = false
                        if weighed == 0 then
                            return false, "premise: the strike is weighed against the mobs beside it"
                        end
                        return #struck == 0, table.concat(struck, ",")
                    end),
                    case("member whose walk failed and never moved since counts as stuck", function()
                        local snap = recorded("rooted_member_left_behind")
                        return party.stalled(snap, data.swing), "not stalled"
                    end),
                    case("member that moved after its failed walk is not stuck", function()
                        local snap = recorded("rooted_member_left_behind")
                        snap.record.memory.spot.at = snap.record.memory.blocked.at + 1
                        return party.stalled(snap, snap.now - snap.record.memory.spot.at + 1) == false, "stalled"
                    end),
                    case("repeated blocked walks retry within the rerank time", function()
                        local snap = state("poet65")
                        snap.record.failures.FIELD = {
                            failures = 8,
                            duration = 2250,
                            age = 0,
                            level = snap.self.level,
                            reason = "BLOCKED",
                            map = snap.world.map
                        }
                        local left = require("brain.policies.failure").remaining(snap, "FIELD")
                        return left <= data.rerank, tostring(left)
                    end),
                    case("repeated other failures keep growing their backoff", function()
                        local snap = state("poet65")
                        snap.record.failures.SUPPLY = {
                            failures = 8,
                            duration = 2250,
                            age = 0,
                            level = snap.self.level,
                            reason = "NO_ROUTE",
                            map = snap.world.map
                        }
                        local left = require("brain.policies.failure").remaining(snap, "SUPPLY")
                        return left == 2250 * 2 ^ 7, tostring(left)
                    end),
                    case("member hit while fighting still goes to its pinned crew", function()
                        local snap, bound = recorded("poet_fights_apart")
                        local pinned, lead = nil, nil
                        for _, member in ipairs(snap.party) do
                            pinned = member.pinned and member or pinned
                            lead = member.self.name == snap.leader and member or lead
                        end
                        if pinned == nil or lead == nil then
                            return false, "premise: no pinned crew or leader"
                        end
                        lead.rally = {
                            name = pinned.self.name,
                            map = pinned.world.map,
                            x = pinned.world.x,
                            y = pinned
                                .world.y
                        }
                        data.trace = true
                        local decision = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        local dest = decision ~= nil and decision.dest or {}
                        return string.find(path, "rally", 1, true) ~= nil and (dest.map == pinned.world.map or (dest.maps or {})[1] == pinned.world.map), path
                    end),
                    case("a solo fighter whose own heal falls short of its ground plans no hp supplies the shops do not sell", function()
                        local snap, bound = recorded("rogue_no_food")
                        local need = require("brain.tasks.supply").need_of(snap, bound, "hp")
                        return need == nil,
                            string.format("gain=%s usage=%s", tostring(need and need.gain), tostring(need and need.usage))
                    end),
                    case("a solo fighter without a heal skill plans no hp supplies the shops do not sell", function()
                        local snap, bound = state("warrior63")
                        snap.spells = {}
                        if require("brain.policies.recovery").heal(snap) ~= nil then
                            return false, "premise: has a heal skill"
                        end
                        local need = require("brain.tasks.supply").need_of(snap, bound, "hp")
                        return need == nil, tostring(need and need.usage)
                    end),
                    case("grouped fighter without food and a healer crewmate needs no hp supplies", function()
                        local snap, bound = recorded("warrior_no_food")
                        local need = require("brain.tasks.supply").need_of(snap, bound, "hp")
                        return need == nil, tostring(need and need.usage)
                    end),
                    case("no plan on the ground does not crash the group check", function()
                        local snap, bound = recorded("poet_fights_apart")
                        local real = party.plan
                        party.plan = function()
                            return nil
                        end
                        local ok, result = pcall(require("brain.tasks.gather").on_ground, snap, bound)
                        party.plan = real
                        return ok and result == false, tostring(result)
                    end),
                    case("follower ahead of its leader walks on instead of blocking the way", function()
                        local snap, bound = recorded("ally_blocks_corridor")
                        data.trace = true
                        local pick = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        local walking = string.find(path, "along", 1, true) ~= nil or string.find(path, "make_way", 1, true) ~= nil
                        return walking and pick.kind == ACTION.MOVE, path
                    end),
                    case("a crew escape leaves for the entrance the group meets at, a doomed flight for any town at once", function()
                        local snap, bound = recorded("rogue_flees_on_foot")
                        snap.self.hp = 858
                        local escape = require("brain.tasks.escape")
                        local mob = escape.adjacent_hitter(snap)
                        local crew = escape.flee(snap, bound, mob, "CREW").dest
                        local doomed = escape.flee(snap, bound, mob, "DOOMED").dest
                        local gate = party.plan(snap, bound).gate
                        return crew.urgent ~= true and doomed.urgent == true and crew.x == nil and crew.maps[1] == gate and doomed.maps[1] ~= gate,
                            tostring(crew.maps and crew.maps[1]) .. " gate=" .. tostring(gate)
                    end),
                    case("healer in more danger than its ally saves itself first", function()
                        local snap = recorded("fighter_dying_with_ready_healer")
                        snap.self.hp = 700
                        local view, query = as_healer(snap)
                        view.self.hp = 300
                        view.world.mobs = {}
                        for index, spot in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                            local mob = snap.world.mobs[index]
                            mob.x, mob.y = view.world.x + spot[1], view.world.y + spot[2]
                            table.insert(view.world.mobs, mob)
                        end
                        data.trace = true
                        local pick = decide.choose(view, query, nil, nil)
                        local rows = decide.offers[view.self.name] or {}
                        local path = tostring(rows[1] and rows[1].path)
                        return pick ~= nil and (pick.oid == nil or pick.oid ~= 9001),
                            path .. " oid=" .. tostring(pick and pick.oid)
                    end),
                    case("without regeneration a crewmate's heal is counted on only under blows", function()
                        local rest = require("brain.tasks.rest")
                        local snap, bound = recorded("leader_walks_from_healer")
                        snap.party[1].self.mp = 2000
                        snap.self.hp = snap.self.max_hp // 2
                        snap.world.mobs = {}
                        local calm = rest.mending(snap, bound)
                        surround(snap, "양철인형", 1).attack = "AGGRESSIVE"
                        snap.self.struck = 0
                        local hit = rest.mending(snap, bound)
                        return calm == 0 and hit > 0, string.format("calm=%s hit=%s", calm, hit)
                    end),
                    case("without regeneration a bot one hp short with no recovery worth it still hunts", function()
                        local field       = require("brain.tasks.field")
                        local restore     = require("brain.trees.restore")
                        local snap, bound = state("warrior63")
                        local kept        = {}
                        for _, learned in ipairs(snap.spells) do
                            if (spells.spells[learned.name] or {}).role ~= "HEAL" then
                                table.insert(kept, learned)
                            end
                        end
                        snap.spells    = kept
                        snap.bag.items = {}
                        snap.self.hp   = snap.self.max_hp - 1
                        local plan     = party.plan(snap, bound)
                        local mendable = restore.mendable(snap, bound)
                        local wanted   = field.wanted(snap, bound)
                        return mendable == false and wanted == true,
                            string.format("mendable=%s wanted=%s hp=%s peak=%s", tostring(mendable), tostring(wanted),
                                snap.self.hp, tostring(plan and plan.peak))
                    end),
                    case("healer with mana heals a low ally that waits beside it", function()
                        local snap = recorded("leader_walks_from_healer")
                        snap.party[1].self.mp = 2000
                        snap.party[1].self.hp = snap.party[1].self.max_hp
                        local view, query = as_healer(snap)
                        local pick = decide.choose(view, query, nil, nil)
                        return pick ~= nil and pick.task == "AID" and pick.oid == 9001, tostring(pick and pick.task)
                    end),
                    case("leader stuck with a stuck member lets the member come", function()
                        local snap, bound = recorded("poet_fights_apart")
                        snap.leader = snap.self.name
                        snap.party[1].pinned = true
                        snap.record.memory.blocked = { at = snap.now, since = snap.now, map = snap.world.map }
                        data.trace = true
                        decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        return string.find(path, "left_behind", 1, true) == nil, path
                    end),
                    case("tiny self heal gives a fighter no reason to drink", function()
                        local snap, bound = recorded("warrior_dry_with_doses")
                        local hits = swings_watched_dry(snap, bound)
                        return hits.dry_with_doses == nil, "flagged"
                    end),
                    case("a strike that kills its mob now is cast now, not once the heals fill the hp it would overkill with", function()
                        local battle = require("brain.policies.battle")
                        local function pick(ratio)
                            local top                  = state("warrior3").self.max_hp
                            local snap, bound          = state("warrior3", { hp = math.floor(top * 0.7) })
                            local poet                 = state("poet3")
                            snap.world.map             = 1554
                            poet.world.map             = 1554
                            poet.world.x, poet.world.y = snap.world.x - 2, snap.world.y
                            snap.party                 = { party.profile(poet, bound, nil) }
                            snap.group                 = { snap.self.name, poet.self.name }
                            snap.leader                = snap.self.name
                            local mob                  = surround(snap, "흉노평민", 1)
                            mob.ratio                  = ratio
                            local found                = battle.choose(snap, bound, mob, true)
                            return tostring(found and found.key)
                        end
                        local spent, fresh = pick(0.15), pick(1)
                        return spent == "백호참", string.format("spent=%s fresh=%s", spent, fresh)
                    end),
                    case("a poet keeps back for its charge only what is at stake: nothing alone, a 금강불체 under the blows", function()
                        local escort = require("brain.policies.escort")
                        local tree   = require("brain.tree")
                        local main   = require("brain.trees.main")
                        local function poet(mobs)
                            local snap, bound        = state("poet3", { hp = 320000, mp = 2000 })
                            snap.record.memory.rolls = { ["금강불체"] = { tries = 9, hits = 9 } }
                            surround(snap, "흉노평민", mobs)
                            return snap, bound
                        end
                        local calm, still   = poet(0)
                        local pressed, many = poet(1)
                        local quiet         = escort.margin(calm, still)
                        local held          = escort.margin(pressed, many)
                        local found         = tree.run(main, pressed, many)
                        return quiet == 0 and held >= 600 and found ~= nil and found.name == "GUARD",
                            string.format("quiet=%.0f held=%.0f found=%s", quiet, held, tostring(found and found.name))
                    end),
                    case("a poet raises a crewmate once no mob beside it strikes before the heal lands, whatever mana it has to heal", function()
                        local raise = require("brain.policies.raise")
                        local function raising(mp, mobs)
                            local snap, bound             = state("poet3", { mp = mp })
                            local mate                    = state("warrior3")
                            mate.self.ghost, mate.self.hp = true, 0
                            mate.world.x, mate.world.y    = snap.world.x + 3, snap.world.y
                            snap.party                    = { party.profile(mate, bound, nil) }
                            snap.group                    = { snap.self.name, mate.self.name }
                            snap.leader                   = snap.self.name
                            bound.ally                    = function(name)
                                if name == mate.self.name then
                                    return { oid = 9002, x = mate.world.x, y = mate.world.y, percent = 0 }
                                end
                                return nil
                            end
                            for index, spot in ipairs({ { 1, 0 }, { 0, 1 }, { 0, -1 } }) do
                                if index <= mobs then
                                    table.insert(snap.world.mobs,
                                        mob_named("흉노무사", mate.world.x + spot[1], mate.world.y + spot[2], 600 + index))
                                end
                            end
                            local found = raise.cast(snap, bound)
                            local worth = found ~= nil and raise.raised(snap, bound, found) or nil
                            return worth ~= nil and worth > 0
                        end
                        local healed, dry, clear = raising(750000, 3), raising(400, 3), raising(400, 0)
                        return healed == false and dry == false and clear,
                            string.format("healed=%s dry=%s clear=%s", tostring(healed), tostring(dry), tostring(clear))
                    end),
                    case("a flight from a death its crew would raise costs the way out and back for the 검성 and both 진선, and the way out alone where they cannot", function()
                        local escape = require("brain.tasks.escape")
                        local danger = require("brain.policies.danger")
                        local value  = require("brain.policies.value")
                        local raise  = require("brain.policies.raise")
                        local function priced(share)
                            local snap, bound, mob = beset(share, 0.13)
                            local worth            = value.baseline(snap, bound)
                            local dest             = escape.flee(snap, bound, mob, "DOOMED").dest
                            local trip             = value.trip(snap, bound, dest, worth)
                            local stay             = 0.72 * party.raised_death(snap, bound, snap, worth)
                            local flight           = stay - escape.worth(snap, bound, mob, 0.72, "DOOMED")
                            local back             = trip.time
                            if trip.leap then
                                back = bound.route(dest.maps).cost * (snap.pace.step or data.walk) / 1000
                            end
                            return flight, (trip.cost + back * worth.value) * 3,
                                trip.cost + party.alone(snap, snap, trip.time, worth), raise.soonest(snap, snap),
                                worth.value
                        end
                        local able, whole, _, soon, rate = priced(1)
                        local dry, _, alone, none        = priced(0)
                        return rate > 0 and soon ~= nil and none == nil and math.abs(able - whole) <= whole * 1e-9 and math.abs(dry - alone) <= alone * 1e-9 and able > dry,
                            string.format("able=%.0f whole=%.0f soon=%s dry=%.0f alone=%.0f none=%s rate=%.0f", able,
                                whole,
                                tostring(soon), dry, alone, tostring(none), rate)
                    end),
                    case("the 진선 that take a fallen 검성's mobs over lose no more than their own deaths with the raise to come, weighed against a flight", function()
                        local danger      = require("brain.policies.danger")
                        local value       = require("brain.policies.value")
                        local raise       = require("brain.policies.raise")
                        local snap, bound = beset(1, 0.13)
                        local worth       = value.baseline(snap, bound)
                        local away        = raise.soonest(snap, snap)
                        local whole       = party.raised_death(snap, bound, snap, worth)
                        local own         = danger.loss(snap, bound, worth, away) + party.alone(snap, snap, away, worth)
                        local heirs       = 0
                        for _, member in ipairs(party.members(snap)) do
                            heirs = heirs + party.raised_death(snap, bound, member, worth)
                        end
                        local plain = party.death(snap, bound, snap, worth)
                        return away ~= nil and whole > own and whole <= own + heirs and plain > whole,
                            string.format("whole=%.0f own=%.0f heirs=%.0f plain=%.0f away=%s", whole, own, heirs, plain,
                                tostring(away))
                    end),
                    case("a 검성 seven in ten to die beside two 진선 that would raise it takes no flight, and takes it where they have no mana left", function()
                        local escape = require("brain.tasks.escape")
                        local function flight(share)
                            local snap, bound, mob = beset(share, 0.13)
                            return escape.worth(snap, bound, mob, 0.72, "DOOMED")
                        end
                        local able, dry = flight(1), flight(0)
                        return able < 0 and dry > 0, string.format("able=%.0f dry=%.0f", able, dry)
                    end),
                    case("a crewmate that can raise and heal me makes my flight cost the crew's walk, one short of mana does not", function()
                        local raise = require("brain.policies.raise")
                        local function reviver(mp)
                            local snap, bound          = state("warrior3", { hp = 100000 })
                            local poet                 = state("poet3", { mp = mp })
                            poet.world.x, poet.world.y = snap.world.x - 2, snap.world.y
                            snap.party                 = { party.profile(poet, bound, nil) }
                            snap.group                 = { snap.self.name, poet.self.name }
                            snap.leader                = snap.self.name
                            surround(snap, "흉노무사", 2)
                            return raise.reviver(snap) ~= nil
                        end
                        local ready, dry = reviver(750000), reviver(350)
                        return ready and dry == false, string.format("ready=%s dry=%s", tostring(ready), tostring(dry))
                    end),
                    case("a poet gives its mana to a warrior out of it, not to one with its strikes' mana nor to a 필살검무 rogue", function()
                        local aid = require("brain.tasks.aid")
                        local function given(name, mp)
                            local snap, bound          = state("poet3", { mp = 150000 })
                            local mate                 = state(name,
                                { mp = mp, max_mp = name == "warrior3" and 3916 or nil })
                            mate.world.x, mate.world.y = snap.world.x + 1, snap.world.y
                            table.insert(mate.bag.items, { name = "팔과탕", count = 50 })
                            mate.bag.used        = #mate.bag.items
                            snap.party           = { party.profile(mate, bound, nil) }
                            snap.party[1].battle = { oid = 701, map = snap.world.map }
                            snap.group           = { snap.self.name, mate.self.name }
                            snap.leader          = snap.self.name
                            bound.ally           = function(who)
                                if who == mate.self.name then
                                    return { oid = 9003, x = mate.world.x, y = mate.world.y, percent = 100 }
                                end
                                return nil
                            end
                            table.insert(snap.world.mobs, mob_named("흉노평민", mate.world.x + 1, mate.world.y, 701))
                            local value = aid.worth("transfer")(snap, bound)
                            return value ~= nil and value > 0
                        end
                        local dry, kept, rogue = given("warrior3", 20), given("warrior3", 3000), given("rogue50", 0)
                        return dry and kept == false and rogue == false,
                            string.format("dry=%s kept=%s rogue=%s", tostring(dry), tostring(kept), tostring(rogue))
                    end),
                    case("mana that adds nothing to its hunt gives a rogue no reason to drink", function()
                        local snap, bound = recorded("rogue_dry_with_doses")
                        local kept        = {}
                        for _, learned in ipairs(snap.spells) do
                            local spell = spells.spells[learned.name]
                            if spell == nil or (spell.mp or 0) == 0 then
                                table.insert(kept, learned)
                            end
                        end
                        snap.spells = kept
                        local hits  = swings_watched_dry(snap, bound)
                        local worth = require("brain.policies.value").mana(snap, bound)
                        return worth == 0 and hits.dry_with_doses == nil,
                            string.format("mana=%.4f flagged=%s", worth, tostring(hits.dry_with_doses))
                    end),
                    case("member standing in the doorway makes way for its leader", function()
                        local snap, bound = recorded("member_blocks_door")
                        data.trace = true
                        local pick = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        return string.find(path, "make_way", 1, true) ~= nil and pick.kind == ACTION.MOVE, path
                    end),
                    case("fighter whose healer died escapes instead of fighting on", function()
                        local snap, bound = recorded("alone_fighter_dies")
                        snap.party[1].self.ghost = true
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "ESCAPE", tostring(pick and pick.task)
                    end),
                    case("dead member shows as a ghost to its crew", function()
                        local list, brain_ = shared()
                        local warrior = suite.profile(list, "warrior63", 100000, brain_)
                        local poet = suite.profile(list, "warrior63", 100000, brain_)
                        poet.bag = { items = {}, used = 0, capacity = poet.bag.capacity }
                        without(warrior, "측면공격")
                        without(warrior, "후면공격")
                        local settings = setmetatable({
                            seed = 1,
                            output = NULL,
                            duration = 20000,
                            arrange = function(_, here)
                                return { here, { map = here.map, x = here.x, y = here.y, ghost = true } }
                            end
                        }, { __index = roster.team })
                        local _, session = driver.team(brain_, {
                            { profile = warrior, overrides = { grouping = true } },
                            { profile = poet, overrides = { grouping = true } },
                        }, settings, { bundle = "평양사마귀굴" })
                        local dead = session.actors[2]
                        local shown = session.profiles[dead]
                        return dead.me.dead == true and shown ~= nil and shown.self.ghost == true,
                            "dead=" .. tostring(dead.me.dead) .. " ghost=" .. tostring(shown and shown.self.ghost)
                    end),
                    case("grouped fighter out of food with a healer crewmate does not go for food", function()
                        local snap, bound = recorded("alone_fighter_dies")
                        snap.self.hp = snap.self.max_hp
                        snap.world.mobs = {}
                        snap.self.struck = nil
                        local supply = require("brain.tasks.supply")
                        local choice, _, _, _, _, _, _, _, kind = supply.order(snap, bound)
                        return kind ~= "hp", tostring(choice and choice.name) .. " " .. tostring(kind)
                    end),
                    case("surrounded caster low on both refills mana by charging, not by potion", function()
                        local snap, bound = recorded("charge_under_attack")
                        snap.self.hp, snap.self.mp = 1893, 204
                        data.trace = true
                        local wrong = {}
                        for _, mob in ipairs(snap.world.mobs) do
                            if math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
                                local choice = battle.choose(snap, bound, mob, true)
                                local charge, potion = -math.huge, -math.huge
                                for _, rival in ipairs(choice and choice.rivals or {}) do
                                    if rival.key == "CHARGE" then
                                        charge = rival.value
                                    elseif rival.key == "동동주" or rival.key == "홍주" then
                                        potion = math.max(potion, rival.value)
                                    end
                                end
                                if charge == -math.huge or potion > charge then
                                    table.insert(wrong, mob.name .. ":" .. tostring(choice and choice.key))
                                end
                            end
                        end
                        return #wrong == 0, table.concat(wrong, ",")
                    end),
                    case("finishing a lap decides again at once", function()
                        local snap, bound = recorded("idle_after_lap")
                        snap.self.money = 0
                        snap.record.memory.servicing = nil
                        snap.record.memory.serviced = 0
                        snap.record.memory.search = { map = snap.world.map, from = 0 }
                        local plan = require("brain.policies.ground").choose(snap, bound)
                        snap.record.memory.solo = plan.name
                        snap.record.memory.commit = plan.name
                        plan = party.plan(snap, bound)
                        snap.world.map = plan.floors[#plan.floors].map
                        snap.world.mobs = {}
                        snap.record.memory.search = { map = snap.world.map, from = 0 }
                        local left = {}
                        for _, floor in ipairs(plan.floors) do
                            left[floor.map] = snap.now
                        end
                        snap.record.memory.leg = { name = plan.name, map = snap.world.map, left = left }
                        data.trace = true
                        local pick = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        if string.find(path, "lap_done", 1, true) == nil then
                            return false, "premise: " .. path
                        end
                        return pick.revisit ~= nil and pick.revisit <= 1, tostring(pick.revisit)
                    end),
                    case("fighter with food in the bag does not flee a volley it can eat through", function()
                        local snap, bound = recorded("rogue_no_food")
                        snap.bag = driver.stocked(snap.bag.capacity)
                        local burst = battle.burst(snap)
                        if burst <= 0 or require("brain.tasks.escape").adjacent_hitter(snap) == nil then
                            return false, "premise: burst=" .. burst
                        end
                        snap.self.hp = math.floor(2 * burst - 250)
                        snap.self.struck = 0
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task ~= "ESCAPE",
                            tostring(pick and pick.task) .. " hp=" .. snap.self.hp .. " burst=" .. burst
                    end),
                    case("bot that fled a hunting ground skips grounds with the same mobs", function()
                        local snap, bound = recorded("rogue_no_food")
                        snap.record.memory.commit, snap.record.memory.solo, snap.record.memory.aim = nil, nil, nil
                        local g = require("brain.policies.ground")
                        local first = g.choose(snap, bound)
                        if first == nil then
                            return false, "premise: no ground"
                        end
                        local again, rebound = recorded("rogue_no_food")
                        again.record.memory.commit, again.record.memory.solo, again.record.memory.aim = nil, nil, nil
                        again.record.memory.fled = { ["r:" .. g.roster_of(first.floors[1].map)] = { power = require("brain.policies.danger").power(again), at = again.now, strikes = 2 } }
                        local second = g.choose(again, rebound)
                        local same = second ~= nil and g.roster_of(second.floors[1].map) == g.roster_of(first.floors[1].map)
                        return second ~= nil and same == false,
                            tostring(first.name) .. " -> " .. tostring(second and second.name)
                    end),
                    case("fleeing a hunting ground releases only the commitment to it", function()
                        local snap = recorded("rogue_no_food")
                        local g = require("brain.policies.ground")
                        local roster = g.roster_of(snap.world.map)
                        if roster == nil then
                            return false, "premise: not on a ground " .. tostring(snap.world.map)
                        end
                        local here, other = nil, nil
                        for _, bundle in ipairs(hunting.bundles) do
                            local inside = false
                            for _, floor in ipairs(bundle.floors) do
                                inside = inside or floor.map == snap.world.map
                            end
                            if inside then
                                here = here or bundle.name
                            else
                                other = other or bundle.name
                            end
                        end
                        snap.record.memory.fled, snap.record.memory.commit, snap.record.memory.solo = {}, nil, here
                        local fled, released = decide.flee(snap, { task = "ESCAPE", revive = 0 })
                        snap.record.memory.fled, snap.record.memory.solo = {}, other
                        local _, kept = decide.flee(snap, { task = "ESCAPE", revive = 0 })
                        return fled ~= nil and released == true and kept == false and fled["r:" .. roster] ~= nil,
                            string.format("here=%s released=%s other=%s released=%s", tostring(here), tostring(released),
                                tostring(other), tostring(kept))
                    end),
                    case("a doomed flight also marks the ground's mobs as too much for now", function()
                        local snap = recorded("rogue_no_food")
                        local roster = require("brain.policies.ground").roster_of(snap.world.map)
                        snap.record.memory.fled = {}
                        local fled = decide.flee(snap, { task = "ESCAPE", revive = 0, proven = false })
                        return fled ~= nil and roster ~= nil and fled["r:" .. roster] ~= nil and fled[tostring(snap.world.map)] == nil,
                            tostring(fled ~= nil)
                    end),
                    case("mage that fled its ground still finds another", function()
                        local g = require("brain.policies.ground")
                        local snap, bound = state("mage60")
                        local first = g.choose(snap, bound)
                        local again, rebound = state("mage60")
                        again.record.memory.fled = { ["r:" .. g.roster_of(first.floors[1].map)] = { power = require("brain.policies.danger").power(again), at = 0, strikes = 2 } }
                        local second = g.choose(again, rebound)
                        return second ~= nil and second.rate == second.rate,
                            tostring(first.name) .. " -> " .. tostring(second and second.name)
                    end),
                    case("watch: a bot with nothing to do for long fires", function()
                        local snap, bound       = state("poet65")
                        local fired             = {}
                        local dog               = require("sim.hooks")
                        local actor             = {
                            clock = 0,
                            me = { stats = { kills = 1, exp = 0 } },
                            session = { actors = {} },
                            fire = function(_, rule) fired[rule] = true end
                        }
                        actor.session.actors[1] = actor
                        for index = 1, 10 do
                            actor.clock = index * 10000
                            snap.self.hp = snap.self.max_hp - index
                            dog.check(actor, snap, bound, nil, "")
                        end
                        return fired.nothing == true, "no alarm"
                    end),
                    case("fighter below two volleys of its ground with no mob in sight walks for the exit and eats there, not where it stands", function()
                        local snap, bound = recorded("rogue_out_of_supplies")
                        snap.world.mobs = {}
                        snap.self.struck = nil
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "FIELD" and pick.kind == ACTION.MOVE,
                            tostring(pick and pick.task) .. " " .. tostring(pick and pick.kind) .. " hp=" .. snap.self
                            .hp
                    end),
                    case("a fresh flight is not hidden behind an older cached ranking", function()
                        local g = require("brain.policies.ground")
                        local snap, bound = recorded("rogue_no_food")
                        snap.record.memory.commit, snap.record.memory.solo, snap.record.memory.aim = nil, nil, nil
                        local first = g.choose(snap, bound)
                        local again, rebound = recorded("rogue_no_food")
                        again.record.memory.commit, again.record.memory.solo, again.record.memory.aim = nil, nil, nil
                        again.record.memory.fled = { ["r:" .. g.roster_of(first.floors[1].map)] = { power = require("brain.policies.danger").power(again), at = again.now, strikes = 2 } }
                        local second = g.choose(again, rebound)
                        local same = second ~= nil and g.roster_of(second.floors[1].map) == g.roster_of(first.floors[1].map)
                        return second ~= nil and same == false,
                            tostring(first.name) .. " -> " .. tostring(second and second.name)
                    end),
                    case("one flight after a ready entry does not shut the ground", function()
                        local g = require("brain.policies.ground")
                        local function fresh(fled)
                            local snap, bound = recorded("rogue_no_food")
                            snap.record.memory.commit, snap.record.memory.solo, snap.record.memory.aim = nil, nil, nil
                            snap.record.memory.fled = fled
                            return g.choose(snap, bound), snap
                        end
                        local plain, snap = fresh({})
                        local marked = fresh({ ["r:" .. g.roster_of(plain.floors[1].map)] = { power = require("brain.policies.danger").power(snap), at = 0, strikes = 1 } })
                        return marked ~= nil and g.roster_of(marked.floors[1].map) == g.roster_of(plain.floors[1].map),
                            tostring(plain.name) .. " -> " .. tostring(marked and marked.name)
                    end),
                    case("flights count only after entering ready", function()
                        local snap = recorded("rogue_no_food")
                        local roster = require("brain.policies.ground").roster_of(snap.world.map)
                        snap.record.memory.fled = {}
                        snap.record.memory.entry = { roster = roster, ready = false, at = 0 }
                        local unready = decide.flee(snap, { task = "ESCAPE", revive = 0, proven = false })
                        local after_unready = unready["r:" .. roster].strikes
                        snap.record.memory.entry = { roster = roster, ready = true, at = 0 }
                        decide.flee(snap, { task = "ESCAPE", revive = 0, proven = false })
                        local once = snap.record.memory.fled["r:" .. roster].strikes
                        decide.flee(snap, { task = "ESCAPE", revive = 0, proven = false })
                        local twice = snap.record.memory.fled["r:" .. roster].strikes
                        return after_unready == 0 and once == 1 and twice == 2,
                            after_unready .. "/" .. once .. "/" .. twice
                    end),
                    case("entering a ground notes whether the bot came ready", function()
                        local snap, bound = recorded("rogue_out_of_supplies")
                        snap.record.memory.entry = nil
                        snap.world.mobs = {}
                        local moved, low = decide.entered(snap, bound)
                        snap.record.memory.entry = nil
                        snap.self.hp, snap.self.mp = snap.self.max_hp, snap.self.max_mp
                        local _, full = decide.entered(snap, bound)
                        return moved and low ~= nil and low.ready == false and full ~= nil and full.ready == true,
                            tostring(low and low.ready) .. "/" .. tostring(full and full.ready)
                    end),
                    case("bot outside its ground fills hp and mp before going in", function()
                        local snap, bound = recorded("rogue_out_of_supplies")
                        snap.world.mobs = {}
                        snap.self.struck = nil
                        snap.world.map = 14
                        snap.self.hp = snap.self.max_hp - 100
                        local rest = require("brain.tasks.rest")
                        local pick = decide.choose(snap, bound, nil, nil)
                        return rest.outside(snap, bound) and rest.low(snap, bound) and pick ~= nil and pick.task == "REST",
                            tostring(rest.outside(snap, bound)) .. " " .. tostring(pick and pick.task)
                    end),
                    case("a pile behind a wall is weighed by the walk through the door, here and two steps on", function()
                        local snap, bound = recorded("pile_behind_wall")
                        local loot        = require("brain.tasks.loot")
                        local now         = snap.now
                        snap.now          = now - 60000
                        loot.pile(snap, bound)
                        snap.now   = now
                        local pile = loot.pile(snap, bound)
                        if pile == nil then
                            return false, "premise: no pile"
                        end
                        local direct = math.abs(pile.x - snap.world.x) + math.abs(pile.y - snap.world.y)
                        local walked = bound.steps(snap.world.map, snap.world.x, snap.world.y,
                            { { x = pile.x, y = pile.y, range = 0 } })[1]
                        local here   = loot.value(snap, bound)
                        local pick   = decide.choose(snap, bound, nil, nil)
                        return type(walked) == "number" and walked > direct and here < 0 and pick ~= nil and pick.task ~= "LOOT",
                            string.format("direct=%s walked=%s value=%.0f task=%s", tostring(direct), tostring(walked),
                                here,
                                tostring(pick and pick.task))
                    end),
                    case("a bot whose hp two volleys of the mobs on it would end eats before it flees", function()
                        local snap, bound = recorded("flees_before_eating")
                        local burst       = battle.burst(snap)
                        if burst <= 0 or snap.self.hp > 2 * burst then
                            return false, "premise: two volleys of the mobs on it do not end its hp"
                        end
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "REST" and pick.kind == ACTION.USE,
                            string.format("task=%s kind=%s item=%s hp=%s burst=%.0f", tostring(pick and pick.task),
                                tostring(pick and pick.kind), tostring(pick and pick.item), tostring(snap.self.hp), burst)
                    end),
                    case("a hurt fighter whose strike is not worth its fight still strikes beside its healer", function()
                        local snap, bound = recorded("fighter_stands_awaiting")
                        local defend      = require("brain.tasks.defend")
                        local restore     = require("brain.trees.restore")
                        if defend.value(snap, bound) >= 0 or restore.awaiting(snap, bound) == false then
                            return false, "premise: the strike is worth it or no heal is awaited"
                        end
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "DEFEND",
                            string.format("kind=%s task=%s key=%s", tostring(pick and pick.kind),
                                tostring(pick and pick.task),
                                tostring(pick and pick.key))
                    end),
                    case("a fighter under blows does not wait for a heal its poet's mana cannot cover", function()
                        local snap, bound = recorded("fighter_awaits_dry_healer")
                        local crew        = require("brain.policies.escort").present(snap, bound)
                        local pick        = decide.choose(snap, bound, nil, nil)
                        return crew ~= nil and crew.stock < snap.self.max_hp - snap.self.hp and pick ~= nil and (pick.kind ~= ACTION.HOLD or (pick.pause or 0) > 0),
                            string.format("kind=%s task=%s item=%s pause=%s hp=%s stock=%s", tostring(pick and pick.kind),
                                tostring(pick and pick.task), tostring(pick and pick.item), tostring(pick and pick.pause),
                                tostring(snap.self.hp), tostring(crew and crew.stock))
                    end),
                    case("a poet short of mana charges among skeletons even when the charge leaves less than the next volley", function()
                        local snap, bound = recorded("charge_under_attack")
                        snap.self.hp, snap.self.mp = math.floor(battle.burst(snap) * 2.5), 204
                        local drinks = {}
                        for _, item in ipairs(driver.stocked(snap.bag.capacity).items) do
                            if item.name == "동동주" or item.name == "홍주" then
                                table.insert(drinks, item)
                            end
                        end
                        snap.bag = { items = drinks, used = #drinks, capacity = snap.bag.capacity }
                        data.trace = true
                        decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        return string.find(path, "drink", 1, true) == nil,
                            path .. " charged=" .. recovery.charged(snap) .. " burst=" .. battle.burst(snap)
                    end),
                    case("watch: waiting while a crewmate walks toward us is not idle", function()
                        local snap, bound       = apart_floors("warrior63", "poet65", { task = "FIELD" })
                        local fired             = {}
                        local dog               = require("sim.hooks")
                        local actor             = {
                            clock = 0,
                            me = { stats = { kills = 1, exp = 0 } },
                            session = { actors = {} },
                            fire = function(_, rule) fired[rule] = true end
                        }
                        actor.session.actors[1] = actor
                        for index = 1, 10 do
                            actor.clock = index * 10000
                            local mate = setmetatable({ world = { map = snap.party[1].world.map, x = index, y = index } },
                                { __index = snap.party[1] })
                            local moment = setmetatable({ party = { mate } }, { __index = snap })
                            dog.check(actor, moment, bound, { task = "FIELD", kind = ACTION.HOLD }, "x>lead_gate")
                        end
                        return fired.idle == nil, "idle fired"
                    end),
                    case("leader fighting on its own floor still goes back for a stuck member", function()
                        local snap, bound = apart_floors("warrior63", "poet65", { task = "FIELD", pinned = true })
                        snap.self.struck = 0
                        snap.record.memory.spot = { map = snap.world.map, x = snap.world.x, y = snap.world.y, at = 0 }
                        data.trace = true
                        local decision = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        local dest = decision ~= nil and decision.dest or {}
                        local member = snap.party[1]
                        return string.find(path, "rally", 1, true) ~= nil and (dest.map == member.world.map or (dest.maps or {})[1] == member.world.map),
                            path .. " dest=" .. tostring(dest.map or (dest.maps or {})[1])
                    end),
                    case("grouped bot does not leave a crewmate who is fighting", function()
                        local snap, bound = recorded("alone_fighter_dies")
                        snap.self.hp = snap.self.max_hp
                        snap.world.mobs = {}
                        snap.self.struck = nil
                        snap.party[1].task = "DEFEND"
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick == nil or (pick.task ~= "SUPPLY" and pick.task ~= "OUTFIT" and pick.task ~= "SELL"),
                            tostring(pick and pick.task)
                    end),
                    case("ground fled twice also rules out grounds at least as dangerous", function()
                        local g = require("brain.policies.ground")
                        local snap, bound = recorded("rogue_no_food")
                        snap.record.memory.commit, snap.record.memory.solo, snap.record.memory.aim = nil, nil, nil
                        local first = g.choose(snap, bound)
                        local again, rebound = recorded("rogue_no_food")
                        again.record.memory.commit, again.record.memory.solo, again.record.memory.aim = nil, nil, nil
                        again.record.memory.fled = {
                            ["r:" .. g.roster_of(first.floors[1].map)] = {
                                power = require("brain.policies.danger").power(again),
                                at = 0,
                                strikes = 2,
                                map = first
                                    .floors[1].map
                            }
                        }
                        local second = g.choose(again, rebound)
                        local function worst(plan)
                            local most = 0
                            for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
                                most = math.max(most, floor.peak or 0)
                            end
                            return most
                        end
                        return second ~= nil and worst(second) < worst(first),
                            tostring(first.name) .. ":" .. worst(first) .. " -> " .. tostring(second and second.name) .. ":" .. worst(second)
                    end),
                    case("fighter close to two volleys eats instead of fleeing when food is at hand", function()
                        local snap, bound = recorded("rogue_no_food")
                        snap.bag = driver.stocked(snap.bag.capacity)
                        local burst = battle.burst(snap)
                        if burst <= 0 then
                            return false, "premise: no attacker"
                        end
                        snap.self.hp = math.floor(1.3 * burst)
                        snap.self.struck = 0
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task ~= "ESCAPE",
                            tostring(pick and pick.task) .. " hp=" .. snap.self.hp .. " burst=" .. burst
                    end),
                    case("leader whose old walk failed still fetches a rooted member", function()
                        local snap, bound = recorded("leader_ignores_rooted_member")
                        snap.buffs = buffed(snap)
                        snap.world.mobs = {}
                        snap.self.struck = nil
                        snap.party[1].heading = nil
                        data.trace = true
                        local decision = decide.choose(snap, bound, nil, nil)
                        local rows = decide.offers[snap.self.name] or {}
                        local path = rows[1] ~= nil and rows[1].path or ""
                        local dest = decision ~= nil and decision.dest or {}
                        local member = snap.party[1]
                        return string.find(path, "rally", 1, true) ~= nil and (dest.map == member.world.map or (dest.maps or {})[1] == member.world.map),
                            path .. " dest=" .. tostring(dest.map or (dest.maps or {})[1])
                    end),
                    case("moving to the next floor keeps how the bot came into the ground", function()
                        local snap, bound = recorded("rogue_out_of_supplies")
                        snap.record.memory.entry = { roster = "other", ready = true, at = 5 }
                        snap.self.hp, snap.self.mp = 1, 0
                        local moved, entry = decide.entered(snap, bound)
                        return moved and entry ~= nil and entry.ready == true and entry.at == 5,
                            tostring(entry and entry.ready)
                    end),
                    case("group avoids a ground a member gave up on", function()
                        local g = require("brain.policies.ground")
                        local snap, bound = recorded("poet_fights_apart")
                        local first = g.choose(snap, bound)
                        if first == nil then
                            return false, "premise: no ground"
                        end
                        local again, rebound = recorded("poet_fights_apart")
                        local member = require("brain.policies.escort").member(again.party[1])
                        again.party[1].fled = {
                            ["r:" .. g.roster_of(first.floors[1].map)] = {
                                power = require("brain.policies.danger").power(member),
                                at = 0,
                                strikes = 2,
                                map = first
                                    .floors[1].map
                            }
                        }
                        local crew = g.crew({ require("brain.policies.escort").member(again.party[1]) }, rebound)
                        local second = g.choose(again, rebound, nil, crew)
                        return second ~= nil and g.roster_of(second.floors[1].map) ~= g.roster_of(first.floors[1].map),
                            tostring(first.name) .. " -> " .. tostring(second and second.name)
                    end),
                    case("bot walled into a pocket leaves by teleport", function()
                        local snap, bound = recorded("rogue_out_of_supplies")
                        snap.world.mobs = {}
                        snap.self.struck = nil
                        snap.self.hp, snap.self.mp = snap.self.max_hp, snap.self.max_mp
                        snap.record.memory.blocked = { at = snap.now, since = snap.now - 60000, map = snap.world.map, walls = true }
                        local pick = decide.choose(snap, bound, nil, nil)
                        return pick ~= nil and pick.task == "ESCAPE" and pick.dest ~= nil and pick.dest.urgent == true,
                            tostring(pick and pick.task)
                    end),
                    case("unreachable mob is skipped when a long range kill does not pay", function()
                        local snap, bound = state("warrior63")
                        table.insert(snap.world.mobs, mob_named("양철인형", snap.world.x + 3, snap.world.y, 201))
                        local found = battle.target(snap, walled(bound), any)
                        return found == nil, tostring(found and found.choice.key)
                    end),
                    case("ranged bot still attacks an unreachable mob when it pays", function()
                        local snap, bound = state("mage60")
                        table.insert(snap.world.mobs, mob_named("거미", snap.world.x + 3, snap.world.y, 202))
                        return battle.target(snap, walled(bound), any) ~= nil, "no target"
                    end),
                    case("a fight plan takes no less time than the casts it makes, healed or not", function()
                        local snap, bound = state("warrior63")
                        local plan        = ground.choose(snap, bound)
                        local mob         = mob_named(plan.floors[1].targets[1], snap.world.x + 1, snap.world.y, 204)
                        local cast        = combat.cast(snap)
                        local worst       = nil
                        local struck      = 0
                        for _, aid in ipairs({ 0, 0.5, 1, 2, 4 }) do
                            for step = 1, 40 do
                                local prey = {}
                                for key, entry in pairs(mob) do
                                    prey[key] = entry
                                end
                                prey.ratio   = step / 40
                                local result = combat.outcome(snap, bound, prey, nil, aid)
                                struck       = struck + ((result.spent or 0) > 0 and 1 or 0)
                                if result.time + 1e-6 < result.casts * cast and worst == nil then
                                    worst = string.format("aid=%s ratio=%s time=%s casts=%s", aid, prey.ratio,
                                        result.time,
                                        result.casts)
                                end
                            end
                        end
                        return worst == nil and struck > 0, tostring(worst) .. " struck=" .. struck
                    end),
                    case("a strike paid with hp is spent on a mob only for the time it saves, and its hp counted once", function()
                        local snap, bound = state("warrior63")
                        local plan        = ground.choose(snap, bound)
                        local function fought(ratio, aid)
                            local prey = mob_named(plan.floors[1].targets[1], snap.world.x + 1, snap.world.y, 205)
                            prey.ratio = ratio
                            return combat.outcome(snap, bound, prey, nil, aid)
                        end
                        local ended = fought(1 / 40, 0.5)
                        local paid  = nil
                        for _, aid in ipairs({ 1, 2, 4, 8 }) do
                            local result = fought(1, aid)
                            paid         = paid or ((result.spent or 0) > 0 and result or nil)
                        end
                        local margin = paid ~= nil and (snap.self.hp + paid.healed - paid.taken) / snap.self.max_hp or nil
                        return (ended.spent or 0) == 0 and paid ~= nil and math.abs(paid.margin - margin) < 1e-9,
                            string.format("ended=%s paid=%s margin=%s/%s healed=%s", tostring(ended.spent),
                                tostring(paid and paid.spent), tostring(paid and paid.margin), tostring(margin),
                                tostring(paid and paid.healed))
                    end),
                    case("a rogue among foxes beside its crew values 투명 no lower than a swing still on its cooldown", function()
                        local snap, bound = recorded("rogue_cloak_foxes")
                        data.trace        = true
                        local mob         = nil
                        for _, seen in ipairs(snap.world.mobs) do
                            mob = mob or (seen.oid == 3 and seen or nil)
                        end
                        local found  = battle.choose(snap, bound, mob)
                        data.trace   = false
                        local values = {}
                        for _, entry in ipairs(found and found.rivals or {}) do
                            values[entry.key] = entry.value
                        end
                        return values["투명"] ~= nil and values.SWING ~= nil and values["투명"] >= values.SWING,
                            string.format("cloak=%s swing=%s pick=%s", tostring(values["투명"]), tostring(values.SWING),
                                tostring(found and found.key))
                    end),
                    case("a mob my walk could not reach is struck from where I stand, one my spell was refused at is not", function()
                        local function aimed(cast)
                            local snap, bound              = state("mage60")
                            local mob                      = mob_named("거미", snap.world.x + 3, snap.world.y, 203)
                            snap.world.mobs                = { mob }
                            snap.record.memory.unreachable = {
                                [tostring(mob.oid)] = { map = snap.world.map, x = mob.x, y = mob.y, at = snap.now, cast = cast }
                            }
                            return battle.target(snap, bound, any)
                        end
                        local walked                   = aimed(false)
                        local refused                  = aimed(true)
                        local snap, bound              = state("warrior63")
                        local plan                     = ground.choose(snap, bound)
                        local mob                      = mob_named(plan.floors[1].targets[1], snap.world.x + 3,
                            snap.world.y, 207)
                        snap.world.mobs                = { mob }
                        snap.self.mp                   = snap.self.max_mp - 30
                        snap.record.memory.unreachable = {
                            [tostring(mob.oid)] = { map = snap.world.map, x = mob.x, y = mob.y, at = snap.now }
                        }
                        local hitter                   = battle.target(snap, bound, any)
                        local maneuver                 = hitter ~= nil and hitter.choice.maneuver or nil
                        local shot                     = maneuver == nil or (maneuver.kind == MANEUVER.CAST and maneuver.self ~= true)
                        return walked ~= nil and walked.choice.approach ~= true and refused == nil and shot,
                            string.format("walked=%s refused=%s hitter=%s", tostring(walked and walked.choice.key),
                                tostring(refused and refused.choice.key), tostring(hitter and hitter.choice.key))
                    end),
                    case("profile drinks hold their full uses per slot", function()
                        local snap  = state("poet65")
                        local total = 0
                        for _, dose in ipairs(recovery.doses(snap, "mp")) do
                            if dose.name == "동동주" then
                                total = dose.count
                            end
                        end
                        return total >= 200 * 25, "count=" .. total
                    end),
                    case("a solo rogue spends no hp on a spell its ambush outpaces even with food in the bag", function()
                        local snap, bound = captured("sim1_91")
                        local result      = combat.outcome(snap, bound, mob_named("이쁘니인어", 11, 10, 77))
                        return (result.spent or 0) == 0 and recovery.refilling(snap, "hp") > 0,
                            string.format("spent=%s casts=%s", tostring(result.spent), tostring(result.casts))
                    end),
                    case("the fight model plans no spell paid with hp", function()
                        local options = {
                            offense = {
                                { name = "bled", damage = 120, hp = -120, mp = 0 },
                                { name = "paid", damage = 300, hp = 0, mp = 30 }
                            },
                            heal = {},
                            strike = {}
                        }
                        local kept    = combat.bloodless(options).offense
                        return #kept == 1 and kept[1].name == "paid", "kept=" .. #kept
                    end),
                    case("a walk past a slower mob that kills in one blow is not free three tiles off", function()
                        local danger      = require("brain.policies.danger")
                        local snap, bound = state("rogue92")
                        local mob         = mob_named("황담비", snap.world.x + 3, snap.world.y, 101)
                        local near        = danger.passing(snap, bound, mob, 3, 4000)
                        local far         = danger.passing(snap, bound, mob, 9, 4000)
                        return near > 0.5 and far == 0, string.format("near=%.3f far=%.3f", near, far)
                    end),
                    case("a mob known to bear nothing is not fought as one whose debuffs nobody knows", function()
                        local snap, bound = state("poet65")
                        local function doll(changes)
                            local mob = mob_named("양철인형", snap.world.x + 1, snap.world.y, 101)
                            for key, value in pairs(changes) do
                                mob[key] = value
                            end
                            return mob
                        end
                        local bare     = combat.outcome(snap, bound, doll({ applied = {} }))
                        local unknown  = combat.outcome(snap, bound, doll({}))
                        local assisted = combat.outcome(snap, bound, doll({ assist = { ["혼마술"] = true } }))
                        local again    = combat.outcome(snap, bound, doll({ assist = { ["혼마술"] = true } }))
                        return unknown.casts > bare.casts and again == assisted,
                            string.format("casts=%d/%d shared=%s", bare.casts, unknown.casts,
                                tostring(again == assisted))
                    end),
                    case("a run-away mob comes on sight and hits back until it flees", function()
                        local danger      = require("brain.policies.danger")
                        local snap, bound = captured("sim1_91")
                        local mob         = mob_named("이쁘니인어", 11, 10, 77)
                        local fleeing     = mob_named("이쁘니인어", 11, 10, 78)
                        fleeing.ratio     = 0.1
                        local result      = combat.outcome(snap, bound, mob)
                        local general     = mob_named("인어장군", 12, 10, 79)
                        return
                            combat.hits(mob) and combat.seeks(mob) and result.taken > (result.spent or 0) and math.abs(combat.striking(mob) - 0.8) < 1e-9 and
                            combat.striking(fleeing) == 0 and danger.hostile(snap, bound, general),
                            string.format("taken=%s spent=%s striking=%s fleeing=%s hostile=%s", tostring(result.taken),
                                tostring(result.spent), combat.striking(mob), combat.striking(fleeing),
                                tostring(danger.hostile(snap, bound, general)))
                    end),
                    function()
                        return scene("pair enters from the gate together", { "warrior63", "poet65" }, {
                            goal = "entered",
                            sparse = 0,
                        })
                    end,
                    function()
                        return scene("pair moves to the next floor with no prey left", { "rogue50", "poet65" }, {
                            goal = "advanced",
                            sparse = 0,
                            arrange = function(_, here)
                                return { here, here }
                            end,
                        })
                    end,
                    function()
                        return scene("trio moves to the next floor without bouncing",
                            { "warrior63", "rogue50", "poet65" }, {
                                goal = "advanced",
                                sparse = 0,
                                arrange = function(_, here)
                                    return { here, here, here }
                                end,
                            })
                    end,
                    function()
                        return scene("trio does not bounce while one member is rooted",
                            { "warrior63", "rogue50", "poet65" }, {
                                goal = "advanced",
                                sparse = 0,
                                rooted = { [2] = { from = 0, to = 45000 } },
                                arrange = function(_, here)
                                    return { here, here, here }
                                end,
                            })
                    end,
                    function()
                        local list, brain_ = shared()
                        local snap = suite.profile(list, "warrior63", 100000, brain_)
                        snap.bag = { items = {}, used = 0, capacity = snap.bag.capacity }
                        local alarm = os.tmpname()
                        local settings = setmetatable({
                            seed = 1,
                            output = NULL,
                            guard = true,
                            halt = true,
                            stall = 30000,
                            bounce = 1000,
                            scenes = alarm,
                            drops = false,
                            duration = 60000,
                            arrange = function(_, here)
                                return { here }
                            end,
                        }, { __index = roster.team })
                        local _, session = driver.team(brain_,
                            { { profile = snap, overrides = { hp = 1, mp = 0 }, rooted = { from = 0, to = 60000 } } },
                            settings, {})
                        local file = io.open(alarm, "r")
                        local text = file ~= nil and file:read("a") or ""
                        if file ~= nil then
                            file:close()
                        end
                        os.remove(alarm)
                        return report("death raises the alarm", string.find(text, "died", 1, true) ~= nil,
                            tostring(session.verdict) .. " dead=" .. tostring(session.actors[1].me.dead) .. " t=" .. session.clock)
                    end,
                    function()
                        return scene("group ends up together when a member is stuck on another floor",
                            { "rogue50", "poet65" }, {
                                goal = "reunited",
                                seconds = 120,
                                rooted = { [2] = { from = 0, to = 30000 } },
                                arrange = function(planned, here)
                                    return { here, { map = planned.floors[2].map } }
                                end,
                            })
                    end,
                    function()
                        return scene("leader does not bounce through a door on the way to the gate",
                            { "warrior63", "poet65" }, {
                                goal = "entered",
                                sparse = 0,
                                ground = { bundle = "졸본해골굴" },
                                arrange = function()
                                    return { { map = 22, x = 1, y = 107 }, { map = 3180, x = 28, y = 14 } }
                                end,
                            })
                    end,
                    function()
                        return scene("pair that jumps across its hub to the door goes in once, together",
                            { "warrior99", "poet99" }, {
                                goal = "entered",
                                sparse = 0,
                                seconds = 120,
                                ground = { bundle = "고균도절벽" },
                                arrange = function()
                                    return { { map = 1596, x = 6, y = 114 }, { map = 1596, x = 7, y = 114 } }
                                end,
                                check = function(session)
                                    local once, jumped, counts = true, false, {}
                                    for _, actor in ipairs(session.actors) do
                                        local hub, floor = 0, 0
                                        for _, visit in ipairs(actor.visits) do
                                            hub   = hub + (visit.map == 1596 and 1 or 0)
                                            floor = floor + (visit.map == 1856 and 1 or 0)
                                        end
                                        once   = once and floor == 1
                                        jumped = jumped or hub > 1
                                        table.insert(counts, string.format("%s hub=%d floor=%d",
                                            tostring(actor.base.self.name), hub, floor))
                                    end
                                    return once and jumped, table.concat(counts, " ")
                                end,
                            })
                    end,
                    function()
                        return scene("team sent to a forced ground starts at that ground's gate",
                            { "warrior63", "poet65" }, {
                                goal = "entered",
                                sparse = 0,
                                seconds = 30,
                                ground = { bundle = "국내성흉가" },
                            })
                    end,
                    function()
                        return scene("crew with gear to buy still follows to the next floor", { "warrior63", "poet65" },
                            {
                                goal = "advanced",
                                sparse = 0,
                                arrange = function(_, here)
                                    return { here, here }
                                end,
                            })
                    end,
                    function()
                        return scene("leader in a shop joins crew already on the ground", { "poet65", "warrior63" }, {
                            goal = "entered",
                            sparse = 0,
                            arrange = function(_, here)
                                return { { map = 8179, x = 3, y = 5 }, here }
                            end,
                        })
                    end,
                    function()
                        return scene("crew with no route to each other still reach the ground", { "rogue50", "poet65" },
                            {
                                goal = "entered",
                                sparse = 0,
                                arrange = function()
                                    return { { map = 8153, x = 13, y = 5 }, { map = 8151, x = 12, y = 8 } }
                                end,
                            })
                    end,
                    function()
                        return scene("group forms and picks a ground", { "warrior63", "poet65" }, {
                            goal = "formed",
                            sparse = 0,
                            ground = { form = true, map = 22 },
                            seconds = 30,
                        })
                    end,
                    function()
                        return scene("group buys supplies before entering", { "warrior63", "poet65" }, {
                            goal = "supplied",
                            sparse = 0,
                            bare = true,
                            ground = { form = true, map = 22 },
                            seconds = 300,
                        })
                    end,
                },
            },
        },
    },
}
