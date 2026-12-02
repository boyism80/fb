local decide        = require("brain.decide")
local teleports     = require("brain.data.teleport")
local shops         = require("brain.data.shops")
local serialize     = require("sim.serialize")
local moments       = require("sim.moments")
local rules         = require("sim.world.rules")
local hooks         = require("sim.hooks")
local hunting       = require("brain.data.hunting")
local learning      = require("brain.data.learning")
local ground_policy = require("brain.policies.ground")
local go            = require("brain.trees.go")
local battle        = require("brain.policies.battle")
local combat        = require("brain.data.combat")
local growth        = require("brain.data.growth")
local items         = require("brain.data.items")
local danger        = require("brain.policies.danger")
local escort        = require("brain.policies.escort")
local ground        = require("brain.policies.ground")
local party         = require("brain.policies.party")
local raise         = require("brain.policies.raise")
local recovery      = require("brain.policies.recovery")
local supply        = require("brain.tasks.supply")
local fight         = require("brain.policies.combat")
local value         = require("brain.policies.value")
local travel        = require("brain.policies.travel")
local traffic       = require("brain.policies.traffic")
local facts         = require("sim.facts")
local engine        = require("sim.world.engine")
local json          = require("sim.world.json")
local town          = require("sim.world.town")
local spells        = require("sim.world.spells")
local why           = require("sim.world.why")
local magic         = require("brain.data.spells")

local M = {}

local LIMIT  = 80
local OIDS   = 1000000
local PING   = 5000
local ASKED  = 0.2
local SCREEN = { width = 2 * combat.sight.x + 1, height = 2 * combat.sight.y + 1 }

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, entry in pairs(value) do
        result[key] = copy(entry)
    end
    return result
end

local function detached(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] ~= nil then
        return seen[value]
    end
    local result = {}
    seen[value]  = result
    for key, entry in pairs(value) do
        result[key] = detached(entry, seen)
    end
    return setmetatable(result, getmetatable(value))
end

local function cached_module(name)
    return name:sub(1, 6) == "brain." and name:sub(1, 11) ~= "brain.data."
end

local function cold_choose(snap, bound)
    local saved = {}
    for name, module in pairs(package.loaded) do
        if cached_module(name) then
            saved[name], package.loaded[name] = module, nil
        end
    end
    local ok, result = pcall(function()
        return require("brain.decide").choose(snap, bound, nil, nil)
    end)
    for name in pairs(package.loaded) do
        if cached_module(name) then
            package.loaded[name] = nil
        end
    end
    for name, module in pairs(saved) do
        package.loaded[name] = module
    end
    if ok == false then
        error(result, 0)
    end
    return result
end

local function described(decision)
    if decision == nil then
        return "none"
    end
    local dest = decision.dest or {}
    return table.concat({ tostring(decision.task), tostring(decision.kind), tostring(decision.key), tostring(decision.slot),
        tostring(decision.item), tostring(decision.oid), tostring(dest.map), tostring(dest.x), tostring(dest.y),
        tostring(dest.range), table.concat(dest.maps or {}, ",") }, "|")
end

local Session = {}
Session.__index = Session

local Actor = {}
Actor.__index = Actor
M.Actor = Actor

function Session:emit(actor, record)
    record.bot  = actor.base.self.name
    record.t    = self.clock
    record.seed = self.seed
    self.output:write(json.encode(record), "\n")
end

function Session:world(map)
    local world = self.worlds[map]
    if world ~= nil then
        world:advance(self.clock - world.now)
        return world
    end
    local grid = self.mind:grid(map)
    if grid == nil then
        return nil
    end
    world = engine.new({
        map = map,
        grid = grid,
        seed = self.seed * 7919 + map,
        rezen_multiplier = self.options.rezen_multiplier,
        placed = self.options.placed,
        sparse = self.options.sparse,
        exp_multiplier = self.options.exp_multiplier,
        exp_limit = self.options.exp_limit,
        drops = self.options.drops,
    })
    world.share = function(killer, exp)
        self:share(world, killer, exp)
    end
    world.group = function(life)
        local owner = self.owners[life]
        local group = owner ~= nil and self:group(owner) or nil
        if group == nil then
            return nil
        end
        local function ordered()
            local found = {}
            for member in pairs(group.members) do
                table.insert(found, member)
            end
            table.sort(found, function(left, right)
                if (left == group.leader) ~= (right == group.leader) then
                    return left == group.leader
                end
                return left.me.label < right.me.label
            end)
            return found
        end
        return {
            members = function()
                local names = {}
                for _, member in ipairs(ordered()) do
                    table.insert(names, member.me.label)
                end
                return names
            end,
            nears = function(_, _, point)
                local found = {}
                for _, member in ipairs(ordered()) do
                    local me = member.me
                    if member.active == world and me.dead == false and math.abs(me.x // SCREEN.width - point[1] // SCREEN.width) <= 1 and math.abs(me.y // SCREEN.height - point[2] // SCREEN.height) <= 1 then
                        table.insert(found, me.facade)
                    end
                end
                return found
            end,
        }
    end
    world:advance(self.clock)
    self.worlds[map] = world
    return world
end

function Session:group(actor)
    for _, group in ipairs(self.groups) do
        if group.members[actor] then
            return group
        end
    end
    return nil
end

function Session:share(world, killer, exp)
    local owner = self.owners[killer]
    local group = owner ~= nil and self:group(owner) or nil
    if group == nil then
        world:award(killer, exp)
        return
    end
    local nears = {}
    local poet  = false
    for member in pairs(group.members) do
        if member.me.dead == false and member.active == world then
            table.insert(nears, member.me)
            poet = poet or member.base.self.class == "POET"
        end
    end
    if #nears == 0 then
        world:award(killer, exp)
        return
    end
    local bonus = #nears > 1 and poet and exp * (combat.group.bonus.POET or 0) or 0
    local each  = math.floor((exp + bonus) / #nears)
    for _, member in ipairs(nears) do
        world:award(member, each)
    end
end

function Session:roster(actor)
    local found = {}
    for _, other in ipairs(self.actors) do
        if other ~= actor and self.profiles[other] ~= nil then
            table.insert(found, { name = other.base.self.name, profile = self.profiles[other] })
        end
    end
    return found
end

function Session:find(name)
    for _, actor in ipairs(self.actors) do
        if actor.base.self.name == name then
            return actor
        end
    end
    return nil
end

function Session:advance(to)
    for _, world in pairs(self.worlds) do
        if next(world.characters) ~= nil and world.now < to then
            world:advance(to - world.now)
        end
    end
    self.clock = to
end

local function bundle_of(session)
    local name = nil
    for _, actor in ipairs(session.actors) do
        name = name or actor.memory.commit
    end
    name = name or (session.planned ~= nil and session.planned.name or nil)
    for _, entry in ipairs(hunting.bundles) do
        if entry.name == name then
            return entry
        end
    end
    return nil
end

local function all_on(session, accept)
    local bundle = bundle_of(session)
    if bundle == nil then
        return false
    end
    for _, actor in ipairs(session.actors) do
        local found = false
        for index, floor in ipairs(bundle.floors) do
            found = found or (floor.map == actor.active.map.id and accept(index))
        end
        if found == false or actor.transit then
            return false
        end
    end
    return true
end

M.goals = {
    entered = function(session)
        return all_on(session, function(index)
            return index == 1
        end)
    end,
    advanced = function(session)
        return all_on(session, function(index)
            return index > 1
        end)
    end,
    supplied = function(session)
        for _, actor in ipairs(session.actors) do
            local stocked = false
            for _, item in ipairs(actor.bag.items) do
                stocked = stocked or (item.name == "동동주" and item.count > 0)
            end
            if stocked == false then
                return false
            end
        end
        return all_on(session, function()
            return true
        end)
    end,
    reunited = function(session)
        local map = nil
        for _, actor in ipairs(session.actors) do
            if actor.transit or (map ~= nil and actor.active.map.id ~= map) then
                return false
            end
            map = actor.active.map.id
        end
        return true
    end,
    formed = function(session)
        local group = session.actors[1] ~= nil and session:group(session.actors[1]) or nil
        if group == nil or bundle_of(session) == nil then
            return false
        end
        for _, actor in ipairs(session.actors) do
            if group.members[actor] ~= true then
                return false
            end
        end
        return true
    end,
}

function Session:run()
    while true do
        if self.halted then
            return
        end
        local actor = nil
        for _, candidate in ipairs(self.actors) do
            if candidate.finished == false and (actor == nil or candidate.wake < actor.wake) then
                actor = candidate
            end
        end
        if actor == nil then
            return
        end
        self:advance(actor.wake)
        actor.clock = self.clock
        local ok, duration = coroutine.resume(actor.co)
        while ok and type(duration) == "table" and coroutine.status(actor.co) ~= "dead" do
            ok, duration = coroutine.resume(actor.co, table.unpack({ duration.call() }))
        end
        if ok == false then
            error(debug.traceback(actor.co, tostring(duration)), 0)
        end
        if coroutine.status(actor.co) == "dead" then
            actor.finished = true
        else
            actor.wake = self.clock + math.max(duration or 0, 1)
        end
        local profile = self.profiles[actor]
        if actor.me.dead and profile ~= nil and profile.self ~= nil and profile.self.ghost ~= true then
            local ghost = {}
            for key, value in pairs(profile.self) do
                ghost[key] = value
            end
            ghost.ghost, ghost.hp = true, 0
            profile.self          = ghost
            profile.fallen        = { map = actor.active.map.id, at = self.clock }
        end
        if actor.me.dead == false then
            actor.mourned = nil
        elseif actor.mourned ~= true then
            actor.mourned = true
            if actor.options.guard then
                hooks.event(actor, "death")
            end
        end
        if self.goal ~= nil and self.halted ~= true and self.goal(self) then
            self.verdict = "PASS"
            self.halted  = true
        end
    end
end

function Actor:fire(name, hook, context, problem)
    local session = self.session
    local options = self.options
    local label   = string.gsub(name, "[^%w_]", "_")
    local bot     = string.gsub(self.base.self.name or "", "[^%w_]", "_")
    if hook.fails then
        session.verdict = "VIOLATION " .. name
    end
    session.fired            = session.fired or {}
    session.fired[hook.name] = (session.fired[hook.name] or 0) + 1
    self.dumped              = self.dumped or {}
    local stem               = options.scenes ~= nil and self.seen_snap ~= nil and self.dumped[name] == nil and options.scenes .. "." .. label .. "." .. bot or nil
    if stem ~= nil then
        self.dumped[name] = true
        serialize.dump(stem .. ".lua", self.seen_snap)
        moments.spill(self, stem .. ".moments")
        for _, other in ipairs(session.actors) do
            local mate = string.gsub(other.base.self.name or "", "[^%w_]", "_")
            if other ~= self then
                moments.spill(other, stem .. ".crew." .. mate .. ".moments")
            end
            if other ~= self and other.seen_snap ~= nil then
                serialize.dump(stem .. ".crew." .. mate .. ".lua", other.seen_snap)
            end
        end
    end
    local stop = hook.stop or (hook.fails and options.halt == true and "run" or nil)
    if stop ~= nil then
        session.halted = true
    end
    if stop == "run" and options.stop ~= nil then
        io.open(options.stop, "w"):close()
    end
    local rows = decide.offers[self.base.self.name or ""] or {}
    if options.scenes ~= nil and session.fired[hook.name] <= hooks.SCENES then
        local map   = self.active.map
        local tiles = {}
        for y = self.me.y - combat.sight.y, self.me.y + combat.sight.y do
            local row = {}
            for x = self.me.x - combat.sight.x, self.me.x + combat.sight.x do
                table.insert(row,
                    (map:inside(x, y) == false or map:open(x, y) == false) and "#" or map:warped(x, y) and "W" or ".")
            end
            table.insert(tiles, table.concat(row))
        end
        local mobs = {}
        for _, mob in pairs(self.active.mobs) do
            if math.abs(mob.x - self.me.x) <= combat.sight.x and math.abs(mob.y - self.me.y) <= combat.sight.y then
                table.insert(mobs, { oid = mob.oid, name = mob.data.name, x = mob.x, y = mob.y })
            end
        end
        local crew = {}
        for _, other in ipairs(session.actors) do
            if other ~= self then
                table.insert(crew, {
                    name = other.base.self.name,
                    class = other.base.self.class,
                    map = other.active.map.id,
                    x = other.me.x,
                    y = other.me.y,
                    hp = other.me.hp,
                    mp = other.me.mp,
                    dead = other.me.dead == true,
                    task = other.performing,
                    recent = other.recent,
                })
            end
        end
        local offers = {}
        for index = 1, math.min(#rows, hooks.OFFERS) do
            table.insert(offers,
                {
                    path = rows[index].path,
                    task = rows[index].task,
                    action = rows[index].action,
                    value = rows[index]
                        .value
                })
        end
        session.scenes = (session.scenes or 0) + 1
        local file     = io.open(options.scenes, "a")
        file:write(json.encode({
            id = tostring(options.tag) .. "." .. tostring(session.scenes),
            rule = name,
            hook = hook.name,
            error = problem,
            fails = hook.fails == true,
            stop = stop,
            scene = options.scene or "solo",
            seed = session.seed,
            asked = options.seed_base,
            tag = options.tag,
            bot = self.base.self.name,
            class = self.base.self.class,
            level = self.base.self.level,
            t = self.clock,
            map = map.id,
            x = self.me.x,
            y = self.me.y,
            hp = self.me.hp,
            mp = self.me.mp,
            tiles = { x = self.me.x - combat.sight.x, y = self.me.y - combat.sight.y, rows = tiles },
            mobs = mobs,
            crew = crew,
            recent = self.recent,
            broken = rules.open(self),
            offers = offers,
            task = rows[1] ~= nil and rows[1].task or nil,
            path = rows[1] ~= nil and rows[1].path or nil,
            moments = stem ~= nil and stem .. ".moments" or nil,
            snapshot = stem ~= nil and stem .. ".lua" or nil,
        }), "\n")
        file:close()
    end
    if options.fired ~= nil then
        options.fired(name, self.base.self.name)
    end
    self:emit({
        kind = hook.fails and "violation" or "hook",
        rule = name,
        map = self.active.map.id,
        x = self.me.x,
        y = self.me.y,
        hp = self.me.hp,
        mp = self.me.mp,
        offers = rows,
    })
end

function Actor:watch(snap, bound, decision)
    local wall = os.clock()
    if self.options.stop ~= nil and wall - (self.session.asked_at or -ASKED) >= ASKED then
        self.session.asked_at = wall
        local asked           = io.open(self.options.stop, "rb")
        if asked ~= nil then
            asked:close()
            self.session.halted = true
        end
        local added = self.options.added ~= nil and io.open(self.options.added, "rb") or nil
        local text  = added ~= nil and added:read("a") or nil
        if added ~= nil then
            added:close()
        end
        if text ~= self.session.added then
            local ok, list = pcall(json.read, self.options.added)
            if ok and (text == nil or type(list) == "table") then
                self.session.added = text
                self.session.hooks = hooks.build(self.options.wanted, list)
                if self.session.hooked ~= nil then
                    self.session.hooked.off = {}
                end
            end
        end
    end
    if self.options.guard ~= true then
        return
    end
    self.seen_snap = snap
    if self.options.scenes ~= nil and self.clock >= (self.session.reported_at or 60000) then
        self.session.reported_at = self.clock + 60000
        if self.options.passed ~= nil then
            self.options.passed(self.clock)
        end
        local total = 0
        for _, actor in ipairs(self.session.actors) do
            total = total + (actor.me.stats.exp or 0)
        end
        local file = io.open(self.options.scenes .. ".exp", "a")
        file:write(json.encode({ scene = self.options.scene or "solo", seed = self.session.seed, t = self.clock, exp = total }),
            "\n")
        file:close()
    end
    self.recent = self.recent or {}
    local rows = decide.offers[self.base.self.name or ""] or {}
    table.insert(self.recent, string.format("%.1f %s(%s,%s) hp=%s mp=%s %s %s %s", self.clock / 1000, self.active.map.id,
        self.me.x, self.me.y, self.me.hp, self.me.mp, tostring(decision ~= nil and decision.task or nil),
        tostring(decision ~= nil and (decision.key or decision.text or decision.kind) or nil),
        string.sub(tostring(rows[1] ~= nil and rows[1].path or ""), -44)))
    if #self.recent > 16 then
        table.remove(self.recent, 1)
    end
    hooks.check(self, snap, bound, decision, rows[1] ~= nil and rows[1].path or nil)
    rules.check(self, snap, decision)
end

function Actor:emit(record)
    self.session:emit(self, record)
end

function Actor:main(call)
    if coroutine.running() == self.co then
        return coroutine.yield({ call = call })
    end
    return call()
end

function Actor:advance(duration)
    coroutine.yield(duration)
    self.clock = self.session.clock
end

local hosts = nil

local function hosted(map)
    if hosts == nil then
        hosts = {}
        for _, span in ipairs(require("sim.data.map_hosts")) do
            for id = span[1], span[2] do
                hosts[id] = span[3]
            end
        end
    end
    return hosts[map]
end

local function vacancies(world, joined, x, y)
    local spots   = {}
    local closest = math.huge
    for row = 0, world.map.height - 1 do
        for column = 0, world.map.width - 1 do
            if world.map:vacant(column, row) and joined[world.map:index(column, row)] ~= false then
                local distance = x ~= nil and math.abs(column - x) + math.abs(row - y) or 0
                if distance < closest then
                    spots   = {}
                    closest = distance
                end
                if distance == closest then
                    table.insert(spots, { column, row })
                end
            end
        end
    end
    return spots
end

function Actor:enter(map, x, y)
    self.trail = self.trail or {}
    table.insert(self.trail,
        string.format("%.1f -> %s(%s,%s) %s", self.clock / 1000, tostring(map), tostring(x), tostring(y),
            tostring(self.recent ~= nil and self.recent[#self.recent] or "")))
    if #self.trail > 12 then
        table.remove(self.trail, 1)
    end
    local world = self:main(function()
        return self.session:world(map)
    end)
    if world == nil then
        return false
    end
    local joined = {}
    local landed = x ~= nil
    if x == nil then
        self:main(function()
            local door = self:arrival(map)
            local zone = door ~= nil and self.mind:region(map, door.x, door.y) or 0
            if zone == 0 then
                x, y = door ~= nil and door.x or nil, door ~= nil and door.y or nil
                return
            end
            for row = 0, world.map.height - 1 do
                for column = 0, world.map.width - 1 do
                    joined[world.map:index(column, row)] = self.mind:region(map, column, row) == zone
                end
            end
        end)
    end
    local spots = landed and world.map:open(x, y) and { { x, y } } or vacancies(world, joined, x, y)
    if #spots == 0 then
        return false
    end
    if self.active ~= nil then
        self.active:remove(self.me)
    end
    local spot    = spots[math.random(1, #spots)]
    self.me.world = world
    world:place(self.me, spot[1], spot[2])
    self.active = world
    self:publish()
    table.insert(self.visits, { map = map, t = self.clock })
    local stats = self.me.stats
    self.stay   = {
        map = map,
        started = self.clock,
        kills = stats.kills,
        exp = self.me.exp,
        taken = stats.taken,
        swings = stats.swings,
        hits = stats.hits
    }
    return true
end

function Actor:leave(result)
    local stay = self.stay
    if stay == nil then
        return
    end
    local stats = self.me.stats
    self:emit({
        kind = "stay",
        result = result,
        map = stay.map,
        level = self.base.self.level,
        class = self.base.self.class,
        crew = self.session:group(self) ~= nil,
        forecast = self.occupied[stay.map],
        actual = {
            time = self.clock - stay.started,
            kills = stats.kills - stay.kills,
            exp = self.me.exp - stay.exp,
            taken = stats.taken - stay.taken,
            swings = stats.swings - stay.swings,
            hits = stats.hits - stay.hits,
            died = self.me.dead or (self.deaths or 0) > 0,
            deaths = self.deaths or 0,
            raises = self.raises or 0,
        },
    })
    self.stay = nil
end

function Actor:visible()
    local found = {}
    local world = self.active
    for _, mob in pairs(world.mobs) do
        if world.map:sight(self.me, mob) then
            local entry = copy(mob.data)
            entry.drops = nil
            entry.oid   = mob.oid
            entry.id    = mob.data.id
            entry.name  = mob.data.name
            entry.x     = mob.x
            entry.y     = mob.y
            entry.ratio = mob.hp / mob.max_hp
            entry.acted = mob.acted
            table.insert(found, entry)
        end
    end
    table.sort(found, function(left, right)
        return left.oid < right.oid
    end)
    return found
end

function Actor:filled()
    local found = {}
    local world = self.active
    local crew  = { [self.me] = true }
    local group = self.session:group(self)
    for member in pairs(group ~= nil and group.members or {}) do
        crew[member.me] = true
    end
    for object in pairs(world.map.objects) do
        if crew[object] == nil and world.map:sight(self.me, object) then
            table.insert(found, { x = object.x, y = object.y })
        end
    end
    table.sort(found, function(left, right)
        return left.y < right.y or left.y == right.y and left.x < right.x
    end)
    return found
end

function Actor:piles()
    local found = {}
    for _, pile in pairs(self.active.piles or {}) do
        if self.active.map:sight(self.me, pile) then
            table.insert(found, { oid = pile.oid, x = pile.x, y = pile.y, names = pile.names })
        end
    end
    return found
end

function Actor:pick(oids)
    local picked = false
    for _, oid in ipairs(oids or {}) do
        local pile = (self.active.piles or {})[oid]
        if pile ~= nil and pile.x == self.me.x and pile.y == self.me.y and town.gather(self.bag, pile.names[1], pile.count, pile.capacity) then
            self.active.piles[oid] = nil
            picked = true
        end
    end
    if picked == false then
        local stuck = {}
        for _, oid in ipairs(oids or {}) do
            stuck[tostring(oid)] = true
        end
        for key in pairs(self.memory.stuck or {}) do
            if (self.active.piles or {})[tonumber(key)] ~= nil then
                stuck[key] = true
            end
        end
        self.memory.stuck = stuck
    end
    return picked
end

function Actor:members()
    local group = self.session:group(self)
    local names = {}
    local found = {}
    if group == nil then
        return names, found, nil
    end
    local mates = {}
    for member in pairs(group.members) do
        if member ~= self then
            table.insert(mates, member)
        end
    end
    table.sort(mates, function(left, right)
        return left.base.self.name < right.base.self.name
    end)
    for _, member in ipairs(mates) do
        table.insert(names, member.base.self.name)
        local profile = self.session.profiles[member]
        if profile ~= nil then
            table.insert(found, profile)
        end
    end
    return names, found, group.leader.base.self.name
end

function Actor:snapshot()
    local me         = self.me
    local base       = self.base
    base.self.level  = me.level or base.self.level
    base.self.max_hp = me.max_hp
    base.self.max_mp = me.max_mp
    local self_      = copy(base.self)
    for key, gained in pairs(me.grown or {}) do
        self_[key] = (self_[key] or 0) + gained
    end
    self_.hp       = me.hp
    self_.mp       = me.mp
    self_.exp      = me.exp
    self_.money    = self.money
    self_.ghost    = me.dead
    self_.struck   = me.struck ~= nil and self.clock - me.struck or nil
    self_.casted   = self.casted ~= nil and self.clock - self.casted or nil
    self_.swung    = self.swung ~= nil and self.clock - self.swung or nil
    self_.cloaked  = self:cloaked()
    self_.riding   = false
    self_.phydef   = me.phydef
    self_.hit      = me.hit_value
    self_.dam      = me.dam_value
    local failures = {}
    for task, record in pairs(self.failures) do
        failures[task] = {
            failures = record.failures,
            reason = record.reason,
            duration = record.duration,
            age = self.clock - record.at,
            map = record.map,
            level = record.level,
        }
    end
    local names, profiles, leader = self:members()
    return fight.cover({
        self = self_,
        buffs = self:buffs(),
        buff_left = self:buff_left(),
        spells = copy(self.spells),
        gear = copy(base.gear),
        bag = copy(self.bag),
        world = { map = self.active.map.id, no_spell = (self.active.map.option & self.active.enums.MAP_OPTION.DISABLE_SPELL) ~= 0, x = me.x, y = me.y, mobs = self:visible(), occupied = self:filled(), items = self:piles(), dialog = false, aside = {} },
        record = { failures = failures, memory = self.memory, death = self:fallen() },
        pace = {},
        now = self.clock,
        persona = base.persona or {},
        group = names,
        leader = leader,
        party = profiles,
    })
end

function Actor:fallen()
    local fell = self.fell
    if fell == nil then
        return nil
    end
    return {
        map = fell.map,
        x = fell.x,
        y = fell.y,
        age = (self.clock - fell.at) / 1000,
        items = fell.items,
        money = fell.money,
        left = 0,
    }
end

function Actor:mourn()
    local me = self.me
    if me.dead and (self.fell == nil or self.fell.raised ~= nil) then
        local items = {}
        for _, item in ipairs(self.bag.items or {}) do
            items[item.name] = (items[item.name] or 0) + (item.count or 0)
        end
        local levels = growth[self.base.self.class]
        local now    = levels ~= nil and levels[me.level or self.base.self.level] or nil
        local after  = levels ~= nil and levels[(me.level or self.base.self.level) + 1] or nil
        if now ~= nil and after ~= nil then
            me.exp = me.exp - math.min(math.max(0, me.exp - now.exp), (after.exp - now.exp) * combat.penalty.exp)
        end
        self.fell   = {
            at = me.died or self.clock,
            map = self.active.map.id,
            x = me.x,
            y = me.y,
            items = items,
            money = self.money
        }
        self.deaths = (self.deaths or 0) + 1
    elseif me.dead == false and self.fell ~= nil and self.fell.raised == nil then
        self.fell.raised = me.raised or self.clock
        self.raises      = (self.raises or 0) + 1
        self:emit({
            kind = "raised",
            source = "world",
            map = self.active.map.id,
            x = me.x,
            y = me.y,
            waited = self.fell.raised - self.fell.at,
            own = me.raiser == me.oid,
        })
    end
end

function Actor:cloaked()
    local STATE = self.active.enums.STATE
    local state = self.me.state
    return state == STATE.CLOACK or state == STATE.HALF_CLOACK or state == STATE.ADV_CLOACK
end

function Actor:buffs()
    local names = {}
    for name, timer in pairs(self.me.buffs) do
        local ends = type(timer) == "table" and timer.expires or timer
        if ends > self.clock then
            table.insert(names, name)
        end
    end
    table.sort(names)
    return names
end

function Actor:buff_left()
    local left = {}
    for _, timers in ipairs({ self.me.buffs, self.me.delays }) do
        for name, timer in pairs(timers) do
            local ends = type(timer) == "table" and timer.expires or timer
            if ends > self.clock then
                left[name] = math.max(left[name] or 0, ends - self.clock)
            end
        end
    end
    return left
end

function Actor:signature()
    local parts = { self.me.hp, self.me.mp }
    for _, mob in pairs(self.active.mobs) do
        if self.active.map:sight(self.me, mob) then
            table.insert(parts, string.format("%d:%d:%d:%d", mob.oid, mob.x, mob.y, mob.hp))
        end
    end
    for character in pairs(self.active.characters) do
        if character ~= self.me then
            table.insert(parts, string.format("c%d:%d:%d:%d:%d", character.oid, character.x, character.y,
                character.hp, character.mp or 0))
        end
    end
    local _, profiles = self:members()
    for _, profile in ipairs(profiles) do
        table.insert(parts, string.format("p%s:%d:%d:%d", tostring(profile.self.name), profile.world.map,
            profile.world.x or 0, profile.world.y or 0))
    end
    table.sort(parts, function(left, right)
        return tostring(left) < tostring(right)
    end)
    return table.concat(parts, "|", 1, #parts)
end

function Actor:wait(revisit)
    local before   = self:signature()
    local ping     = (self.clock // PING + 1) * PING
    local deadline = math.min(revisit ~= nil and self.clock + math.max(revisit, 1) or self.ends, ping)
    local fallen   = self.me.dead
    while self.clock < math.min(deadline, self.ends) and self.me.dead == fallen do
        self:advance(math.min(100, deadline - self.clock))
        if self:signature() ~= before then
            return
        end
    end
end

function Actor:open(oid, action)
    local fight = self.current
    if fight ~= nil and fight.oid ~= oid then
        self:close("SWITCHED")
        fight = nil
    end
    if fight == nil then
        local stats  = self.me.stats
        fight        = {
            oid = oid,
            mob = action.mob,
            id = action.mob_id,
            task = action.task,
            map = self.active.map.id,
            started = self.clock,
            hp = self.me.hp,
            mp = self.me.mp,
            exp = self.me.exp,
            low = self.me.hp,
            forecast = action.forecast,
            uses = {},
            events = {},
            steps = {},
            swings = stats.swings,
            hits = stats.hits,
            taken = stats.taken,
            dealt = stats.dealt,
            walk = 0,
        }
        self.current = fight
    end
end

function Actor:fight(oid, action, event)
    local fight = self.current
    if fight == nil or fight.oid ~= oid then
        return
    end
    local key           = action.key or "SWING"
    fight.uses[key]     = (fight.uses[key] or 0) + 1
    fight.events[event] = (fight.events[event] or 0) + 1
    fight.low           = math.min(fight.low, self.me.hp)
    if #fight.steps < LIMIT then
        local near = 0
        for _, mob in pairs(self.active.mobs) do
            if math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y) == 1 then
                near = near + 1
            end
        end
        table.insert(fight.steps, {
            at = self.clock - fight.started,
            key = key,
            event = event,
            hp = self.me.hp,
            mp = self.me.mp,
            near = near
        })
    end
    if event == "KILLED" then
        self:close("KILLED")
    end
end

function Actor:close(result)
    local fight = self.current
    if fight == nil then
        return
    end
    self.current = nil
    local stats  = self.me.stats
    self:emit({
        kind = "fight",
        source = "world",
        result = result,
        task = fight.task,
        oid = fight.oid,
        mob = fight.mob,
        id = fight.id,
        map = fight.map,
        level = self.base.self.level,
        class = self.base.self.class,
        crew = self.session:group(self) ~= nil,
        forecast = fight.forecast,
        actual = {
            time = self.clock - fight.started,
            hp = self.me.hp - fight.hp,
            mp = self.me.mp - fight.mp,
            exp = self.me.exp - fight.exp,
            low = fight.low,
            uses = fight.uses,
            events = fight.events,
            steps = fight.steps,
            swings = stats.swings - fight.swings,
            hits = stats.hits - fight.hits,
            taken = stats.taken - fight.taken,
            walk = fight.walk,
            dealt = stats.dealt - fight.dealt,
        },
    })
end

function Actor:face(target)
    local DIRECTION = self.active.enums.DIRECTION
    local dx, dy    = target.x - self.me.x, target.y - self.me.y
    if dx == 0 and dy == 0 then
        return
    end
    self.me.facing = dx < 0 and DIRECTION.LEFT or dx > 0 and DIRECTION.RIGHT or dy < 0 and DIRECTION.TOP or DIRECTION.BOTTOM
end

function Actor:sighted(oid)
    local world = self.active
    local mob   = world.mobs[oid]
    if mob == nil then
        return nil, world.killed[oid] and "KILLED" or "LOST"
    elseif world.map:sight(self.me, mob) == false then
        return nil, "LOST"
    end
    return mob
end

function Actor:await(oid, mob, start, guard, once)
    local ended = nil
    local waits = 0
    local watch = mob.data.speed or 0
    if math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y) > 1 and (mob.data.speed or 0) > 0 then
        local snap = self:snapshot()
        for _, view in ipairs(snap.world.mobs or {}) do
            if view.oid == oid and view.x ~= nil then
                local chaser = self:main(function()
                    return party.chaser(snap, view, snap.world)
                end)
                waits = chaser ~= nil and chaser.name == snap.self.name and math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y) - 1 or 0
            end
            if once and view.x ~= nil and (view.speed or 0) > 0 and (view.attack or "NONE") ~= "NONE" then
                watch = math.min(watch, view.speed)
            end
        end
        if once then
            watch = math.max(1, watch - self.pace.step - (self.pace.latency or 0))
        end
    end
    local coming = waits > 0
    if waits > 0 and guard ~= nil then
        self:face(guard)
    end
    while waits > 0 and self.me.dead == false do
        local x, y  = mob.x, mob.y
        local limit = self.clock + watch
        while self.clock < limit and mob.x == x and mob.y == y and self.me.dead == false and self.me.hp >= start do
            self:advance(math.min(100, limit - self.clock))
            mob, ended = self:sighted(oid)
            if mob == nil then
                return nil, ended
            end
        end
        if self.me.hp < start then
            return nil, "STRUCK"
        end
        waits = (once or (mob.x == x and mob.y == y)) and 0 or waits - 1
    end
    return mob, nil, coming
end

function Actor:engage(oid, steps, leeway, via, guard)
    local world      = self.active
    local start      = self.me.hp
    local mob, ended = self:sighted(oid)
    if mob == nil then
        return ended
    end
    local came = math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y)
    local coming = nil
    mob, ended, coming = self:await(oid, mob, start, guard, true)
    if mob == nil then
        return ended
    end
    if came > 1 and coming and math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y) ~= 1 then
        return "WAITED"
    end
    if math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y) ~= 1 then
        local goal  = { x = mob.x, y = mob.y }
        local aside = via ~= nil and (via.x ~= self.me.x or via.y ~= self.me.y) and world.map:route(self.me, function(x, y)
            return x == via.x and y == via.y
        end) or nil
        local path  = aside
        if aside == nil or #aside == 0 then
            path       = world.map:route(self.me, function(x, y)
                return math.abs(x - goal.x) + math.abs(y - goal.y) == 1
            end)
            local open = (path == nil or #path == 0 or leeway ~= nil) and world.map:route(self.me, function(x, y)
                return math.abs(x - goal.x) + math.abs(y - goal.y) == 1
            end, true) or nil
            if path == nil or #path == 0 or (leeway ~= nil and open ~= nil and #path > #open + leeway) then
                self.blocked = { walls = open == nil, x = goal.x, y = goal.y, me = { self.me.x, self.me.y } }
                return "UNREACHABLE"
            end
        end
        for index, direction in ipairs(path) do
            if path ~= aside and (steps or 0) > 0 and index > steps then
                break
            end
            if world:move(self.me, direction) == false then
                break
            end
            self:advance(self.pace.step)
            if self.current ~= nil then
                self.current.walk = self.current.walk + self.pace.step
            end
            if self.me.dead then
                break
            end
        end
        mob, ended = self:sighted(oid)
        if mob == nil then
            return ended
        end
        return self.me.hp < start and "STRUCK" or "APPROACHED"
    end
    self:face(mob)
    world:swing(self.me)
    self.swung = self.clock
    self:advance(self.pace.latency)
    mob, ended = self:sighted(oid)
    if mob == nil then
        return ended
    end
    return self.me.hp < start and "STRUCK" or "DONE"
end

function Actor:consume(name, count)
    for _ = 1, count or 1 do
        local entry = nil
        for _, item in ipairs(self.bag.items) do
            if item.name == name and item.count > 0 then
                entry = item
            end
        end
        local effect = items[name]
        if entry == nil or effect == nil then
            return false
        end
        entry.count     = entry.count - 1
        local snap      = { self = { max_hp = self.me.max_hp, max_mp = self.me.max_mp } }
        self.me.hp      = math.min(self.me.max_hp, self.me.hp + math.floor(recovery.restored(snap, effect, "hp")))
        self.me.mp      = math.min(self.me.max_mp, self.me.mp + math.floor(recovery.restored(snap, effect, "mp")))
        self.used[name] = (self.used[name] or 0) + 1
    end
    return true
end

function Actor:equip(name)
    local entry = nil
    for index, item in ipairs(self.bag.items) do
        if item.name == name and item.count > 0 then
            entry = index
        end
    end
    local model = self:main(function()
        return self.mind:item(name)
    end)
    if entry == nil or model == nil then
        return false
    end
    local item   = table.remove(self.bag.items, entry)
    local slots  = {}
    local done   = false
    local was    = nil
    local vacant = false
    for _, slot in ipairs(self.base.gear or {}) do
        vacant = vacant or (slot.type == model.type and #slot.names == 0)
    end
    for _, slot in ipairs(self.base.gear or {}) do
        if slot.type == model.type and done == false and (vacant == false or #slot.names == 0) then
            was = slot.names[1]
            for _, worn in ipairs(slot.names) do
                table.insert(self.bag.items, { slot = #self.bag.items + 1, name = worn, count = 1, type = slot.type })
            end
            table.insert(slots, { type = slot.type, names = { item.name } })
            done = true
        else
            table.insert(slots, slot)
        end
    end
    if done == false then
        table.insert(slots, { type = model.type, names = { item.name } })
    end
    local base = {}
    for key, value in pairs(self.base) do
        base[key] = value
    end
    base.gear = slots
    local old = was ~= nil and self:main(function()
        return self.mind:item(was)
    end) or {}
    local function delta(key)
        return (model[key] or 0) - (old[key] or 0)
    end
    base.self         = copy(base.self)
    base.self.max_hp  = base.self.max_hp + delta("hp")
    self.me.max_hp    = self.me.max_hp + delta("hp")
    self.me.phydef    = (self.me.phydef or 0) - delta("defense")
    self.me.hit_value = (self.me.hit_value or 0) + delta("hit")
    self.me.dam_value = (self.me.dam_value or 0) + delta("bonus")
    self.base         = base
    if model.type == "WEAPON" then
        self.me.arm = engine.arm(self.active, model)
    end
    return true
end

function Actor:spell(slot)
    for _, known in ipairs(self.spells) do
        if known.slot == slot then
            return known.name
        end
    end
    return nil
end

function Actor:cast(slot, oid, myself)
    local name = self:spell(slot)
    if name == nil then
        return false
    end
    local world  = self.active
    local target = self.me
    if myself ~= true and oid ~= nil then
        target = world:find(oid)
    end
    if target ~= nil and target ~= self.me then
        self:face(target)
    end
    local ok, reason = spells.cast(world, self.me.facade, name, target ~= nil and target.facade or nil)
    self.casted      = self.clock
    self.casts[name] = (self.casts[name] or 0) + 1
    self:advance(self.pace.latency)
    return ok, reason
end

function Actor:attack(action)
    local maneuver = action.maneuver or {}
    local event    = nil
    local cast_mp  = nil
    local x, y     = self.me.x, self.me.y
    local aimed    = nil
    for _, mob in ipairs(self:visible()) do
        aimed = mob.oid == action.oid and { oid = mob.oid, x = mob.x, y = mob.y } or aimed
    end
    self:open(action.oid, action)
    local waited = nil
    if action.counter == true then
        local mob, ended = self:sighted(action.oid)
        if mob ~= nil then
            mob, ended = self:await(action.oid, mob, self.me.hp, action.guard, true)
        end
        if mob == nil then
            waited = ended
        elseif math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y) ~= 1 then
            waited = "WAITED"
        end
    end
    if waited ~= nil then
        event = waited
    elseif maneuver.kind == MANEUVER.USE then
        event = self:consume(maneuver.item, 1) and "DONE" or "REFUSED"
    elseif maneuver.kind == MANEUVER.CAST then
        local mp         = self.me.mp
        cast_mp          = mp
        local seen       = { hp = self.me.hp, mp = self.me.mp }
        local aimed      = self:sighted(action.oid)
        local struck     = aimed ~= nil and { ratio = aimed.hp / aimed.max_hp } or nil
        local ok         = self:cast(maneuver.slot, maneuver.self and nil or action.oid, maneuver.self)
        local mob, ended = self:sighted(action.oid)
        local target     = mob ~= nil and { ratio = mob.hp / mob.max_hp, hp = mob.data.hp } or nil
        if ended == "KILLED" then
            event = "KILLED"
        elseif ok and (self.me.mp < mp or (maneuver.cost or 0) == 0) then
            event = battle.answered(action, "DONE", seen, self.me.hp, struck, target)
        else
            event = battle.answered(action, "REFUSED", seen, self.me.hp, struck, target)
        end
    else
        event = self:engage(action.oid, maneuver.steps, maneuver.leeway, maneuver.via, action.guard)
    end
    self:fight(action.oid, action, event)
    if maneuver.kind == MANEUVER.CAST then
        self.memory.mended = battle.mended(self.memory.mended, action, event, cast_mp, action.oid, self.clock, self.base.self.name)
        local posted       = self.session.profiles[self]
        if posted ~= nil then
            posted.mended = self.memory.mended
        end
    end
    local visible = {}
    for _, mob in ipairs(self:visible()) do
        visible[tostring(mob.oid)] = mob
    end
    self.memory.battle, self.memory.unreachable = battle.settle(self.memory.battle, self.memory.unreachable,
        action.oid, self.active.map.id, action, { type = event }, self.clock, visible, x ~= self.me.x or y ~= self.me.y,
        { x = self.me.x, y = self.me.y })
    self.memory.dealt = battle.tally(self.memory.dealt, action.oid, action, event, self.clock, self.active.map.id,
        battle.splashed(self:visible(), { x = x, y = y }, aimed, action))
    return event == "KILLED" or event == "UNREACHABLE" or battle.going(event), event
end

function Actor:threatened(kinds, braved)
    local world  = self.active
    local barred = {}
    local seen   = {}
    for _, mob in pairs(next(kinds) ~= nil and world.mobs or {}) do
        if kinds[mob.data.id] and braved[mob] == nil and world.map:sight(self.me, mob) then
            table.insert(seen, mob)
            for _, offset in ipairs({ { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }) do
                local x, y = mob.x + offset[1], mob.y + offset[2]
                if world.map:inside(x, y) then
                    barred[world.map:index(x, y)] = true
                end
            end
        end
    end
    return barred, seen
end

function Actor:braving(goal, seen, braved, braves, target)
    local world = self.active
    local path  = braves ~= nil and world.map:route(self.me, goal, true, nil, target) or nil
    if path == nil then
        return false
    end
    local any = false
    for _, mob in ipairs(seen) do
        local zone = {}
        for _, offset in ipairs({ { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }) do
            if world.map:inside(mob.x + offset[1], mob.y + offset[2]) then
                zone[world.map:index(mob.x + offset[1], mob.y + offset[2])] = true
            end
        end
        local x, y, beside = self.me.x, self.me.y, 0
        for _, direction in ipairs(path) do
            x, y = world.map:step(x, y, direction)
            if zone[world.map:index(x, y)] then
                beside = beside + 1
            end
        end
        if beside > 0 then
            if braves(mob, beside) == false then
                return false
            end
            braved[mob] = true
            any = true
        end
    end
    return any
end

function Actor:walk(dest, kinds, braves)
    local world  = self.active
    local range  = dest.range or 0
    kinds        = kinds or {}
    local braved = {}
    local aim    = { map = world.map.id, x = dest.x, y = dest.y, range = dest.range }
    local target = { x = dest.x, y = dest.y }
    local since  = self.clock
    if self.rooted ~= nil and self.clock >= self.rooted.from and self.clock < self.rooted.to then
        self.memory.blocked = { at = self.clock, since = self.rooted.from, map = world.map.id, dest = aim }
        return false, "BLOCKED"
    end
    if self.me.covered == true then
        self.memory.blocked = { at = self.clock, since = self.clock, map = world.map.id, dest = aim }
        return false, "BLOCKED"
    end
    local function goal(x, y)
        return math.abs(x - dest.x) + math.abs(y - dest.y) <= range
    end
    local function way(barred)
        local open  = dest.leeway ~= nil and world.map:route(self.me, goal, true, nil, target) or nil
        local most  = open ~= nil and #open + dest.leeway or math.huge
        local round = world.map:route(self.me, goal, nil, barred, target)
        if round ~= nil and #round <= most then
            return round
        end
        local bare = world.map:route(self.me, goal, true, barred, target)
        return bare ~= nil and #bare <= most and bare or nil
    end
    local function barring(open, seen)
        local zone = {}
        local x, y = self.me.x, self.me.y
        for _, direction in ipairs(open) do
            x, y                        = world.map:step(x, y, direction)
            zone[world.map:index(x, y)] = true
        end
        local found = {}
        for _, mob in ipairs(seen) do
            local near = false
            for _, offset in ipairs({ { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }) do
                local tx, ty = mob.x + offset[1], mob.y + offset[2]
                near         = near or (world.map:inside(tx, ty) and zone[world.map:index(tx, ty)] == true)
            end
            if near then
                table.insert(found, mob)
            end
        end
        return found
    end
    local function outwait(barred, seen)
        local path = nil
        local open = world.map:route(self.me, goal, true, nil, target)
        while path == nil and next(barred) ~= nil and open ~= nil do
            local pace, before, beside = math.huge, {}, false
            local watched              = barring(open, seen)
            for _, mob in ipairs(seen) do
                beside = beside or math.abs(mob.x - self.me.x) + math.abs(mob.y - self.me.y) == 1
            end
            for _, mob in ipairs(watched) do
                pace = math.min(pace, mob.data.speed or math.huge)
                table.insert(before, mob.x .. "," .. mob.y)
            end
            if pace == math.huge or beside then
                return nil, "THREATENED"
            end
            local hp = self.me.hp
            self:advance(pace)
            local after = {}
            for _, mob in ipairs(watched) do
                table.insert(after, mob.x .. "," .. mob.y)
            end
            if self.me.dead or self.me.hp < hp then
                return nil, "ATTACKED"
            elseif table.concat(after, "|") == table.concat(before, "|") then
                return nil, "THREATENED"
            end
            barred, seen = self:threatened(kinds, braved)
            path         = way(barred)
            open         = world.map:route(self.me, goal, true, nil, target)
        end
        return path, "BLOCKED"
    end
    local function stalled()
        local _, seen = self:threatened(kinds, braved)
        if self:braving(goal, seen, braved, braves, target) then
            local barred = self:threatened(kinds, braved)
            local path   = way(barred)
            if path ~= nil then
                return path, "BRAVED"
            end
        end
        local prior = self.memory.blocked
        local since = type(prior) == "table" and prior.map == world.map.id and prior.since or self.clock
        self.memory.blocked = { at = self.clock, since = since, map = world.map.id, detail = "THREAT", dest = aim }
        return nil, "THREATENED"
    end
    local barred, seen = self:threatened(kinds, braved)
    local path         = way(barred)
    if path == nil and next(barred) ~= nil and world.map:route(self.me, goal, true, nil, target) ~= nil then
        local reason
        path, reason = outwait(barred, seen)
        if path == nil and reason == "THREATENED" then
            path, reason = stalled()
        end
        if path == nil then
            return reason == "ATTACKED", reason
        end
    end
    if path == nil then
        local prior = self.memory.blocked
        local since = type(prior) == "table" and prior.walls and prior.map == world.map.id and prior.since or self.clock
        self.memory.blocked = { at = self.clock, since = since, map = world.map.id, walls = true, dest = aim }
        return false, "NO_ROUTE"
    end
    local hp     = self.me.hp
    local index  = 1
    local walked = 0
    local crew   = self:crew_percents()
    while path[index] ~= nil do
        barred, seen = self:threatened(kinds, braved)
        local x, y, crossed = self.me.x, self.me.y, false
        for step = index, #path do
            x, y    = world.map:step(x, y, path[step])
            crossed = crossed or barred[world.map:index(x, y)] == true
        end
        if crossed then
            path  = way(barred)
            index = 1
            if path == nil then
                local reason
                path, reason = outwait(barred, seen)
                if path == nil and reason == "THREATENED" then
                    path, reason = stalled()
                end
                if path == nil then
                    return reason == "ATTACKED", reason
                end
            end
        end
        if path[index] == nil then
            break
        end
        local vx, vy = world.map:step(self.me.x, self.me.y, path[index])
        local moved  = world:move(self.me, path[index])
        if moved == false and self:vault(vx, vy, target) then
            path  = way(barred) or {}
            index = 1
        elseif moved == false then
            local around = world.map:route(self.me, goal, nil, barred, target)
            local open   = dest.leeway ~= nil and world.map:route(self.me, goal, true, nil, target) or nil
            local longer = around ~= nil and open ~= nil and #around > #open + dest.leeway
            if longer then
                around = nil
            end
            local yielded, alerted = false, false
            if (around == nil or #around == 0) and longer == false then
                if dest.traffic == nil and self:untangled(path[index], dest, since) then
                    return true, "UNTANGLED"
                end
                yielded, alerted, crew = self:yielded(path[index], #path - index + 1, crew)
            end
            if alerted then
                return true, "ALERTED"
            elseif (around == nil or #around == 0) and yielded then
                around = { table.unpack(path, index) }
            elseif around == nil or #around == 0 then
                return self:clear(path[index], aim)
            end
            path  = around
            index = 1
        else
            index  = index + 1
            walked = walked + 1
            self:advance(self.pace.step)
            self:publish()
            local warp = self.me.dead == false and world.map:warp(self.me.x, self.me.y, self.me.level) or nil
            if warp ~= nil and self:cross(warp.dest, warp.ax, warp.ay) == false then
                return false, "NO_GRID"
            elseif warp ~= nil then
                return true, "HOPPED"
            elseif self.me.hp < hp or (self.me.dead and hp > 0) then
                return true, "ATTACKED"
            elseif (dest.steps or 0) > 0 and walked >= dest.steps then
                return true, "ARRIVED"
            end
            local alerted = false
            alerted, crew = self:alerted(crew)
            if alerted then
                return true, "ALERTED"
            end
        end
    end
    return true, "ARRIVED"
end

function Actor:yielded(direction, remaining, crew)
    local world  = self.active
    local x, y   = world.map:step(self.me.x, self.me.y, direction)
    local holder = nil
    for _, object in ipairs(world.map:at(x, y)) do
        if world.characters[object] == true then
            holder = object
        end
    end
    local deadline = math.min(self.clock + remaining * self.pace.step, self.ends)
    while holder ~= nil and self.clock < deadline and self.me.dead == false do
        self:advance(self.pace.step)
        if holder.x ~= x or holder.y ~= y or world.characters[holder] ~= true then
            return true, false, crew
        end
        local alerted = false
        alerted, crew = self:alerted(crew)
        if alerted then
            return false, true, crew
        end
    end
    return false, false, crew
end

function Actor:untangled(direction, dest, since)
    local world = self.active
    local x, y  = world.map:step(self.me.x, self.me.y, direction)
    local held  = false
    for _, object in ipairs(world.map:at(x, y)) do
        held = held or world.characters[object] == true
    end
    if held == false or dest.x == nil then
        return false
    end
    local snap = self:snapshot()
    return self:main(function()
        return traffic.untangle(nil, nil, snap, self:bound(snap), dest, { x = x, y = y, gx = dest.x, gy = dest.y },
            since)
    end)
end

function Actor:vault(x, y, aim)
    local world    = self.active
    local standing = false
    for _, object in ipairs(world.map:at(x, y)) do
        standing = standing or world.mobs[object.oid] == object or world.characters[object] == true
    end
    local ambush = false
    for _, learned in ipairs(self.base.spells or {}) do
        local data = magic.spells[learned.name]
        ambush     = ambush or (data ~= nil and data.role == "AMBUSH" and (data.mp or 0) <= (self.me.mp or 0))
    end
    if standing == false or ambush == false or aim == nil or aim.x == nil then
        return false
    end
    local snap = self:snapshot()
    local over = self:main(function()
        return battle.vault_toward(snap, facts.bind(self.mind, snap), x, y, aim.x, aim.y)
    end)
    if over == nil then
        return false
    end
    local fx, fy = self.me.x, self.me.y
    self:face({ x = x, y = y })
    self:cast(over.maneuver.slot, nil, false)
    self:publish()
    return self.me.x ~= fx or self.me.y ~= fy
end

function Actor:clear(direction, aim)
    local world = self.active
    local x, y  = world.map:step(self.me.x, self.me.y, direction)
    local prior = self.memory.blocked
    local since = self.clock
    if type(prior) == "table" and prior.map == world.map.id and prior.since ~= nil and self.clock - prior.at < combat.rerank then
        since = prior.since
    end
    local detail = nil
    for _, object in ipairs(world.map:at(x, y)) do
        if world.mobs[object.oid] == object then
            detail = "MOB"
        elseif world.characters[object] == true then
            detail = detail or "CHARACTER"
        end
    end
    self.memory.blocked = {
        at = self.clock,
        since = since,
        map = world.map.id,
        dest = aim,
        detail = detail,
        by = { x = x, y = y }
    }
    return false, "BLOCKED"
end

function Actor:publish()
    local profile = self.session.profiles[self]
    if profile ~= nil and self.active ~= nil then
        profile.world = { map = self.active.map.id, x = self.me.x, y = self.me.y }
    end
end

function Actor:travel(dest)
    local here  = self.active.map.id
    local snap  = self:snapshot()
    local kinds = {}
    for _, id in ipairs(dest.placed and {} or dest.threats or self:main(function()
        return danger.threats(snap, facts.bind(self.mind, snap))
    end)) do
        kinds[id] = true
    end
    local function braves(mob, steps)
        local now  = self:snapshot()
        local view = nil
        for _, entry in ipairs(now.world.mobs) do
            if entry.oid == mob.oid then
                view = entry
            end
        end
        return self:main(function()
            return battle.braves(now, facts.bind(self.mind, now), view, steps)
        end)
    end
    if dest.map == here and dest.x ~= nil then
        local fallen = self.me.dead
        while self.clock < self.ends and self.me.dead == fallen do
            local now          = self:snapshot()
            local jump, detour = self:weigh_leap(now, dest)
            if jump ~= nil and self:leap(now, detour, jump) == false then
                return false, "NO_GRID"
            elseif jump ~= nil and travel.landing_ends(dest) then
                return true, "JUMPED"
            elseif jump == nil and self.active.map.id ~= dest.map then
                local hopped, reason = self:exit({ dest.map }, dest.leeway, detour, kinds, braves)
                if hopped == false or reason ~= "ARRIVED" then
                    return hopped, reason
                end
            elseif jump == nil then
                local walked, reason = self:walk(dest, kinds, braves)
                if reason ~= "HOPPED" then
                    return walked, reason
                end
            end
        end
        return false, "INTERRUPTED"
    else
        local maps = dest.maps or { dest.map }
        for _, map in ipairs(maps) do
            if map == here then
                return true, "ARRIVED"
            end
        end
        local jump, detour = self:weigh_leap(snap, dest)
        if jump ~= nil and self:leap(snap, detour, jump) == false then
            return false, "NO_GRID"
        elseif jump ~= nil then
            return true, "ARRIVED"
        else
            return self:exit(maps, dest.leeway, detour, kinds, braves)
        end
    end
end

function Actor:weigh_leap(snap, dest)
    local detour = { closed = {}, perilous = {}, shunned = {}, spent = self.memory.spent_leaps or {} }
    local jump   = self:main(function()
        local bound = facts.bind(self.mind, snap)
        local risky = dest.risky
        if risky == nil then
            local choice = value.trip(snap, bound, dest, value.baseline(snap, bound))
            risky = choice ~= nil and choice.risky
        end
        detour.perilous = risky and {} or party.perilous(snap, bound)
        detour.shunned  = risky and {} or danger.shunned(snap, bound)
        return go.choose(snap, bound, dest, detour)
    end)
    return jump, detour
end

function Actor:leap(snap, detour, jump)
    local chosen = detour.jumps[jump.index]
    if chosen.item ~= nil then
        for _, item in ipairs(self.bag.items) do
            if item.name == chosen.item and item.count > 0 then
                item.count = item.count - 1
                break
            end
        end
    else
        for _, spell in ipairs(teleports.spells) do
            if spell.name == chosen.spell then
                self.me.mp = math.max(0, self.me.mp - (spell.mp or 0))
            end
        end
    end
    self:close("LEFT")
    self:leave("MOVED")
    self.active:remove(self.me)
    self.transit = true
    self:advance(fight.cast(snap))
    self.transit = false
    if chosen.via == "RANDOM" and chosen.to ~= nil then
        jump.dest = chosen.to[math.random(1, #chosen.to)]
        jump.x    = nil
        jump.y    = nil
    end
    if self:enter(jump.dest, jump.x, jump.y) == false then
        self.departed = jump.dest
        return false
    end
    return true
end

function Actor:exit(maps, leeway, detour, kinds, braves)
    local here  = self.active.map.id
    local route = self:main(function()
        return self.mind:route(nil, { maps = maps }, {
            perilous = detour.perilous,
            shunned = detour.shunned
        }, { map = here, x = self.me.x, y = self.me.y, level = self.base.self.level })
    end)
    if route == nil then
        return false, "NO_ROUTE"
    end
    local exit  = (route.path or {})[1]
    local spent = 0
    if exit ~= nil and exit.x ~= nil then
        spent = (math.abs(exit.x - self.me.x) + math.abs(exit.y - self.me.y)) * self.pace.step
        local walked, reason = self:walk({ map = here, x = exit.x, y = exit.y, range = 0, leeway = leeway }, kinds,
            braves)
        if self.me.dead then
            return false, "DIED"
        elseif reason == "ATTACKED" or reason == "ALERTED" then
            return true, reason
        elseif reason == "HOPPED" then
            return true, "ARRIVED"
        elseif walked == false then
            return false, reason
        end
    end
    local entered = false
    if exit ~= nil and exit.dest ~= nil and exit.ax ~= nil then
        entered = self:cross(exit.dest, exit.ax, exit.ay)
    else
        self:close("LEFT")
        self:leave("MOVED")
        self.active:remove(self.me)
        self.transit = true
        local remaining = math.max(0, route.cost * self.pace.step - spent)
        self:advance(remaining)
        engine.rest(self.me, remaining)
        self.transit = false
        entered = self:enter(route.dest, route.x, route.y)
        if entered == false then
            self.departed = route.dest
        end
    end
    if entered == false then
        return false, "NO_GRID"
    end
    return true, "ARRIVED"
end

function Actor:cross(map, x, y)
    self:close("LEFT")
    self:leave("MOVED")
    self.active:remove(self.me)
    self.transit = true
    local gap = hosted(self.active.map.id) ~= hosted(map) and self.options.transfer or 0
    self:advance(gap)
    engine.rest(self.me, gap)
    self.transit = false
    if self:enter(map, x, y) == false then
        self.departed = map
        return false
    end
    return true
end

function Actor:arrival(map)
    local base  = self.base
    local from  = { map = base.world.map, x = base.world.x, y = base.world.y, level = base.self.level }
    local route = self.mind:route(nil, { maps = { map } }, { perilous = {}, shunned = {} }, from)
    if route == nil or route.dest ~= map then
        return nil
    end
    return { x = route.x, y = route.y }
end

function Actor:invite(name)
    local other = self.session:find(name)
    if other == nil or other.finished or other.base.self.grouping ~= true or self.session:group(other) ~= nil then
        return false, "REFUSED"
    end
    local group = self.session:group(self)
    if group == nil then
        group = { leader = self, members = { [self] = true }, formed = self.clock }
        table.insert(self.session.groups, group)
    end
    group.members[other] = true
    self:emit({ kind = "group", event = "JOIN", member = name, leader = group.leader.base.self.name })
    return true
end

function Actor:part(action)
    local group = self.session:group(self)
    if group == nil then
        return false, "REFUSED"
    end
    group.members[self] = nil
    local left = {}
    for member in pairs(group.members) do
        table.insert(left, member)
    end
    if #left < 2 then
        for index, entry in ipairs(self.session.groups) do
            if entry == group then
                table.remove(self.session.groups, index)
                break
            end
        end
    elseif group.leader == self then
        group.leader = left[1]
    end
    self.memory.left = { names = action.names, at = self.clock, waited = action.waited }
    self:emit({ kind = "group", event = "LEAVE", names = action.names, waited = action.waited })
    return true
end

function Actor:perform(action)
    if action.occupy ~= nil then
        self.session.occupants[self.base.self.name] = { map = action.occupy.map, load = action.occupy.load }
    end
    if action.occupy ~= nil and self.occupied[action.occupy.map] == nil then
        self.occupied[action.occupy.map] = {
            kills = action.occupy.rate,
            exp = action.occupy.exp,
            deaths = action.occupy.deaths,
            margin = action.occupy.margin,
            wear = action.occupy.wear,
            extra = action.occupy.extra,
            name = action.occupy.name,
            crew = action.occupy.crew,
        }
        self:emit({
            kind = "ground",
            source = "world",
            map = action.occupy.map,
            level = self.base.self.level,
            class = self.base.self.class,
            exp = self.me.exp,
            forecast = self.occupied[action.occupy.map],
        })
    end
    if self.me.dead and action.kind == ACTION.TALK then
        return false, "DEAD"
    elseif action.kind == ACTION.ATTACK then
        local started      = self.clock
        local done, reason = self:attack(action)
        if done and action.arm ~= nil and reason == "WAITED" then
            self.memory.kite = {
                map = self.active.map.id,
                oid = action.arm.oid,
                expect = action.arm.expect,
                at = started,
                speed = action.arm.speed,
            }
        end
        if done and action.after ~= nil and (action.after.always == true or (reason ~= "KILLED" and self:sighted(action.after.oid) ~= nil)) and self.me.dead == false and self:travel(action.after.dest) then
            self.memory.kite = {
                map = self.active.map.id,
                oid = action.after.oid,
                expect = action.after.expect,
                at = self.clock,
                speed = action.after.speed,
            }
        end
        return done, reason
    elseif action.kind == ACTION.MOVE then
        local arrived, reason = self:travel(action.dest)
        if arrived == false and action.dest.mob ~= nil and (reason == "BLOCKED" or reason == "NO_ROUTE") then
            local visible = {}
            for _, mob in ipairs(self:visible()) do
                visible[tostring(mob.oid)] = mob
            end
            self.memory.unreachable = battle.unreached(self.memory.unreachable, action.dest.mob, self.active.map.id,
                self.clock, visible)
        end
        return arrived, reason
    elseif action.kind == ACTION.USE then
        return self:consume(action.item, action.count), "NO_ITEM"
    elseif action.kind == ACTION.CAST then
        local hp, mp = self.me.hp, self.me.mp
        if action.face ~= nil then
            self:face(action.face)
        end
        local ok, reason = self:cast(action.slot, action.oid, action.oid == nil)
        for _, pile in ipairs(self.me.gained or {}) do
            town.gather(self.bag, pile.names[1], pile.count, pile.capacity)
        end
        self.me.gained = nil
        if ok == false then
            return false, reason or "NO_SPELL"
        elseif action.roll ~= nil then
            local hit = self.me.buffs[action.roll] ~= nil
            if hit == false and self.me.mp == mp then
                return false, "UNCHANGED"
            end
            self.memory.rolls = fight.tallied(self.memory.rolls, action.roll, hit)
            return true
        elseif action.buff ~= nil then
            return self.me.buffs[action.buff] ~= nil, "UNCHANGED"
        end
        return self.me.hp ~= hp or self.me.mp ~= mp, "UNCHANGED"
    elseif action.kind == ACTION.EQUIP then
        return self:equip(action.item), "REFUSED"
    elseif action.kind == ACTION.PICK then
        return self:pick(action.oids), "UNCHANGED"
    elseif action.kind == ACTION.SAY then
        return town.say(self, action)
    elseif action.kind == ACTION.TALK then
        return town.talk(self, action)
    elseif action.kind == ACTION.INVITE then
        return self:invite(action.name)
    elseif action.kind == ACTION.LEAVE then
        return self:part(action)
    elseif action.kind == ACTION.FORGET then
        if action.key ~= nil then
            self.memory[action.key] = nil
        else
            self.fell = nil
        end
        return true
    end
    local name = tostring(action.task) .. ":" .. tostring(action.kind)
    self.unsupported[name] = (self.unsupported[name] or 0) + 1
    return false, "UNSUPPORTED"
end

function Actor:settle(task, done, reason, elapsed)
    if done then
        self.failures[task] = nil
        return
    end
    local record        = self.failures[task] or { failures = 0 }
    local fresh         = record.failures > 0 and (record.level ~= self.base.self.level or record.map ~= self.active.map.id)
    record.failures     = fresh and 1 or record.failures + 1
    record.reason       = reason
    record.at           = self.clock
    record.duration     = math.max(elapsed, 100)
    record.map          = self.active.map.id
    record.level        = self.base.self.level
    self.failures[task] = record
end

function Actor:bound(snap)
    return facts.bind(self.mind, snap, {
        occupants = self.session.occupants,
        plans = self.session.plans,
        roster = self.session:roster(self),
        ally = function(name)
            local other = self.session:find(name)
            if other == nil or other.transit or other.active ~= self.active or self.active.map:sight(self.me, other.me) == false then
                return nil
            end
            return { oid = other.me.oid, x = other.me.x, y = other.me.y, percent = other.me.hp * 100 // other.me.max_hp }
        end
    })
end

function Actor:crew_percents()
    local group = self.session:group(self)
    local seen  = {}
    for mate in pairs(group ~= nil and group.members or {}) do
        if mate ~= self and mate.active == self.active and mate.me.dead == false and self.active.map:sight(self.me, mate.me) then
            seen[mate] = mate.me.hp * 100 // mate.me.max_hp
        end
    end
    return seen
end

function Actor:alerted(seen)
    local now  = self:crew_percents()
    local hurt = false
    for mate, percent in pairs(now) do
        hurt = hurt or (seen[mate] ~= nil and percent < seen[mate])
    end
    if hurt == false or self.performing == nil then
        return false, now
    end
    local snap     = self:snapshot()
    local decision = self:main(function()
        return decide.choose(snap, self:bound(snap), self.performing, nil)
    end)
    return decision ~= nil, now
end

function Actor:think()
    local snap  = self:snapshot()
    local bound = self:bound(snap)
    local apart = #(snap.party or {}) > 0 and escort.complete(snap, bound) == false
    if apart and self.memory.apart == nil then
        self.memory.apart = snap.now
    elseif apart == false and self.memory.apart ~= nil then
        self.memory.apart = nil
    end
    self.memory.rising = raise.rising(snap, bound)
    if snap.self.ghost then
        self.memory.dealt = nil
    end
    local threat = snap.self.ghost == false and danger.fatal(snap, bound) or nil
    if threat ~= nil then
        local perils = self.memory.perils or {}
        perils[tostring(snap.world.map)] = { mob = threat.id, stats = threat, at = snap.now }
        self.memory.perils = perils
    end
    local spot = self.memory.spot
    if spot == nil or spot.map ~= snap.world.map or spot.x ~= snap.world.x or spot.y ~= snap.world.y then
        self.memory.spot = { map = snap.world.map, x = snap.world.x, y = snap.world.y, at = snap.now }
    end
    local changed, commit, swept, solo = decide.commit(snap, bound)
    if changed then
        self.memory.commit = commit
        self.memory.solo   = solo
        self.memory.swept  = swept
    end
    local audited  = self.options.audit ~= nil and ((self.decisions or 0) + 1) % self.options.audit == 0 and detached(snap) or nil
    local pristine = audited ~= nil and detached(snap) or nil
    decide.sweeping({
        remember = function(_, _, key, value)
            self.memory[key] = value
        end,
    }, nil, snap, bound)
    local plans             = moments.plans(self, bound)
    local decision, revisit = decide.choose(snap, bound, nil, nil)
    moments.keep(self, snap, bound, decision, plans)
    if audited ~= nil then
        local fresh = cold_choose(audited, bound)
        if described(decision) ~= described(fresh) then
            if self.options.scenes ~= nil then
                local file = io.open(self.options.scenes .. ".audit.txt", "a")
                file:write(string.format("%s %s t=%.0f map=%s %s,%s live=%s cold=%s\n",
                    tostring(self.options.scene or "solo"),
                    tostring(self.base.self.name), self.clock, tostring(snap.world.map), tostring(snap.world.x),
                    tostring(snap.world.y), described(decision), described(fresh)))
                file:close()
            end
            if self.options.scenes ~= nil and (M.traced or 0) < 12 then
                M.traced = (M.traced or 0) + 1
                local trace = require("sim.trace")
                local warm = trace.nodes(require("brain.trees.main"), function(s, b)
                    return decide.choose(s, b, nil, nil)
                end, detached(pristine), bound)
                local saved = {}
                for name, module in pairs(package.loaded) do
                    if cached_module(name) then
                        saved[name], package.loaded[name] = module, nil
                    end
                end
                local ok, cold = pcall(function()
                    return trace.nodes(require("brain.trees.main"), function(s, b)
                        return require("brain.decide").choose(s, b, nil, nil)
                    end, detached(pristine), bound)
                end)
                for name in pairs(package.loaded) do
                    if cached_module(name) then
                        package.loaded[name] = nil
                    end
                end
                for name, module in pairs(saved) do
                    package.loaded[name] = module
                end
                local file = io.open(self.options.scenes .. ".trace.txt", "a")
                file:write(string.format("== %s %s t=%.0f\n", tostring(self.options.scene or "solo"),
                    tostring(self.base.self.name),
                    self.clock))
                for _, line in ipairs(trace.compare(warm, ok and cold or { tostring(cold) })) do
                    file:write(line .. "\n")
                end
                file:close()
            end
            self.seen_snap = pristine
            hooks.event(self, "audit")
        end
    end
    self:watch(snap, bound, decision)
    decide.lap({
        remember = function(_, _, key, value)
            self.memory[key] = value
        end,
    }, nil, snap, decision, bound)
    self.session.profiles[self] = party.profile(snap, bound, decision)
    if self.options.acts and decide.offers[snap.self.name or ""] ~= nil then
        self:emit({ kind = "offers", rows = decide.offers[snap.self.name or ""], map = self.active.map.id })
    end
    if self.options.acts then
        if decision ~= nil and decision.task == "ESCAPE" and decision.cause ~= nil then
            self:emit({
                kind = "why",
                cause = decision.cause,
                map = snap.world.map,
                detail = why.escape(snap, bound,
                    decision)
            })
        end
        local plan = party.plan(snap, bound)
        local name = plan ~= nil and plan.name or ""
        if name ~= self.reported then
            self.reported = name
            self:emit({ kind = "plan", map = snap.world.map, detail = why.plan(snap, bound) })
            self:emit({ kind = "survey", map = snap.world.map, detail = why.survey(snap, bound) })
        end
    end
    local moved, entry = decide.entered(snap, bound)
    if moved then
        snap.record.memory.entry = entry
        self.memory.entry = entry
        if entry ~= nil and party.entering(snap, bound, entry.map or snap.world.map) then
            snap.record.memory.joined      = entry.at
            snap.record.memory.joined_crew = { table.unpack(snap.group or {}) }
            self.memory.joined             = entry.at
            self.memory.joined_crew        = snap.record.memory.joined_crew
        end
    end
    local fled, released = decide.flee(snap, decision)
    if fled ~= nil then
        self.memory.fled = fled
    end
    if released then
        self.memory.commit, self.memory.solo, self.memory.aim = nil, nil, nil
    end
    local swept = decide.sweep(snap, decision)
    if swept ~= nil then
        self.memory.swept = swept
    end
    if decision ~= nil and decision.looted ~= nil then
        self.memory.looted = decision.looted
    end
    if decision ~= nil and decision.shop ~= nil then
        self.memory.shop = decision.shop
    end
    if decision ~= nil and decision.leg ~= nil then
        self.memory.leg = decision.leg
    end
    if decision ~= nil and decision.aim ~= nil then
        self.memory.aim = decision.aim
    end
    local warded = decide.warded(snap, decision)
    if warded ~= nil then
        self.memory.warded = warded
    end
    local fleeing = decide.fleeing(snap, decision)
    if fleeing ~= nil then
        self.memory.fleeing = fleeing
    end
    local changed, errand = decide.errand(snap, decision)
    if changed then
        self.memory.errand = errand
    end
    local remarked, marks = decide.mark(snap, decision)
    if remarked then
        self.memory.marks = marks
    end
    return decision, revisit
end

function Actor:run()
    while self.clock < self.ends and self.departed == nil do
        self:mourn()
        local action, revisit = self:main(function()
            return self:think()
        end)
        local escaping        = action ~= nil and action.task == "ESCAPE"
        if escaping and self.escaping ~= true and self.options.scenes ~= nil then
            moments.spill(self,
                string.format("%s.flee.%s.%s.%.0f.moments", self.options.scenes, tostring(self.options.tag),
                    (string.gsub(self.base.self.name or "", "[^%w_]", "_")), self.clock))
            hooks.event(self, "flee")
        end
        self.escaping  = escaping
        self.decisions = self.decisions + 1
        if action ~= nil and action.task ~= nil then
            self.tasks[action.task] = (self.tasks[action.task] or 0) + 1
        end
        if action == nil or action.kind == ACTION.HOLD or action.kind == ACTION.TASK or action.task == nil then
            local started = self.clock
            local why     = action ~= nil and tostring(action.task) or "NOTHING"
            if action ~= nil and action.kind == ACTION.HOLD and action.guard ~= nil then
                self:face(action.guard)
            end
            self:wait(action ~= nil and action.revisit or revisit)
            self.idle[why] = (self.idle[why] or 0) + self.clock - started
            if self.options.acts then
                self:emit({
                    kind = "act",
                    task = why,
                    action = action ~= nil and action.kind or nil,
                    wait = self.clock - started,
                    started = started,
                    map = self.active.map.id,
                    revisit = revisit
                })
            end
        else
            local started      = self.clock
            self.performing    = action.task
            local done, reason = self:perform(action)
            self.performing    = nil
            if self.current ~= nil and self.me.dead then
                self:close("DIED")
            end
            if done and action.clear ~= nil and reason ~= "WAITED" then
                self.memory[action.clear] = nil
            end
            self:settle(action.task, done, reason, self.clock - started)
            self.acted = {
                task = action.task,
                action = action.kind,
                key = action.key or action.buff,
                reason = reason,
                done = done
            }
            if self.options.guard then
                hooks.event(self, "act", self.acted)
            end
            if self.options.acts then
                self:emit({
                    kind = "act",
                    task = action.task,
                    action = action.kind,
                    done = done,
                    reason = reason,
                    started = started,
                    map = self.active.map.id,
                    x = self.me.x,
                    y = self.me.y,
                    hp = self.me.hp,
                    mp = self.me.mp,
                    money = self.money,
                    text = action.text,
                    dest = action.dest,
                    item = action.item,
                    key = action.key or action.buff,
                    mob = action.mob,
                    oid = action.oid,
                    name = action.name,
                    cause = action.cause
                })
            end
            if done == false then
                self:emit({
                    kind = "action",
                    source = "world",
                    task = action.task,
                    action = action.kind,
                    reason = reason,
                    map = self.active.map.id,
                    failures = self.failures[action.task].failures,
                    mob = action.mob,
                    blocked = reason == "UNREACHABLE" and self.blocked or nil
                })
            end
            if self.clock == started then
                self:advance(self.pace.latency)
            end
            if done == false then
                self:wait(action.revisit or revisit)
            end
        end
    end
    local result = self.me.dead and "DIED" or self.departed ~= nil and "LEFT" or "END"
    self:close(result)
    self:leave(result)
    if self.active ~= nil then
        self.active:remove(self.me)
    end
    rules.flush(self)
    local group = self.session:group(self)
    self:emit({
        kind = "episode",
        source = "world",
        level = self.base.self.level,
        class = self.base.self.class,
        time = self.clock,
        died = self.me.dead or (self.deaths or 0) > 0,
        deaths = self.deaths or 0,
        raises = self.raises or 0,
        grouped = group ~= nil,
        visits = self.visits,
        tasks = self.tasks,
        idle = self.idle,
        casts = self.casts,
        used = self.used,
        unsupported = self.unsupported,
        exp = self.me.exp - (self.base.self.exp or 0),
        money = self.money - (self.base.self.money or 0),
        stats = self.me.stats,
    })
end

function M.prepare(profile, options)
    local base = copy(profile)
    if options.spells == false then
        base.spells = {}
        base.buffs  = {}
    end
    base.record      = base.record or { failures = {}, memory = {} }
    base.pace        = base.pace or {}
    base.world       = base.world or {}
    base.world.mobs  = {}
    base.world.items = {}
    return base
end

function M.stocked(capacity, stock)
    local bag = { items = {}, used = 0, capacity = capacity }
    local add = function(name, count)
        if bag.used < capacity then
            bag.used = bag.used + 1
            table.insert(bag.items, { slot = bag.used, name = name, count = count })
        end
    end
    if stock ~= nil then
        for _, entry in ipairs(stock) do
            for _ = 1, entry.copies or 1 do
                add(entry.name, entry.count)
            end
        end
        return bag
    end
    add("노란비서", 100)
    for _ = 1, 10 do
        add("웅담", shops["웅담"].capacity)
    end
    for _ = 1, 25 do
        add("동동주", shops["동동주"].uses)
    end
    for _ = 1, 10 do
        add("홍주", shops["홍주"].uses)
    end
    return bag
end

function M.versed(spells)
    local known = {}
    local slot  = 0
    for _, learned in ipairs(spells) do
        known[learned.name] = learned
        slot = math.max(slot, learned.slot or 0)
    end
    local full  = copy(spells)
    local names = {}
    for name in pairs(teleports.essential) do
        table.insert(names, name)
    end
    table.sort(names)
    for _, name in ipairs(names) do
        if known[name] == nil then
            slot = slot + 1
            table.insert(full, { name = name, slot = slot })
        end
    end
    return full
end

function M.untaught(base)
    local names = {}
    for _, entry in ipairs(learning[base.self.class] or {}) do
        for _, name in ipairs(entry.names) do
            names[name] = true
        end
    end
    return names
end

function M.ready(base, bound)
    base.self.hp = base.self.max_hp
    base.self.mp = base.self.max_mp
    base.bag     = base.bag or { items = {}, used = 0, capacity = 0 }
    for _ = 1, 8 do
        local choice, count = supply.order(base, bound)
        local cost          = choice ~= nil and (count or 0) * choice.price or 0
        if choice == nil or (count or 0) <= 0 or cost > (base.self.money or 0) then
            return
        end
        base.self.money = base.self.money - cost
        local found     = nil
        for _, item in ipairs(base.bag.items) do
            if item.name == choice.name then
                found = item
            end
        end
        if found == nil then
            found = { slot = #base.bag.items + 1, name = choice.name, count = 0, type = "CONSUME" }
            table.insert(base.bag.items, found)
            base.bag.used = base.bag.used + 1
        end
        found.count = found.count + count
    end
end

function M.session(mind, options)
    return setmetatable({
        mind = mind,
        options = options,
        seed = options.seed or 1,
        output = options.output,
        clock = 0,
        worlds = {},
        actors = {},
        owners = {},
        groups = {},
        occupants = {},
        plans = {},
        profiles = {},
    }, Session)
end

function Session:join(profile, overrides, at)
    local options = self.options
    local base    = M.prepare(profile, options)
    for key, value in pairs(overrides or {}) do
        base.self[key] = value
    end
    local bound = facts.bind(self.mind, base)
    if options.ready then
        M.ready(base, bound)
    end
    if options.prepared then
        base.bag = M.stocked(base.bag.capacity)
        base.spells = M.versed(base.spells or {})
        base.self.hp = overrides ~= nil and overrides.hp or base.self.max_hp
        base.self.mp = overrides ~= nil and overrides.mp or base.self.max_mp
    end
    local start = at or (options.start and { map = base.world.map, x = base.world.x, y = base.world.y }) or nil
    local map   = start ~= nil and start.map or nil
    if map == nil then
        local best = ground.choose(base, bound, ground.mode(base))
        map        = best ~= nil and best.floors ~= nil and best.floors[1] ~= nil and best.floors[1].map or nil
        if options.place == "origin" then
            map = base.world.map
        end
    end
    if map == nil then
        return nil, "NO_GROUND"
    end
    local first = self:world(map)
    if first == nil then
        return nil, "NO_GRID"
    end
    local actor  = setmetatable({
        session = self,
        mind = self.mind,
        base = base,
        options = options,
        clock = self.clock,
        ends = options.duration,
        memory = { lane = self.options.tag },
        failures = {},
        occupied = {},
        unsupported = {},
        tasks = {},
        idle = {},
        visits = {},
        casts = {},
        used = {},
        decisions = 0,
        wake = self.clock,
        finished = false,
        bag = copy(base.bag or { items = {}, used = 0, capacity = 0 }),
        money = base.self.money or 0,
        spells = copy(base.spells or {}),
        pace = { swing = options.swing or combat.swing, step = options.step or combat.walk, latency = options.latency },
    }, Actor)
    actor.me     = engine.character(first, base, bound)
    actor.me.oid = OIDS + #self.actors + 1
    local origin = (start ~= nil and start.x ~= nil and start) or actor:arrival(map) or { x = base.world.x, y = base.world.y }
    if actor:enter(map, origin.x, origin.y) == false then
        return nil, "NO_SPOT"
    end
    if start ~= nil and start.ghost == true then
        actor.me.hp   = 0
        actor.me.dead = true
        actor.me.died = self.clock
        first.map:leave(actor.me)
    elseif start ~= nil and start.hp ~= nil then
        actor.me.hp = math.max(1, math.min(actor.me.max_hp, start.hp))
        actor.me.mp = math.min(actor.me.max_mp or 0, start.mp or actor.me.mp)
    end
    self.owners[actor.me] = actor
    table.insert(self.actors, actor)
    if options.prepared then
        actor.memory.serviced = 0
        actor.memory.untaught = M.untaught(base)
    end
    actor.co = coroutine.create(function()
        actor:run()
    end)
    return actor
end

function Actor:summary()
    local base  = self.base
    local stats = self.me.stats
    return {
        name = base.self.name,
        class = base.self.class,
        level = base.self.level,
        map = self.visits[1] and self.visits[1].map or 0,
        time = self.clock,
        died = self.me.dead or (self.deaths or 0) > 0,
        deaths = self.deaths or 0,
        raises = self.raises or 0,
        departed = self.departed,
        kills = stats.kills,
        exp = self.me.exp - (base.self.exp or 0),
        swings = stats.swings,
        hits = stats.hits,
        taken = stats.taken,
        dealt = stats.dealt,
        decisions = self.decisions,
        tasks = self.tasks,
        idle = self.idle,
        casts = self.casts,
        used = self.used,
        grouped = self.session:group(self) ~= nil,
        unsupported = self.unsupported,
    }
end

function M.run(mind, profile, options)
    local session      = M.session(mind, options)
    local actor, cause = session:join(profile)
    if actor == nil then
        return { skipped = cause }
    end
    session:run()
    return actor:summary()
end

function M.team(mind, profiles, options, ground)
    local session = M.session(mind, options)
    local actors  = {}
    local at      = nil
    if ground ~= nil and ground.map ~= nil then
        local home = profiles[1].profile.world
        at = session:world(home.map) ~= nil and { map = home.map, x = home.x, y = home.y } or { map = ground.map }
    end
    local planned = nil
    local planned_here = nil
    if profiles[1] ~= nil and (profiles[1].prepared or options.arrange ~= nil) then
        local seen = {}
        local here = nil
        while true do
            local team = {}
            for _, entry in ipairs(profiles) do
                local base  = M.prepare(entry.profile, options)
                base.record = base.record or { memory = {}, failures = {} }
                base.party  = base.party or {}
                for key, value in pairs(entry.overrides or {}) do
                    base.self[key] = value
                end
                if entry.prepared then
                    base.bag     = M.stocked(base.bag.capacity, entry.stock)
                    base.spells  = M.versed(base.spells or {})
                    base.self.hp = (entry.overrides or {}).hp or base.self.max_hp
                    base.self.mp = (entry.overrides or {}).mp or base.self.max_mp
                end
                if here ~= nil then
                    base.world.map = here.map
                    base.world.x   = here.x
                    base.world.y   = here.y
                end
                table.insert(team, base)
            end
            local bound = facts.bind(mind, team[1])
            local plan = ground ~= nil and ground.bundle ~= nil and ground_policy.hold(team, bound, ground.bundle) or
                (#team == 1 and ground_policy.choose(team[1], bound, ground_policy.mode(team[1]))) or ground_policy.party(team, bound, "SUPPLY")
            if plan == nil or seen[plan.name] then
                planned = planned or plan
                break
            end
            seen[plan.name] = true
            planned         = plan
            local map       = plan.floors[1].map
            local route     = mind:route(nil, { maps = { map } }, { perilous = {}, shunned = {} },
                { map = team[1].world.map, x = team[1].world.x, y = team[1].world.y, level = team[1].self.level })
            if route == nil or route.dest ~= map then
                break
            end
            here         = { map = map, x = route.x, y = route.y }
            planned_here = here
            local last   = route.path ~= nil and route.path[#route.path] or nil
            at           = last ~= nil and last.dest == map and { map = last.map, x = last.x, y = last.y } or here
        end
    end
    local spots = options.arrange ~= nil and planned ~= nil and options.arrange(planned, planned_here, at) or {}
    for index, entry in ipairs(profiles) do
        local actor, cause = session:join(entry.profile, entry.overrides, spots[index] or at)
        if actor ~= nil and options.together and (at == nil or at.x == nil) then
            at = { map = actor.active.map.id, x = actor.me.x, y = actor.me.y }
        end
        if actor ~= nil and ground ~= nil and ground.bundle ~= nil then
            actor.memory.commit = ground.bundle
        end
        if actor ~= nil and entry.prepared then
            actor.memory.serviced = 0
            actor.memory.untaught = M.untaught(actor.base)
            actor.memory.commit   = ground ~= nil and ground.bundle or (planned ~= nil and planned.name or nil)
            actor.memory.solo     = #profiles == 1 and planned ~= nil and planned.name or nil
        end
        if actor ~= nil then
            actor.rooted = entry.rooted
        end
        if actor == nil then
            return { skipped = cause }
        end
        table.insert(actors, actor)
    end
    if ground ~= nil and ground.form ~= true and #actors > 1 then
        local group = { leader = actors[1], members = {}, formed = session.clock }
        for _, actor in ipairs(actors) do
            group.members[actor] = true
        end
        table.insert(session.groups, group)
    end
    session.planned = planned
    session.goal    = options.goal ~= nil and M.goals[options.goal] or nil
    if options.arrange ~= nil then
        for _ = 1, 2 do
            for _, actor in ipairs(actors) do
                local snap              = actor:snapshot()
                session.profiles[actor] = party.profile(snap, actor:bound(snap), nil)
            end
        end
    end
    session:run()
    local results = {}
    for _, actor in ipairs(actors) do
        table.insert(results, actor:summary())
    end
    return results, session
end

return M
