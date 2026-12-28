local engine   = require("sim.world.engine")
local casting  = require("sim.world.spells")
local grids    = require("sim.grid")
local body     = require("crew.body")
local profiles = require("sim.profiles")
local hunting  = require("crew.data.hunting")
local items    = require("crew.data.items")
local combat   = require("crew.data.combat")
local magic    = require("crew.data.spells")
local field    = require("crew.field")
local rain     = require("crew.rain")
local state    = require("crew.state")
local legs     = require("crew.legs")
local online   = require("crew.online")
local hands    = require("crew.hands")
local tactics  = require("crew.tactics")

local M = {}

local plain = {}

local TICK  = 10
local clock = hrtime or os.clock

local Stage = {}
Stage.__index = Stage

local function occupy(crew)
    state.occupy(crew)
    local width = crew.field.width
    for _, body in ipairs(crew.standing or {}) do
        local key       = body.y * width + body.x
        crew.taken[key] = crew.taken[key] or body
    end
end

function M.shut(grid, exits)
    if exits == nil then
        return grid
    end
    local blocked, found = { grid.blocked:byte(1, -1) }, {}
    for _, exit in ipairs(exits) do
        blocked[exit[2] * grid.width + exit[1] + 1] = 1
        table.insert(found, { x = exit[1], y = exit[2], safe = exit[3] == nil, dest = exit[3] })
    end
    return { width = grid.width, height = grid.height, blocked = string.char(table.unpack(blocked)), collisions = grid.collisions, exits = found }
end

local function outfit(scene)
    for id, kind in pairs(plain) do
        hunting.mobs[id] = kind
        plain[id]        = nil
    end
    local function altered(id)
        if plain[id] == nil then
            local kind = {}
            for key, value in pairs(hunting.mobs[id]) do
                kind[key] = value
            end
            plain[id], hunting.mobs[id] = hunting.mobs[id], kind
        end
        return hunting.mobs[id]
    end
    for id, skills in pairs(scene.skills or {}) do
        local kind                          = altered(id)
        kind.skills, kind.hexes, kind.sheds = skills or nil, nil, nil
    end
    for id, resists in pairs(scene.spell_resists or {}) do
        altered(id).spell_resists = resists
    end
end

function M.new(scene)
    outfit(scene)
    local grid          = assert(grids.load(scene.map), "map not found")
    local world         = engine.new({ map = scene.map, grid = grid, seed = scene.seed or 1 })
    local stage         = setmetatable({
        scene = scene,
        world = world,
        crew = state.new(field.new(M.shut(grid, scene.exits))),
        bots = {},
        order = {},
        queue = {},
        seen = {},
        sighted = {},
        cadence = {},
        log = {},
        cost = {
            legs = { count = 0, total = 0, worst = 0 },
            hands = { count = 0, total = 0, worst = 0 },
            tactics = { count = 0, total = 0, worst = 0 }
        },
        latency = scene.latency or 0,
        lags = scene.lags or { 0 },
    }, Stage)
    stage.crew.map      = scene.map
    stage.crew.margin   = scene.margin or (2 * stage.latency + TICK)
    stage.crew.onward   = scene.onward ~= nil and { map = scene.onward } or nil
    stage.crew.last     = scene.last == true
    stage.crew.gate     = scene.gate == true or nil
    stage.crew.plan     = scene.lap ~= nil and { lap = scene.lap } or nil
    stage.crew.standing = {}
    for _, at in ipairs(scene.npcs or {}) do
        local body = { x = at[1], y = at[2], oid = - #stage.crew.standing - 1, facade = {}, is = function() return false end }
        world.map:enter(body)
        table.insert(stage.crew.standing, body)
    end
    stage.crew.entered, stage.crew.scouted = 0, {}
    stage.crew.route                       = function(map)
        return map
    end
    local strike                           = world.strike
    world.strike                           = function(self, mob, direction, victim)
        local bot = stage.bots[victim.label]
        if bot ~= nil then
            bot.attacked = bot.attacked + 1
            if stage.scene.trace and bot.attacked == 1 then
                for _, frame in ipairs(stage.frames or {}) do
                    table.insert(stage.log, frame)
                end
                table.insert(stage.log, stage:frame())
            end
            stage:note("attacked", victim.label, string.format("mob %d at %d,%d me %d,%d", mob.oid, mob.x, mob.y, victim.x, victim.y))
        end
        return strike(self, mob, direction, victim)
    end
    world.group                            = function()
        return stage:group()
    end
    world.named                            = function(name)
        for _, bot in pairs(stage.bots) do
            if bot.life.label == name then
                return bot.life.facade
            end
        end
    end
    for _, entry in ipairs(scene.crew) do
        stage:join(entry)
    end
    for _, entry in ipairs(scene.mobs or {}) do
        stage:spawn(entry[1], entry[2], entry[3])
    end
    local map, used = stage.crew.field, {}
    for _, bot in pairs(stage.bots) do
        used[bot.life.y * map.width + bot.life.x] = true
    end
    for _, entry in ipairs(scene.scatter or {}) do
        local left = entry[2]
        while left > 0 do
            local x, y = world:random(0, map.width - 1), world:random(0, map.height - 1)
            local key  = y * map.width + x
            if map.open[key] and used[key] == nil then
                used[key] = true
                stage:spawn(entry[1], x, y)
                left = left - 1
            end
        end
    end
    return stage
end

function Stage:note(kind, who, detail)
    if self.scene.trace then
        table.insert(self.log, string.format("%6d %-9s %-10s %s", self.world.now, kind, tostring(who), tostring(detail or "")))
    end
end

function Stage:frame()
    local map, rows = self.world.map, {}
    for y = 0, map.height - 1 do
        local row = {}
        for x = 0, map.width - 1 do
            row[x + 1] = map:open(x, y) and "." or "#"
        end
        rows[y + 1] = row
    end
    for _, mob in pairs(self.world.mobs) do
        rows[mob.y + 1][mob.x + 1] = "m"
    end
    for index, name in ipairs(self.order) do
        local life = self.bots[name].life
        if life.dead == false then
            rows[life.y + 1][life.x + 1] = tostring(index)
        end
    end
    local kept = {}
    for y, row in ipairs(rows) do
        local text = table.concat(row)
        if text:find("[m%d]") then
            table.insert(kept, string.format("%2d %s", y - 1, text))
        end
    end
    rows = kept
    return table.concat(rows, string.char(10))
end

function Stage:group()
    local names = {}
    for _, name in ipairs(self.order) do
        table.insert(names, self.bots[name].life.label)
    end
    return {
        members = function()
            return names
        end,
        nears = function(_, _, position)
            local lives = {}
            for _, name in ipairs(self.order) do
                local life = self.bots[name].life
                if self.world.map:near(life, { x = position[1], y = position[2] }) then
                    table.insert(lives, life.facade)
                end
            end
            return lives
        end,
    }
end

function Stage:join(entry)
    local profile  = assert(profiles[entry.profile], "unknown profile " .. tostring(entry.profile))
    local name     = entry.name or entry.profile
    local snap     = {
        self = {
            name = name,
            class = profile.class,
            level = profile.level,
            hp = profile.hp,
            max_hp = profile.hp,
            mp = profile.mp,
            max_mp = profile.mp,
            defense = profile.defense or 0,
            hit = profile.hit,
            dam = profile.dam,
            regen = profile.regen,
            promotion = profile.promotion
        },
        gear = {}
    }
    local life     = engine.character(self.world, snap, {})
    life.abilities = { str = profile.str, int = profile.int, dex = profile.dex }
    life.arm       = engine.arm(self.world, profile.weapon)
    if entry.mana ~= nil then
        life.mp = life.max_mp * entry.mana // 1
    end
    self.world:place(life, entry.x, entry.y)
    local member             = state.member(self.crew, name)
    member.x, member.y       = entry.x, entry.y
    member.hp, member.max_hp = life.hp, life.max_hp
    member.mp, member.max_mp = life.mp, life.max_mp
    for _, spell in ipairs(profile.spells) do
        member.spells[spell] = true
    end
    member.stock = {}
    for item, count in pairs(entry.stock or {}) do
        member.stock[item] = count
    end
    member.dry     = next(member.stock) == nil
    member.scrolls = entry.scrolls or { ["노란비서"] = 200 }
    member.defense = profile.defense or 0
    member.weapon  = profile.weapon ~= nil and profile.weapon.name or nil
    local learned  = {}
    for _, spell in ipairs(profile.spells) do
        table.insert(learned, { name = spell })
    end
    member.swing = body.swing({ spells = learned, self = { hit = profile.hit or 0, dam = profile.dam or 0 } }, profile.weapon)
    self.bots[name] = {
        name = name,
        life = life,
        member = member,
        attacked = 0,
        steps = 0,
        back = 0,
        rejected = 0,
        casts = {},
        swings = 0,
        legs_free = 0,
        legs_wake = 0,
        legs_rev = -1,
        hands_free = 0,
        hands_rev = -1,
        decisions = 0
    }
    table.insert(self.order, name)
end

function Stage:spawn(id, x, y)
    local data = assert(hunting.mobs[id], "unknown mob")
    local mob = self.world:spawn({ spawn = { rezen = 0, count = 0 }, data = data, alive = 0 }, x, y)
    if self.scene.stagger then
        mob.acted = -self.world:random(0, (data.speed or 1000) // 100) * 100
    end
    return mob
end

function Stage:fate(member)
    local crew, beside = self.crew, 0
    for _, mob in pairs(crew.mobs) do
        if math.abs(mob.x - member.x) + math.abs(mob.y - member.y) == 1 then
            beside = beside + 1
        end
    end
    local alive, sight, mana = 0, 0, 0
    for _, name in ipairs(crew.menders or {}) do
        local healer = crew.members[name]
        if healer ~= member and healer.dead ~= true then
            alive = alive + 1
            if field.sees(crew.field, healer.x, healer.y, member.x, member.y) then
                sight = sight + 1
                if healer.mp >= crew.orders[name].steady.mp then
                    mana = mana + 1
                end
            end
        end
    end
    local bot = self.bots[member.name]
    return string.format("beside%d healers%d/%d/%d cast%dms room%d", beside, alive, sight, mana, self.world.now - (bot.cast_at or 0),
        crew.field.faces[member.y * crew.field.width + member.x])
end

function Stage:cursed(mob)
    for _, group in ipairs(combat.debuffs) do
        for _, name in ipairs(group) do
            if mob.buffs[name] ~= nil then
                return true
            end
        end
    end
    return false
end

local MARKED = {}
for name, spell in pairs(magic.spells) do
    if spell.mark ~= nil then
        MARKED[name] = spell.mark.buff
    elseif spell.paralysis == true or spell.dot ~= nil then
        MARKED[name] = name
    end
end

function Stage:marks(mob)
    local marks = {}
    for name, buff in pairs(MARKED) do
        local held = mob.buffs[buff]
        if held ~= nil then
            marks[name] = held.expires
        end
    end
    return marks
end

function Stage:watched(x, y)
    if self.scene.sight ~= true then
        return true
    end
    for _, bot in pairs(self.bots) do
        if bot.left == nil and field.sees(self.crew.field, bot.life.x, bot.life.y, x, y) then
            return true
        end
    end
    return false
end

function Stage:picture()
    local world, picture = self.world, { mobs = {}, members = {}, alive = {} }
    for oid, mob in pairs(world.mobs) do
        picture.alive[oid] = true
        local shown = self.scene.sight ~= true
        for _, bot in pairs(self.bots) do
            if shown == false and bot.left == nil and field.sees(self.crew.field, bot.life.x, bot.life.y, mob.x, mob.y) then
                shown = true
            end
        end
        picture.mobs[oid] = shown and {
            id = mob.data.id,
            x = mob.x,
            y = mob.y,
            acted = mob.acted,
            face = mob.facing + 1,
            hp = mob.hp,
            speed = mob.data.speed or 1000,
            max_hp = mob.max_hp,
            damage = rain.blow(mob.data),
            defense = mob.data.defense or 0,
            ward = mob.data.ward or 0,
            marks = self:marks(mob),
            chants = mob.chants,
            resists = mob.resists,
            spell_resists = mob.spell_resists,
            cursed = self:cursed(mob)
        } or nil
    end
    for name, bot in pairs(self.bots) do
        local life = bot.life
        local buffs = {}
        for label, buff in pairs(life.buffs) do
            buffs[label] = buff.expires
        end
        picture.members[name] = {
            hp = life.hp,
            mp = life.mp,
            dead = life.dead or (bot.left ~= nil and bot.crossed == nil and bot.out == nil),
            delays = life.delays,
            x = life.x,
            y =
                life.y,
            buffs = buffs
        }
    end
    return picture
end

function Stage:bury(bot)
    local life, member = bot.life, bot.member
    if member.dead then
        if bot.lain ~= true then
            bot.lain = true
            if next(member.stock) ~= nil then
                bot.grave    = { x = life.x, y = life.y, stock = member.stock, map = self.crew.map, own = true, oid = -1, oids = {}, price = 0, since = self.world.now }
                member.stock = {}
                member.dry   = true
            end
        end
    else
        bot.lain = nil
        if bot.grave ~= nil and life.x == bot.grave.x and life.y == bot.grave.y then
            member.stock = bot.grave.stock
            member.dry   = false
            bot.grave    = nil
            self:note("bury", bot.name, life.x .. "," .. life.y)
        end
    end
    member.buried = bot.grave
    member.lost   = member.dead ~= true and bot.grave or nil
    member.corpse = member.lost
    member.piles  = member.lost ~= nil and { bot.grave } or nil
end

function Stage:observe()
    local crew, world = self.crew, self.world
    local picture     = self:picture()
    if self.latency > 0 then
        table.insert(self.seen, { at = world.now, picture = picture })
        while #self.seen > 1 and self.seen[2].at <= world.now - self.latency do
            table.remove(self.seen, 1)
        end
        if self.seen[1].at > world.now - self.latency then
            crew.now = world.now
            return
        end
        picture = self.seen[1].picture
    end
    local changed, hunting = false, false
    for _, bot in pairs(self.bots) do
        hunting = hunting or bot.out == nil
    end
    for oid, seen in pairs(picture.mobs) do
        if tactics.reached(crew, seen.x, seen.y) == false then
            picture.mobs[oid] = nil
            changed           = changed or crew.mobs[oid] ~= nil
            crew.mobs[oid]    = nil
        end
    end
    for oid, seen in pairs(picture.mobs) do
        local mob = crew.mobs[oid]
        if mob == nil then
            mob               = { oid = oid, period = seen.speed, acted = seen.acted }
            crew.mobs[oid]    = mob
            self.sighted[oid] = self.sighted[oid] or hunting
            changed           = true
        end
        if mob.acted ~= seen.acted then
            local gap = seen.acted - mob.acted
            if gap >= seen.speed and gap < (self.cadence[seen.id] or 2 * seen.speed) then
                self.cadence[seen.id] = gap
            end
            mob.acted = seen.acted
            changed   = true
        end
        mob.period = self.cadence[seen.id] or seen.speed
        if mob.x ~= seen.x or mob.y ~= seen.y or mob.hp ~= seen.hp then
            changed = true
        end
        if mob.cursed ~= seen.cursed then
            changed = true
        end
        mob.x, mob.y, mob.hp, mob.max_hp, mob.damage, mob.cursed, mob.id = seen.x, seen.y, seen.hp, seen.max_hp, seen.damage, seen.cursed, seen.id
        mob.defense, mob.ward, mob.marks                                 = seen.defense, seen.ward, seen.marks
        mob.chants = seen.chants
        mob.face                                                         = seen.face
        mob.resists, mob.spell_resists                                   = seen.resists, seen.spell_resists
    end
    for oid, mob in pairs(crew.mobs) do
        if picture.mobs[oid] == nil and (picture.alive[oid] == nil or self:watched(mob.x, mob.y) or tactics.sought(crew, oid) == false) then
            if picture.alive[oid] == nil then
                tactics.raze(crew, { oid = oid, id = mob.id, at = crew.now })
            end
            crew.lost[oid] = picture.alive[oid] and tactics.hunted(crew, mob) and crew.now or nil
            crew.mobs[oid] = nil
            changed        = true
        end
    end
    for oid in pairs(crew.lost) do
        if crew.mobs[oid] ~= nil or picture.alive[oid] == nil then
            crew.lost[oid] = nil
        end
    end
    for name, seen in pairs(picture.members) do
        local member = crew.members[name]
        if member.hp ~= seen.hp or member.mp ~= seen.mp or member.dead ~= seen.dead then
            changed = true
        end
        if seen.dead and member.dead ~= true and self.bots[name].left == nil then
            self.bots[name].fate  = self:fate(member)
            self.bots[name].falls = (self.bots[name].falls or 0) + 1
        end
        member.hp, member.mp, member.dead = seen.hp, seen.mp, seen.dead
        self:bury(self.bots[name])
        member.buffs                      = seen.buffs
        for spell, at in pairs(seen.delays) do
            member.ready[spell] = at
        end
    end
    crew.now = world.now
    if changed then
        crew.rev = crew.rev + 1
        occupy(crew)
    end
end

function Stage:send(bot, action)
    if action.recall == true then
        local crew, me                          = self.crew, bot.member
        bot.left, bot.out, me.out, me.elsewhere = crew.now, crew.now, true, 0
        crew.rev                                = crew.rev + 1
        self.world:remove(bot.life)
        occupy(crew)
        self:note("out", bot.name, (action.spell or action.item) .. " " .. tostring(crew.leaving))
        return
    end
    action.bot = bot
    action.due = self.world.now + self.latency
    table.insert(self.queue, action)
end

function Stage:stride(bot, direction, wake)
    local crew, me = self.crew, bot.member
    local tx, ty   = field.walk(crew.field, me.x, me.y, direction)
    if tx == nil then
        return
    end
    local key = ty * crew.field.width + tx
    if crew.taken[key] ~= nil then
        self:note("BADSTEP", bot.name, string.format("from %d,%d dir %d taken by %s", me.x, me.y, direction, tostring(crew.taken[key].oid or crew.taken[key].name)))
    end
    me.x, me.y, me.heading, me.facing = tx, ty, direction, direction
    crew.rev                          = crew.rev + 1
    occupy(crew)
    local lag     = #self.lags > 1 and self.lags[self.world:random(1, #self.lags)] or self.lags[1]
    bot.legs_free = math.max(crew.now + crew.pace + lag, wake or 0)
    self:send(bot, { kind = "step", direction = direction })
end

function Stage:apply(action)
    local world, bot = self.world, action.bot
    local life       = bot.life
    local DIRECTION  = world.enums.DIRECTION
    if life.dead and action.kind ~= "cast" and action.kind ~= "step" then
        return
    end
    if action.kind == "step" then
        if world:move(life, DIRECTION[field.NAMES[action.direction]]) then
            bot.steps = bot.steps + 1
            local key = life.x .. "," .. life.y
            if bot.before == key then
                bot.back = bot.back + 1
            end
            bot.before, bot.last = bot.last, key
            self:note("step", bot.name, key)
        else
            bot.rejected               = bot.rejected + 1
            bot.member.x, bot.member.y = life.x, life.y
            self.crew.rev              = self.crew.rev + 1
            occupy(self.crew)
            local tx, ty = life.x + field.DX[action.direction], life.y + field.DY[action.direction]
            local who    = "none"
            for oid, mob in pairs(world.mobs) do
                if mob.x == tx and mob.y == ty then
                    local seen = self.crew.mobs[oid]
                    who = string.format("mob %d crew sees %s,%s acted %s/%s", oid, seen and seen.x, seen and seen.y, seen and seen.acted, mob.acted)
                end
            end
            self:note("rejected", bot.name, action.direction .. " " .. who)
        end
        return
    end
    if action.face ~= nil then
        life.facing       = DIRECTION[field.NAMES[action.face]]
        bot.member.facing = action.face
    end
    if action.kind == "cast" then
        local target = action.target ~= nil and self.bots[action.target] or nil
        local prey   = action.prey ~= nil and world.mobs[action.prey] or nil
        local hp, mp = life.hp, life.mp
        local x, y   = life.x, life.y
        local before = target ~= nil and target.life.hp or nil
        casting.cast(world, life.facade, action.spell, (target ~= nil and target.life.facade) or (prey ~= nil and prey.facade) or nil)
        local record = bot.casts[action.spell] or { sent = 0, landed = 0, healed = 0, spilled = 0 }
        record.sent  = record.sent + 1
        if life.hp ~= hp or life.mp ~= mp then
            record.landed = record.landed + 1
        end
        if target ~= nil and action.amount ~= nil and life.mp ~= mp then
            local gained   = target.life.hp - before
            record.healed  = record.healed + gained
            record.spilled = record.spilled + (action.amount - gained)
        end
        bot.casts[action.spell] = record
        bot.cast_at             = self.world.now
        if life.x ~= x or life.y ~= y then
            bot.member.x, bot.member.y = life.x, life.y
            bot.member.facing          = life.facing + 1
            self.crew.rev              = self.crew.rev + 1
            occupy(self.crew)
        end
        self:note("cast", bot.name, action.spell .. (action.target ~= nil and ("→" .. action.target) or "") .. (action.count ~= nil and (" x" .. action.count) or ""))
    elseif action.kind == "swing" then
        world:swing(life)
        bot.swings = bot.swings + 1
    elseif action.kind == "drink" then
        local left = bot.member.stock[action.item] or 0
        if left > 0 then
            bot.member.stock[action.item] = left > 1 and left - 1 or nil
            bot.member.dry                = next(bot.member.stock) == nil
            life.mp                       = math.min(life.max_mp, life.mp + (items[action.item].mp or 0))
        end
    end
end

function Stage:timed(kind, call, ...)
    local start         = clock()
    local first, second = call(...)
    local spent         = clock() - start
    local cost          = self.cost[kind]
    cost.count          = cost.count + 1
    cost.total          = cost.total + spent
    if spent > cost.worst then
        cost.worst = spent
    end
    return first, second
end

function Stage:quit(bot)
    local crew, me = self.crew, bot.member
    local why      = bot.left == nil and online.yield(crew, me) or nil
    if why ~= "DEAD" and why ~= "ALONE" then
        return
    end
    bot.left, me.dead, me.away = crew.now, true, true
    crew.rev                   = crew.rev + 1
    self.world:remove(bot.life)
    occupy(crew)
    self:note("quit", bot.name, why)
end

function Stage:pulse(bot)
    local crew, now = self.crew, self.crew.now
    local me        = bot.member
    local order     = crew.orders[bot.name]
    if order == nil or bot.left ~= nil or (me.dead and crew.rising[bot.name] == nil) then
        return
    end
    if me.dead then
        if now >= bot.legs_free then
            local direction = self:timed("legs", legs.run, crew, me, order)
            bot.legs_free   = now + crew.pace
            if direction ~= nil then
                self:stride(bot, direction)
            end
        end
        if now >= bot.hands_free then
            local action   = self:timed("hands", hands.run, crew, me, order)
            bot.hands_free = now + crew.beat
            if action ~= nil then
                self:send(bot, action)
            end
        end
        return
    end
    if (now >= bot.legs_free and (crew.rev ~= bot.legs_rev or now >= bot.legs_wake)) or (me.boxed == true and legs.boxed(crew, me, order) == false) then
        local direction, wake = self:timed("legs", legs.run, crew, me, order)
        bot.legs_rev          = crew.rev
        bot.legs_wake         = wake or math.huge
        bot.legs_free         = math.min(now + crew.pace, bot.legs_wake)
        bot.decisions         = bot.decisions + 1
        if direction ~= nil and legs.exits(crew, me, order, direction) and order.retreat ~= true and crew.leaving == nil then
            bot.left, bot.crossed, me.elsewhere = now, now, crew.bound.map
            crew.rev                            = crew.rev + 1
            self.world:remove(bot.life)
            occupy(crew)
            self:note("crossed", bot.name, me.x .. "," .. me.y)
        elseif direction ~= nil and legs.exits(crew, me, order, direction) and crew.leaving ~= nil then
            bot.left, bot.out, me.out, me.elsewhere = now, now, true, 0
            crew.rev                                = crew.rev + 1
            self.world:remove(bot.life)
            occupy(crew)
            self:note("out", bot.name, crew.leaving)
        elseif direction ~= nil and legs.exits(crew, me, order, direction) then
            bot.left, me.dead, me.away = now, true, true
            crew.rev                   = crew.rev + 1
            self.world:remove(bot.life)
            occupy(crew)
            self:note("left", bot.name, me.x .. "," .. me.y)
        elseif direction ~= nil then
            self:stride(bot, direction, wake)
        end
    end
    if now >= bot.hands_free and (crew.rev ~= bot.hands_rev or now >= (bot.hands_wake or math.huge)) then
        local action, wake = self:timed("hands", hands.run, crew, me, order)
        bot.hands_rev      = crew.rev
        bot.hands_wake     = math.min(wake or math.huge, (me.swung or 0) > now and me.swung or math.huge, (me.casting or 0) > now and me.casting or math.huge)
        if action ~= nil then
            me.swung       = action.kind == "swing" and now + crew.swing or me.swung
            me.casting     = action.kind ~= "swing" and action.kind ~= "turn" and now + crew.beat or me.casting
            bot.hands_free = math.min(action.kind == "swing" and math.max(me.casting or 0, now) or math.max(me.casting or 0, now + crew.beat),
                me.nigh == true and math.max(me.swung or now, now) or math.huge)
            bot.hands_wake = bot.hands_free
            if action.face ~= nil then
                me.facing = action.face
            end
            self:send(bot, action)
        end
    end
end

function Stage:deliver()
    local rest = {}
    for _, action in ipairs(self.queue) do
        if action.due <= self.world.now then
            self:apply(action)
        else
            table.insert(rest, action)
        end
    end
    self.queue = rest
end

function Stage:fell()
    local world, crew = self.world, self.crew
    for name, at in pairs(self.scene.fall or {}) do
        local life = self.bots[name].life
        if world.now >= at and life.dead ~= true then
            life.hp, life.dead      = 0, true
            crew.members[name].away = true
            world:remove(life)
        end
    end
end

function Stage:run()
    local world, crew = self.world, self.crew
    local span        = self.scene.span * 1000
    crew.beat         = self.scene.beat or 1000 / 3
    crew.swing        = self.scene.swing or 500
    self:fell()
    self:observe()
    occupy(crew)
    local plan = -1
    while world.now < span do
        world:advance(TICK)
        self:fell()
        for name, at in pairs(self.scene.short or {}) do
            if world.now >= at and crew.members[name].short ~= true then
                crew.members[name].short = true
                crew.rev                 = crew.rev + 1
            end
        end
        for name, at in pairs(self.scene.drop or {}) do
            local bot = self.bots[name]
            if world.now >= at and bot.dropped ~= true then
                bot.dropped                = true
                bot.life.hp, bot.life.dead = 0, true
                bot.life.mp                = (self.scene.drain or {})[name] or bot.life.mp
                bot.life.died              = world.now
                world.map:leave(bot.life)
            end
        end
        self:deliver()
        self:observe()
        if plan ~= crew.rev then
            self:timed("tactics", tactics.review, crew)
            plan = crew.rev
            for _, member in pairs(crew.members) do
                member.told = crew.leaving ~= nil and { why = crew.leaving, at = (member.told or {}).at or crew.now } or nil
            end
        end
        for _, name in ipairs(self.order) do
            local bot = self.bots[name]
            bot.down  = (bot.down or 0) + ((bot.life.dead or (bot.left ~= nil and bot.crossed == nil and bot.out == nil)) and TICK or 0)
            self:quit(self.bots[name])
            self:pulse(self.bots[name])
        end
        self:deliver()
        self:spread()
        if self.scene.trace and world.now % 1000 == 0 then
            self.frames = self.frames or {}
            table.insert(self.frames, "t=" .. world.now .. string.char(10) .. self:frame())
            if #self.frames > 4 then
                table.remove(self.frames, 1)
            end
        end
        if self.scene.trace and world.now % 2000 == 0 then
            local parts = {}
            for _, name in ipairs(self.order) do
                local life, member = self.bots[name].life, crew.members[name]
                table.insert(parts, string.format("%s@%d,%d hp%d%% mp%d%%%s%s", name, life.x, life.y, life.hp * 100 // life.max_hp,
                    life.mp * 100 // life.max_mp, member.cornered ~= nil and (" C" .. member.cornered) or "", life.dead and " DEAD" or ""))
            end
            self:note("state", "", table.concat(parts, "  "))
        end
        if self.scene.shots ~= nil and self.scene.shots[world.now] then
            table.insert(self.log, "t=" .. world.now .. string.char(10) .. self:frame())
        end
    end
    return self:report()
end

function Stage:spread()
    local crew = self.crew
    local lead = crew.lead ~= nil and crew.members[crew.lead] or nil
    if lead == nil or lead.dead == true then
        return
    end
    for _, name in ipairs(crew.menders or {}) do
        local healer = crew.members[name]
        local bot    = self.bots[name]
        if healer.dead ~= true and bot ~= nil then
            bot.watched = (bot.watched or 0) + 1
            if field.sees(crew.field, healer.x, healer.y, lead.x, lead.y) == false then
                bot.apart = (bot.apart or 0) + 1
            end
        end
    end
end

function Stage:report()
    local report = { span = self.scene.span, kills = 0, mobs = 0, spared = 0, bots = {}, cost = {}, log = self.log }
    for oid in pairs(self.world.mobs) do
        report.mobs = report.mobs + 1
        if self.sighted[oid] then
            report.spared = report.spared + 1
        end
    end
    for kind, cost in pairs(self.cost) do
        report.cost[kind] = { count = cost.count, mean = cost.count > 0 and cost.total / cost.count * 1000 or 0, worst = cost.worst * 1000 }
    end
    local spent = 0
    for _, cost in pairs(self.cost) do
        spent = spent + cost.total
    end
    report.load = spent * 1000 / (self.scene.span * #self.order)
    for _, name in ipairs(self.order) do
        local bot         = self.bots[name]
        local life        = bot.life
        report.kills      = report.kills + life.stats.kills
        report.bots[name] = {
            attacked = bot.attacked,
            struck = life.stats.struck,
            taken = life.stats.taken,
            dead = life.dead,
            left = bot.left ~= nil and bot.crossed == nil and bot.out == nil and 1 or 0,
            out = bot.out ~= nil and 1 or 0,
            crossed = bot.crossed ~= nil and 1 or 0,
            crossed_at = bot.crossed,
            hp = life.hp,
            mp = life.mp,
            steps = bot.steps,
            back = bot.back,
            rejected = bot.rejected,
            casts = bot.casts,
            swings = bot.swings,
            kills = life.stats.kills,
            dealt = life.stats.dealt,
            decisions = bot.decisions,
            died = life.died,
            fate = bot.fate,
            falls = bot.falls or 0,
            down = (bot.down or 0) / 1000,
            apart = (bot.apart or 0) * 100 / math.max(bot.watched or 0, 1)
        }
    end
    return report
end

return M
