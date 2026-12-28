local balance = require("crew.data.balance")
local combat  = require("crew.data.combat")
local growth  = require("crew.data.growth")
local hunting = require("crew.data.hunting")
local mapping = require("sim.world.map")
local objects = require("sim.world.objects")
local runtime = require("sim.world.runtime")
local spells  = require("sim.world.spells")

local M = {}

local RULES = {
    tick = 100,
    concast = 1000,
    lock = 5000,
    switch = { melee = 1.1, ranged = 1.3 },
    flee = 0.2,
    recovery = balance.recovery,
    limit = 3.3,
}

local World = {}
World.__index = World

local function truncate(value)
    return value < 0 and math.ceil(value) or math.floor(value)
end

local function weapon(item, enums)
    if item == nil or item.small == nil then
        return nil
    end
    local kinds = { [0] = "NORMAL", [1] = "SPEAR", [2] = "BOW", [3] = "FAN" }
    local kind  = kinds[(item.dress or 0) // 10000] or "UNKNOWN"
    return { id = item.id, name = item.name, weapon = enums.WEAPON_TYPE[kind], small = item.small, large = item.large, sound = item.sound or 0 }
end

function M.new(options)
    local enums   = runtime.enums()
    local world   = setmetatable({
        enums = enums,
        now = 0,
        options = options,
        mobs = {},
        killed = {},
        rezens = {},
        characters = {},
        serial = 0,
        stats = { swings = 0, hits = 0, misses = 0, struck = 0, taken = 0, kills = 0, exp = 0 },
    }, World)
    world.map     = mapping.new(options.map, options.grid, enums)
    world.surface = nil
    world.runtime = runtime.new({
        siege_active = function()
            return false
        end,
        id2spell = function(id)
            return spells.find(world, id)
        end,
        name2ch = function(name)
            return world.named ~= nil and world.named(name) or nil
        end,
        name2spell = function(name)
            return spells.model(world, name)
        end,
    })
    math.randomseed(options.seed or 1)
    local placed = {}
    for _, mob in ipairs(options.placed or {}) do
        if mob.map == options.map then
            placed[mob.id] = placed[mob.id] or {}
            table.insert(placed[mob.id], mob)
        end
    end
    for _, spawn in ipairs(world.map.spawns) do
        local data = hunting.mobs[spawn.mob]
        if data ~= nil then
            local rezen = { spawn = spawn, data = data, alive = 0, due = nil }
            table.insert(world.rezens, rezen)
            local fixed = placed[data.id] or {}
            placed[data.id] = nil
            for _, mob in ipairs(fixed) do
                world:spawn(rezen, mob.x, mob.y)
            end
            world:populate(rezen, math.max(0, math.ceil(spawn.count * (options.sparse or 1)) - #fixed))
        end
    end
    return world
end

function World:random(low, high)
    return math.random(low, high)
end

function World:populate(rezen, count)
    local spawn            = rezen.spawn
    local vacant, walkable = {}, {}
    local width            = math.max(spawn.x1 - spawn.x0, 1)
    local height           = math.max(spawn.y1 - spawn.y0, 1)
    for dy = 0, height - 1 do
        for dx = 0, width - 1 do
            local x, y = spawn.x0 + dx, spawn.y0 + dy
            if self.map:open(x, y) then
                table.insert(walkable, { x, y })
                if self.map:vacant(x, y) then
                    table.insert(vacant, { x, y })
                end
            end
        end
    end
    for _ = 1, count do
        local pool = #vacant > 0 and vacant or walkable
        if #pool == 0 then
            return
        end
        local index = self:random(1, #pool)
        local point = table.remove(pool, index)
        self:spawn(rezen, point[1], point[2])
    end
end

function World:spawn(rezen, x, y)
    self.serial = self.serial + 1
    local data  = rezen.data
    local mob   = objects.life(self, {
        type = self.enums.OBJECT_TYPE.MOB,
        oid = self.serial,
        label = data.name,
        data = data,
        x = x,
        y = y,
        facing = self.enums.DIRECTION.BOTTOM,
        hp = data.hp,
        max_hp = data.hp,
        defense = data.defense or 0,
        resists = data.resists or {},
        spell_resists = data.spell_resists or {},
        rezen = rezen,
        acted = self.now,
        damaged = {},
        lock = nil,
    })
    rezen.alive = rezen.alive + 1
    self.map:enter(mob)
    self.mobs[mob.oid] = mob
    return mob
end

function M.stats(snap)
    local table = (growth[snap.self.class] or {})[snap.self.level] or {}
    return { str = table.str or 0, int = table.int or 0, dex = table.dex or 0 }
end

function M.arm(world, item)
    return weapon(item, world.enums)
end

function M.character(world, snap, query)
    local enums = world.enums
    local item  = nil
    for _, slot in ipairs(snap.gear or {}) do
        if slot.type == "WEAPON" and slot.names[1] ~= nil then
            item = query.item(slot.names[1])
        end
    end
    world.serial = world.serial + 1
    local me     = objects.life(world, {
        type = enums.OBJECT_TYPE.CHARACTER,
        oid = world.serial,
        label = snap.self.name,
        class = snap.self.class,
        level = snap.self.level,
        exp = snap.self.exp or 0,
        hp = snap.self.hp,
        max_hp = snap.self.max_hp,
        mp = snap.self.mp or 0,
        max_mp = snap.self.max_mp or 0,
        defense = snap.self.defense or 0,
        hit_value = snap.self.hit or 0,
        dam_value = snap.self.dam or 0,
        regen = snap.self.regen or 0,
        abilities = M.stats(snap),
        promotion = snap.self.promotion or 0,
        resists = {},
        arm = weapon(item, enums),
        facing = enums.DIRECTION.BOTTOM,
        recovery = {},
        stats = { swings = 0, hits = 0, misses = 0, struck = 0, taken = 0, kills = 0, exp = 0, dealt = 0 },
    })
    return me
end

function World:place(object, x, y)
    object.x, object.y = x, y
    self.map:enter(object)
    self.characters[object] = true
end

function World:remove(object)
    self.map:leave(object)
    self.characters[object] = nil
end

function World:nearest(mob, adjacent)
    local best, distance = nil, nil
    for character in pairs(self.characters) do
        if self:visible(mob, character) and (adjacent == false or self:adjacent(mob, character) ~= nil) then
            local gap = math.abs(character.x - mob.x) + math.abs(character.y - mob.y)
            if distance == nil or gap < distance or (gap == distance and character.oid < best.oid) then
                best, distance = character, gap
            end
        end
    end
    return best
end

function World:roll(object, size)
    if object:is(self.enums.OBJECT_TYPE.MOB) then
        local data = object.data
        if data.damage <= (data.least or data.damage) then
            return data.damage
        end
        return (data.least or 0) + self:random(0, data.damage - (data.least or 0))
    end
    if object.arm == nil then
        return self:random(1, 5)
    end
    local range = size == self.enums.MOB_SIZE.SMALL and object.arm.small or object.arm.large
    local low   = math.max(1, range.min)
    local high  = math.max(low, range.max)
    return self:random(low, high)
end

function World:calculate(attacker, value, target, critical, rate, physical)
    local def     = target.defense
    local n       = truncate((100 - def) / 10)
    local percent = -125 + (n * (2 * 14.75 - (n - 1) / 2.0)) / 2.0
    local damage  = value - truncate(percent * (value / 100.0))
    local resist  = target.resists[physical and "PHYSICAL" or "MAGIC"] or 0
    damage        = math.floor(damage * (1.0 - resist))
    if physical and target.facing == attacker.facing then
        rate = rate * 2.0
    end
    if critical then
        rate = rate * 2.0
    end
    rate = rate / (target.derate / 1000.0)
    return math.max(0, math.floor(damage * rate))
end

function World:damage(attacker, target, value, options)
    if target.dead then
        return
    end
    local physical = options.physical ~= false
    local final    = options.fixed and value or self:calculate(attacker, value, target, options.critical == true, options.rate or 1.0, physical)
    local dealt    = target.invincible == true and 0 or math.min(final, target.hp)
    target.hp      = target.hp - dealt
    if target:is(self.enums.OBJECT_TYPE.MOB) then
        self:remember(target, attacker, dealt)
        if attacker ~= nil and attacker.stats ~= nil then
            attacker.stats.hits  = attacker.stats.hits + 1
            attacker.stats.dealt = attacker.stats.dealt + dealt
        end
        if target.hp == 0 then
            self:kill(target, attacker)
        end
    else
        target.stats.struck = target.stats.struck + 1
        target.stats.taken  = target.stats.taken + dealt
        if dealt > 0 then
            target.struck = self.now
        end
        if target.hp == 0 then
            target.dead = true
            target.died = self.now
            self.map:leave(target)
            local names = {}
            for name in pairs(target.buffs) do
                table.insert(names, name)
            end
            table.sort(names)
            for _, name in ipairs(names) do
                self:unbuff(target, name)
            end
        end
    end
end

function World:remember(mob, attacker, dealt)
    if attacker == nil then
        return
    end
    local record          = mob.damaged[attacker] or { damage = 0 }
    record.damage         = record.damage + (dealt or 0)
    mob.damaged[attacker] = record
    if self:held(mob) == false then
        mob.locked = self:retarget(mob)
    end
end

function World:kill(mob, killer)
    mob.dead = true
    self.map:leave(mob)
    self.mobs[mob.oid] = nil
    self.killed[mob.oid] = true
    local rezen = mob.rezen
    if rezen.due == nil then
        rezen.due = self.now + (rezen.spawn.rezen or 0) / (self.options.rezen_multiplier or 1)
    end
    rezen.alive = math.max(0, rezen.alive - 1)
    if killer ~= nil and killer.stats ~= nil then
        killer.stats.kills = killer.stats.kills + 1
        if self.share ~= nil then
            self.share(killer, mob.data.exp or 0)
        else
            self:award(killer, mob.data.exp or 0)
        end
    end
    mob.killer = killer
    if self.options.drops then
        self:scatter(mob)
    end
end

function World:scatter(mob)
    self.piles = self.piles or {}
    for _, drop in ipairs(mob.data.drops or {}) do
        if math.random() < drop.chance then
            self.pile_oid = (self.pile_oid or 0) + 1
            self.piles[self.pile_oid] = {
                oid = self.pile_oid,
                x = mob.x,
                y = mob.y,
                names = { drop.name },
                count = drop.count,
                capacity = drop.capacity,
            }
        end
    end
end

function World:award(character, exp)
    local multiplier = self.options.exp_multiplier or 1
    local value      = math.floor(exp * multiplier)
    local table      = growth[character.class] or {}
    local current    = table[character.level]
    if self.options.exp_limit ~= false and current ~= nil and table[character.level + 1] ~= nil then
        value = math.min(value,
            math.floor((table[character.level + 1].exp - current.exp) / 100.0 * RULES.limit * multiplier + 1))
    end
    character.exp       = character.exp + value
    character.stats.exp = character.stats.exp + value
    while table[character.level + 1] ~= nil and character.exp >= table[character.level + 1].exp do
        local now, after = table[character.level], table[character.level + 1]
        character.max_hp = character.max_hp + after.hp - now.hp
        character.max_mp = character.max_mp + after.mp - now.mp
        character.hp     = character.max_hp
        character.mp     = character.max_mp
        character.grown  = character.grown or { str = 0, int = 0, dex = 0 }
        for _, key in ipairs({ "str", "int", "dex" }) do
            character.grown[key] = character.grown[key] + after[key] - now[key]
        end
        character.level = character.level + 1
    end
end

local function distance(a, b)
    return math.abs(a.x - b.x) + math.abs(a.y - b.y)
end

function World:present(target)
    if target == nil or target.dead then
        return false
    end
    return target.data ~= nil or self.characters[target] == true
end

function World:adjacent(mob, target)
    local DIRECTION = self.enums.DIRECTION
    if self:present(target) == false or distance(mob, target) ~= 1 then
        return nil
    end
    if target.x < mob.x then
        return DIRECTION.LEFT
    elseif target.x > mob.x then
        return DIRECTION.RIGHT
    elseif target.y < mob.y then
        return DIRECTION.TOP
    end
    return DIRECTION.BOTTOM
end

function World:shut(object, x, y)
    if self.characters[object] == true then
        return object.covered == true
    end
    for character in pairs(self.characters) do
        if character.covered == true and character.dead ~= true then
            local leaving  = math.abs(object.x - character.x) + math.abs(object.y - character.y) == 1
            local entering = math.abs(x - character.x) + math.abs(y - character.y) <= 1
            if leaving or entering then
                return true
            end
        end
    end
    return false
end

function World:move(object, direction)
    if object.paralyzed or (object.data ~= nil and self:blinded(object)) then
        return false
    end
    local allowed, x, y = self.map:passable(object.x, object.y, direction, object)
    if allowed ~= true or self:shut(object, x, y) then
        return false
    end
    object.facing = direction
    self.map:shift(object, x, y)
    return true
end

function World:wander(mob)
    self:move(mob, self:random(0, 3))
end

function World:approach(mob, target)
    local DIRECTION = self.enums.DIRECTION
    local order     = self:random(0, 1) == 1 and { "x", "y" } or { "y", "x" }
    for _, axis in ipairs(order) do
        if axis == "x" then
            if mob.x > target.x and self:move(mob, DIRECTION.LEFT) then
                return true
            end
            if mob.x < target.x and self:move(mob, DIRECTION.RIGHT) then
                return true
            end
        else
            if mob.y > target.y and self:move(mob, DIRECTION.TOP) then
                return true
            end
            if mob.y < target.y and self:move(mob, DIRECTION.BOTTOM) then
                return true
            end
        end
    end
    return false
end

function World:flee(mob, target)
    local DIRECTION = self.enums.DIRECTION
    local count     = self:random(0, 1) == 1 and 2 or 1
    for _ = 1, count do
        local before = distance(mob, target)
        local moved  = false
        for _, want in ipairs({ 1, 0, -1 }) do
            if moved then
                break
            end
            for _, direction in ipairs({ DIRECTION.LEFT, DIRECTION.TOP, DIRECTION.RIGHT, DIRECTION.BOTTOM }) do
                local allowed, x, y = self.map:passable(mob.x, mob.y, direction, mob)
                if allowed == true and math.abs(x - target.x) + math.abs(y - target.y) - before == want and self:move(mob, direction) then
                    moved = true
                    break
                end
            end
        end
    end
end

function World:visible(mob, target)
    return self:present(target) and self.map:sight(mob, target)
end

function World:forget(mob)
    for attacker in pairs(mob.damaged) do
        if self:present(attacker) == false then
            mob.damaged[attacker] = nil
        end
    end
end

function World:strongest(mob, adjacent)
    local best, most = nil, 0
    for attacker, record in pairs(mob.damaged) do
        if self:visible(mob, attacker) and (adjacent == false or self:adjacent(mob, attacker) ~= nil) and (record.damage > most or (record.damage == most and best ~= mob.locked and (attacker == mob.locked or (best ~= nil and attacker.oid < best.oid)))) then
            best, most = attacker, record.damage
        end
    end
    return best
end

function World:retarget(mob)
    local current = mob.locked
    local leader  = self:strongest(mob, false)
    if leader == nil or current == nil or current == leader then
        return leader or current
    end
    local margin = self:adjacent(mob, leader) ~= nil and RULES.switch.melee or RULES.switch.ranged
    local held   = (mob.damaged[current] or { damage = 0 }).damage
    return mob.damaged[leader].damage > held * margin and leader or current
end

function World:sighted(mob)
    return self:retarget(mob) or self:nearest(mob, false)
end

function World:ranged(mob)
    return self:strongest(mob, true) or self:nearest(mob, true)
end

function World:lock(mob, target)
    mob.locked = target
end

function World:provoke(mob, target)
    mob.locked   = target
    mob.provoked = { target = target, at = self.now }
end

function World:held(mob)
    local provoked = mob.provoked
    return mob.locked ~= nil and provoked ~= nil and mob.locked == provoked.target and self.now - provoked.at <= RULES.lock
end

function World:strike(mob, direction, victim)
    mob.facing = direction
    self:attack(mob, victim)
end

function World:attack(object, victim)
    local MOB       = self.enums.OBJECT_TYPE.MOB
    local CHARACTER = self.enums.OBJECT_TYPE.CHARACTER
    local DIRECTION = self.enums.DIRECTION
    local function total()
        local effect = { rate = 1, side = false, back = false, swings = 0 }
        for _, buff in pairs(object.buffs) do
            local strike  = buff.strike or {}
            effect.rate   = effect.rate * (strike.rate or 1)
            effect.side   = effect.side or strike.side == true
            effect.back   = effect.back or strike.back == true
            effect.swings = effect.swings + (strike.swings or 0)
        end
        return effect
    end
    local function first(direction, range)
        local x, y = object.x, object.y
        for _ = 1, range do
            x, y = self.map:step(x, y, direction)
            if self.map:inside(x, y) == false then
                return nil
            end
            local found = self.map:at(x, y, MOB)[1]
            if found ~= nil then
                return found
            end
        end
        return nil
    end
    local arm  = object.arm
    local bow  = arm ~= nil and arm.weapon == self.enums.WEAPON_TYPE.BOW
    local hits = 0
    for _ = 0, total().swings do
        if object.dead then
            break
        end
        local effect  = total()
        local targets = {}
        if bow then
            targets[1] = { target = first(object.facing, combat.bow_range), facing = "front" }
        else
            targets[1] = { target = victim or first(object.facing, 1), facing = "front" }
            local horizontal = object.facing == DIRECTION.LEFT or object.facing == DIRECTION.RIGHT
            if effect.side then
                local sides = horizontal and { DIRECTION.TOP, DIRECTION.BOTTOM } or { DIRECTION.LEFT, DIRECTION.RIGHT }
                for _, side in ipairs(sides) do
                    targets[#targets + 1] = { target = first(side, 1), facing = "side" }
                end
            end
            if effect.back then
                local back = ({ [DIRECTION.LEFT] = DIRECTION.RIGHT, [DIRECTION.TOP] = DIRECTION.BOTTOM, [DIRECTION.RIGHT] = DIRECTION.LEFT })[object.facing] or DIRECTION.TOP
                targets[#targets + 1] = { target = first(back, 1), facing = "back" }
            end
        end
        local landed = 0
        for _, entry in ipairs(targets) do
            local you      = entry.target
            local harmable = you ~= nil and you.dead == false and (you:is(MOB) or object:is(CHARACTER) == false)
            local missed   = false
            if harmable and object:is(CHARACTER) then
                local line = { from = combat.hit.front, chance = combat.hit.back.from, full = combat.hit.back.at }
                if entry.facing == "front" then
                    line = { from = combat.hit.floor, chance = combat.hit.min, full = combat.hit.front }
                elseif entry.facing == "side" then
                    line = { from = combat.hit.front, chance = combat.hit.side.from, full = combat.hit.side.at }
                end
                local rise   = math.floor(((object.hit_value or 0) - line.from) * (combat.hit.max - line.chance) / (line.full - line.from))
                local chance = math.max(combat.hit.min, math.min(combat.hit.max, line.chance + rise))
                missed       = math.random(100) > chance
            end
            if harmable and missed == false then
                local size  = you:is(MOB) and self.enums.MOB_SIZE[(you.data or {}).size or "SMALL"] or self.enums.MOB_SIZE.SMALL
                local bonus = (object.rate or 1000) / 1000.0 + (object.dam_value or 0) * combat.dam
                self:damage(object, you, self:roll(object, size), { critical = math.random() < combat.critical.chance, rate = effect.rate * bonus })
                landed = landed + 1
            end
        end
        local faded = {}
        for name, buff in pairs(object.buffs) do
            local strike = buff.strike or {}
            if strike.fade_action == true or (landed > 0 and strike.fade_hit == true) then
                faded[#faded + 1] = name
            end
        end
        table.sort(faded)
        for _, name in ipairs(faded) do
            self:unbuff(object, name)
        end
        hits = hits + landed
    end
    return hits
end

function World:chase(mob, target)
    if self:approach(mob, target) == false then
        self:wander(mob)
    end
end

local BEHAVIORS = {}

function BEHAVIORS.AGGRESSIVE(world, mob)
    local target = mob.locked
    if target == nil or target.dead or world:held(mob) == false then
        target = world:sighted(mob)
        if target ~= nil then
            world:lock(mob, target)
        end
    end
    if target == nil then
        world:wander(mob)
        return
    end
    local facing = world:adjacent(mob, target)
    if facing ~= nil then
        world:strike(mob, facing, target)
        return
    end
    if world:approach(mob, target) then
        return
    end
    local adjacent = world:ranged(mob)
    local beside   = adjacent ~= nil and world:adjacent(mob, adjacent) or nil
    if beside ~= nil then
        world:strike(mob, beside, adjacent)
    else
        world:wander(mob)
    end
end

function BEHAVIORS.RETALIATE(world, mob)
    local target = mob.locked
    if target == nil or target.dead then
        world:wander(mob)
        return
    end
    local facing = world:adjacent(mob, target)
    if facing ~= nil then
        world:strike(mob, facing, target)
    else
        world:chase(mob, target)
    end
end

function BEHAVIORS.RUN_AWAY(world, mob)
    local target = mob.locked
    if target == nil or target.dead or world:held(mob) == false then
        target = world:sighted(mob)
        if target ~= nil then
            world:lock(mob, target)
        end
    end
    if target == nil then
        world:wander(mob)
        return
    end
    if mob.hp / mob.max_hp <= RULES.flee then
        world:flee(mob, target)
        return
    end
    local facing = world:adjacent(mob, target)
    if facing ~= nil then
        world:strike(mob, facing, target)
    else
        world:chase(mob, target)
    end
end

function BEHAVIORS.STATIONARY(world, mob)
    local target = mob.locked
    if target == nil or target.dead or world:held(mob) == false then
        target = world:ranged(mob)
        if target ~= nil then
            world:lock(mob, target)
        end
    end
    local facing = world:adjacent(mob, target)
    if facing ~= nil then
        world:strike(mob, facing, target)
    end
end

function BEHAVIORS.NONE(world, mob)
    local target = mob.locked
    if target == nil or target.dead or world:held(mob) == false then
        target = world:strongest(mob, false)
    end
    if target == nil then
        mob.locked = nil
        world:wander(mob)
        return
    end
    world:lock(mob, target)
    world:flee(mob, target)
end

function BEHAVIORS.INERT()
end

function World:buff(object, spell, seconds, caster)
    local model = type(spell) == "string" and spells.model(self, spell) or spell
    if model == nil then
        return false
    end
    local existing = object.buffs[model.label]
    if existing ~= nil then
        existing.expires = self.now + seconds * 1000
        return true
    end
    object.buffs[model.label] = { model = model, expires = self.now + seconds * 1000, caster = caster }
    spells.hook(self, object.facade, model, "on_buff")
    return true
end

function World:delay(object, model, seconds)
    object.delays[model.label] = seconds > 0 and self.now + seconds * 1000 or nil
end

function World:unbuff(object, name)
    local buff = object.buffs[name]
    if buff == nil then
        return false
    end
    object.buffs[name] = nil
    spells.hook(self, object.facade, buff.model, "on_unbuff")
    return true
end

function World:concast(object)
    local names = {}
    for name in pairs(object.buffs) do
        table.insert(names, name)
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local buff   = object.buffs[name]
        local script = buff ~= nil and object.dead == false and self.now < buff.expires and spells.script(self, buff.model.key) or nil
        if script ~= nil and script.on_concast ~= nil then
            local caster = buff.caster ~= nil and buff.caster.world == self and buff.caster.facade or nil
            script.on_concast(object.facade, caster, {
                time = function(_, seconds)
                    if seconds == nil then
                        return math.max(0, buff.expires - self.now) // 1000
                    end
                    buff.expires = self.now + seconds * 1000
                end,
                model = function()
                    return buff.model
                end,
            })
        end
    end
end

function World:expire(object)
    for name, buff in pairs(object.buffs) do
        if self.now >= buff.expires then
            self:unbuff(object, name)
        end
    end
end

function World:hook(object, path, name, ...)
    local id = object.data ~= nil and object.data.id or nil
    if id == nil or object:is(self.enums.OBJECT_TYPE.MOB) == false then
        return nil
    end
    self.hooks = self.hooks or {}
    if self.hooks[id] == nil then
        local file = io.open(string.format("../game/scripts/mob/%d.lua", id), "rb")
        local text = file ~= nil and file:read("a") or ""
        if file ~= nil then
            file:close()
        end
        self.hooks[id] = text:find(name, 1, true) ~= nil and self.runtime.load(string.format("mob/%d.lua", id)) or false
    end
    local script = self.hooks[id]
    if script == false or script[name] == nil then
        return nil
    end
    return script[name](object.facade, ...)
end

function World:blinded(mob)
    return (mob.cc or 0) & self.enums.CROWD_CONTROL.SIGHT ~= 0
end

function World:act(mob)
    if mob.paralyzed then
        return
    end
    if mob.locked ~= nil and self:visible(mob, mob.locked) == false then
        mob.locked = nil
    end
    self:forget(mob)
    if self:blinded(mob) == false and (mob.data.skills ~= nil or mob.data.hexes ~= nil or mob.data.sheds ~= nil) then
        self:conjure(mob)
    end
    local behavior = BEHAVIORS[mob.data.attack or "NONE"] or BEHAVIORS.NONE
    behavior(self, mob)
end

local function repertoire(data)
    local acts = {}
    for _, skill in ipairs(data.skills or {}) do
        acts[#acts + 1] = { chance = skill.chance, skill = skill }
    end
    for _, hex in ipairs(data.hexes or {}) do
        acts[#acts + 1] = { chance = hex.chance, hex = hex }
    end
    local shed = (data.sheds or {})[1]
    if shed ~= nil then
        acts[#acts + 1] = { chance = shed.chance, sheds = data.sheds }
    end
    return acts
end

function World:struck(mob, act)
    if act.shape == "target" then
        local target = mob.locked
        return target ~= nil and target.dead ~= true and self:visible(mob, target) and { target } or {}
    end
    local found = {}
    for character in pairs(self.characters) do
        local near = math.abs(character.x - mob.x) <= (act.range or 0) and math.abs(character.y - mob.y) <= (act.range or 0)
        if character.dead ~= true and (act.shape == "around" and near or act.shape == "front" and self:adjacent(mob, character) == mob.facing) then
            found[#found + 1] = character
        end
    end
    table.sort(found, function(left, right)
        return left.oid < right.oid
    end)
    return found
end

function World:conjure(mob)
    local roll, pick, act = self:random(1, 10000) / 10000, nil, nil
    for index, one in ipairs(repertoire(mob.data)) do
        if pick == nil and roll <= one.chance then
            pick, act = index, one
        end
        roll = roll - one.chance
    end
    if act == nil then
        return
    end
    if act.sheds ~= nil then
        for _, shed in ipairs(act.sheds) do
            for _, name in ipairs(shed.cures) do
                self:unbuff(mob, name)
            end
        end
        return
    end
    mob.cooling = mob.cooling or {}
    local skill = act.skill or act.hex
    local hit   = self.now >= (mob.cooling[pick] or 0) and self:struck(mob, skill) or {}
    if #hit == 0 then
        return
    end
    mob.cooling[pick] = self.now + skill.delay
    if act.skill ~= nil and skill.effect ~= nil then
        mob.chants               = mob.chants or {}
        mob.chants[skill.effect] = { at = self.now }
    end
    if act.hex ~= nil then
        for _, character in ipairs(hit) do
            character.stats.hexed = (character.stats.hexed or 0) + 1
            spells.cast(self, mob.facade, skill.spell, character.facade)
        end
        return
    end
    for _, character in ipairs(hit) do
        character.stats.pelted = (character.stats.pelted or 0) + 1
        self:damage(mob, character, self:random(skill.least, skill.damage), { physical = false })
    end
end

function World:recover(character)
    if character.dead then
        return
    end
    for kind, rule in pairs(RULES.recovery) do
        local current, maximum = character[kind], character["max_" .. kind]
        if current >= maximum then
            character.recovery[kind] = nil
        elseif character.recovery[kind] == nil then
            character.recovery[kind] = self.now + rule.every
        elseif self.now >= character.recovery[kind] then
            local amount = maximum * rule.rate * (kind == "hp" and (100 + character.regen) / 100 or 1)
            character[kind] = current + math.max(1, math.min(math.floor(amount), maximum - current))
            character.recovery[kind] = self.now + rule.every
        end
    end
end

function M.rest(character, duration)
    if character.dead then
        return
    end
    for kind, rule in pairs(RULES.recovery) do
        local ticks   = duration // rule.every
        local maximum = character["max_" .. kind]
        for _ = 1, ticks do
            local current = character[kind]
            if current >= maximum then
                break
            end
            local amount    = maximum * rule.rate * (kind == "hp" and (100 + character.regen) / 100 or 1)
            character[kind] = current + math.max(1, math.min(math.floor(amount), maximum - current))
        end
    end
end

function World:respawn()
    for _, rezen in ipairs(self.rezens) do
        if rezen.due ~= nil and self.now >= rezen.due then
            local missing = rezen.spawn.count - rezen.alive
            rezen.due     = nil
            if missing > 0 then
                self:populate(rezen, missing)
            end
        end
    end
end

function World:advance(duration)
    local target = self.now + duration
    while self.now < target do
        local next = (self.now // RULES.tick + 1) * RULES.tick
        self.now   = math.min(next, target)
        if self.now == next then
            self:respawn()
            local order = {}
            for _, mob in pairs(self.mobs) do
                table.insert(order, mob)
            end
            table.sort(order, function(left, right)
                return left.oid < right.oid
            end)
            for _, mob in ipairs(order) do
                if mob.dead == false and not mob.paralyzed and self.now >= mob.acted + (mob.data.speed or 1000) then
                    mob.acted = self.now
                    self:act(mob)
                end
            end
            for character in pairs(self.characters) do
                self:recover(character)
            end
            if self.now % RULES.concast == 0 then
                local lives = {}
                for _, mob in ipairs(order) do
                    table.insert(lives, mob)
                end
                for character in pairs(self.characters) do
                    table.insert(lives, character)
                end
                table.sort(lives, function(left, right)
                    return (left.oid or 0) < (right.oid or 0)
                end)
                for _, life in ipairs(lives) do
                    self:concast(life)
                    self:expire(life)
                end
            end
        end
    end
end

function World:swing(character)
    character.stats.swings = character.stats.swings + 1
    local hits             = character.stats.hits
    self:attack(character)
    if character.stats.hits == hits then
        character.stats.misses = character.stats.misses + 1
    end
end

function World:find(oid)
    if self.mobs[oid] ~= nil then
        return self.mobs[oid]
    end
    for character in pairs(self.characters) do
        if character.oid == oid then
            return character
        end
    end
    return nil
end

return M
