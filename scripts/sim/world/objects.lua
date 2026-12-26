local M = {}

local combat = require("crew.data.combat")

local SCREEN = { width = 2 * combat.sight.x + 1, height = 2 * combat.sight.y + 1 }

local State = {}
State.__index = State

local Life      = {}
Life.__index    = Life
Life.__userdata = true

local function model(world, data)
    return {
        size = function()
            return world.enums.MOB_SIZE[data.size or "SMALL"]
        end,
        name = function()
            return data.name
        end,
        id = function()
            return data.id
        end,
        type = function()
            return data.weapon
        end,
        sound = function()
            return data.sound or 0
        end,
        option = function()
            return world.map.option
        end,
        siege_castle = function()
            return nil
        end,
    }
end

local function face(object)
    return object ~= nil and object.facade or nil
end

local function surface(world)
    local map = world.map
    return {
        width = function()
            return map.width
        end,
        height = function()
            return map.height
        end,
        at = function(_, x, y, kind)
            return face(map:at(x, y, kind)[1])
        end,
        movable = function(_, who, first, second)
            if second == nil then
                local x, y = who.inner.x, who.inner.y
                for _ = 1, first do
                    x, y = map:step(x, y, who.inner.facing)
                    if map:open(x, y) == false then
                        return false
                    end
                end
                return map:vacant(x, y, who.inner)
            end
            return map:vacant(first, second, who.inner)
        end,
        objects = function()
            local found = {}
            for object in pairs(map.objects) do
                table.insert(found, object.facade)
            end
            return found
        end,
        belows = function(_, x, y)
            local found = {}
            for _, pile in pairs(world.piles or {}) do
                if pile.x == x and pile.y == y then
                    table.insert(found, pile)
                end
            end
            return found
        end,
        model = function()
            return model(world, {})
        end,
    }
end

function M.life(world, fields)
    local object     = setmetatable(fields, State)
    object.world     = world
    object.buffs     = object.buffs or {}
    object.delays    = object.delays or {}
    object.dam_value = object.dam_value or 0
    object.hit_value = object.hit_value or 0
    object.rate      = object.rate or 1000
    object.derate    = object.derate or 1000
    object.skill     = object.skill or 1000
    object.dead      = false
    object.facade    = setmetatable({ inner = object }, Life)
    return object
end

function State:alive()
    return self.dead == false
end

function State:is(kind)
    return (self.type & kind) == kind
end

function Life:is(kind)
    return self.inner:is(kind)
end

function Life:map()
    return surface(self.inner.world)
end

function Life:name()
    return self.inner.label
end

function Life:option()
    return false
end

function Life:action()
end

function Life:sound()
end

function Life:effect()
end

function Life:message()
end

function Life:chat()
end

function Life:update()
end

function Life:owner()
    return nil
end

function Life:original()
    return nil
end

function Life:echo()
end

function Life:clan()
    return nil
end

function Life:group()
    local finder = self.inner.world.group
    return finder ~= nil and finder(self.inner) or nil
end

function Life:weapon()
    local inner = self.inner
    if inner.arm == nil then
        return nil
    end
    return {
        model = function()
            return model(inner.world, inner.arm)
        end,
    }
end

function Life:model()
    return model(self.inner.world, self.inner.data or {})
end

function Life:position(x, y)
    local inner = self.inner
    if x ~= nil and y ~= nil then
        inner.world.map:shift(inner, x, y)
    end
    return inner.x, inner.y
end

function Life:direction(value)
    if value ~= nil then
        self.inner.facing = value
    end
    return self.inner.facing
end

function Life:front(kind)
    local inner = self.inner
    local x, y  = inner.world.map:step(inner.x, inner.y, inner.facing)
    return face(inner.world.map:at(x, y, kind)[1])
end

function Life:front_position(steps)
    local inner = self.inner
    local x, y  = inner.x, inner.y
    for _ = 1, steps or 1 do
        x, y = inner.world.map:step(x, y, inner.facing)
    end
    return x, y
end

function Life:gain(...)
    local inner  = self.inner
    inner.gained = inner.gained or {}
    for _, pile in ipairs({ ... }) do
        if (inner.world.piles or {})[pile.oid] == pile then
            inner.world.piles[pile.oid] = nil
            table.insert(inner.gained, pile)
        end
    end
end

function Life:nears(kind, points, height)
    local inner = self.inner
    local found = {}
    if type(points) == "number" then
        for object in pairs(inner.world.map.objects) do
            if object ~= inner and (kind == nil or object:is(kind)) and math.abs(object.x - inner.x) <= points and math.abs(object.y - inner.y) <= height then
                table.insert(found, object)
            end
        end
        table.sort(found, function(left, right)
            return (left.oid or 0) < (right.oid or 0)
        end)
        for index, object in ipairs(found) do
            found[index] = object.facade
        end
        return found
    end
    if points == nil then
        for object in pairs(inner.world.map.objects) do
            if object ~= inner and (kind == nil or object:is(kind)) and math.abs(object.x // SCREEN.width - inner.x // SCREEN.width) <= 1 and math.abs(object.y // SCREEN.height - inner.y // SCREEN.height) <= 1 then
                table.insert(found, object)
            end
        end
        table.sort(found, function(left, right)
            return (left.oid or 0) < (right.oid or 0)
        end)
        for index, object in ipairs(found) do
            found[index] = object.facade
        end
        return found
    end
    for _, point in ipairs(points) do
        for _, object in ipairs(inner.world.map:at(point[1], point[2], kind)) do
            table.insert(found, object.facade)
        end
    end
    return found
end

function Life:target(...)
    if select("#", ...) > 0 then
        local target = ...
        if target ~= nil then
            self.inner.world:provoke(self.inner, target.inner)
        else
            self.inner.world:lock(self.inner, nil)
        end
        return
    end
    return face(self.inner.locked)
end

function Life:isbuff(...)
    for _, entry in ipairs({ ... }) do
        local name = type(entry) == "table" and entry.label or entry
        if self.inner.buffs[name] ~= nil then
            return true
        end
    end
    return false
end

function Life:buff(spell, seconds, caster)
    return self.inner.world:buff(self.inner, spell, seconds, caster ~= nil and caster.inner or nil)
end

function Life:unbuff(name)
    self.inner.world:unbuff(self.inner, name)
end

function Life:spell(model)
    local inner = self.inner
    return {
        delay = function(_, seconds)
            if seconds ~= nil then
                inner.world:delay(inner, model, seconds)
                return
            end
            local ends = inner.delays[model.label]
            return ends ~= nil and math.max(0, (ends - inner.world.now) // 1000) or 0
        end,
    }
end

function Life:invincible(value)
    if value ~= nil then
        self.inner.invincible = value
        return
    end
    return self.inner.invincible == true
end

function Life:hit()
    return self.inner.hit_value
end

function Life:dam()
    return self.inner.dam_value
end

function Life:damage_rate(value)
    if value ~= nil then
        self.inner.rate = value
    end
    return self.inner.rate
end

function Life:damage_derate(value)
    if value ~= nil then
        self.inner.derate = value
    end
    return self.inner.derate
end

function Life:skill_damage_rate(value)
    if value ~= nil then
        self.inner.skill = value
    end
    return self.inner.skill
end

function Life:hp(value)
    local inner = self.inner
    if value ~= nil then
        inner.hp = math.max(0, math.min(inner.max_hp, value))
    end
    return inner.hp
end

function Life:maxhp()
    return self.inner.max_hp
end

function Life:mp(value)
    local inner = self.inner
    if value ~= nil then
        inner.mp = math.max(0, math.min(inner.max_mp or 0, value))
    end
    return inner.mp or 0
end

function Life:maxmp()
    return self.inner.max_mp or 0
end

function Life:mp_down(value)
    self.inner.mp = math.max(0, (self.inner.mp or 0) - value)
end

function Life:hp_down(value)
    self.inner.hp = math.max(0, self.inner.hp - value)
end

function Life:mp_up(value)
    self.inner.mp = math.min(self.inner.max_mp or 0, (self.inner.mp or 0) + value)
end

function Life:heal(value)
    local inner = self.inner
    inner.hp    = math.min(inner.max_hp, inner.hp + value)
end

function Life:revive()
    local inner = self.inner
    if inner.dead ~= true then
        return false
    end
    inner.dead   = false
    inner.hp     = math.max(inner.hp or 0, combat.penalty.revive_hp)
    inner.raised = inner.world.now
    inner.world.map:enter(inner)
    return true
end

function Life:assert(...)
    local inner = self.inner
    local STATE = inner.world.enums.STATE
    for _, state in ipairs({ ... }) do
        if state == STATE.GHOST and inner.dead then
            return "귀신은 할 수 없습니다."
        end
    end
    return nil
end

function Life:state(value)
    local inner = self.inner
    if value ~= nil then
        inner.state = value
        return value
    end
    if inner.dead then
        return inner.world.enums.STATE.GHOST
    end
    return inner.state or inner.world.enums.STATE.NORMAL
end

function Life:level()
    return self.inner.level or 0
end

function Life:resist(kind)
    for name, value in pairs(self.inner.resists or {}) do
        if self.inner.world.enums.RESIST[name] == kind then
            return value
        end
    end
    return 0
end

function Life:defense()
    return self.inner.defense or 0
end

function Life:spell_resist(spell)
    return (self.inner.spell_resists or {})[spell:name()] or 0
end

local function buffed(object, field, stat, value)
    local inner = object.inner
    inner.buffed = inner.buffed or {}
    local before = inner.buffed[field] or 0
    if value ~= nil then
        inner.buffed[field] = value
        if stat ~= nil then
            inner[stat] = (inner[stat] or 0) + value - before
        end
    end
    return inner.buffed[field] or 0
end

function Life:buff_defense(value)
    return buffed(self, "defense", "defense", value)
end

function Life:buff_hit(value)
    return buffed(self, "hit", "hit_value", value)
end

function Life:buff_dam(value)
    return buffed(self, "dam", "dam_value", value)
end

function Life:buff_str(value)
    return buffed(self, "str", nil, value)
end

function Life:buff_int(value)
    return buffed(self, "int", nil, value)
end

function Life:buff_dex(value)
    return buffed(self, "dex", nil, value)
end

local function stat(object, field)
    local inner = object.inner
    return ((inner.abilities or {})[field] or 0) + ((inner.grown or {})[field] or 0) + ((inner.buffed or {})[field] or 0)
end

function Life:str()
    return stat(self, "str")
end

function Life:int()
    return stat(self, "int")
end

function Life:dex()
    return stat(self, "dex")
end

function Life:class()
    local inner = self.inner
    return inner.world.enums.CLASS[inner.class or "NONE"] or 0
end

function Life:promotion()
    return self.inner.promotion or 0
end

function Life:add_cc(value)
    local inner = self.inner
    if value ~= nil then
        inner.cc = (inner.cc or 0) | value
    end
    return inner.cc or 0
end

function Life:remove_cc(value)
    local inner = self.inner
    inner.cc    = (inner.cc or 0) & ~value
    return inner.cc
end

function Life:delirious(value)
    if value ~= nil then
        self.inner.delirious = value
    end
    return self.inner.delirious == true
end

function Life:damage(value)
    self.inner.world:damage(nil, self.inner, value, { fixed = true })
end

function Life:paralysis(value)
    if value ~= nil then
        self.inner.paralyzed = value
    end
    return self.inner.paralyzed == true
end

function Life:cover(value)
    if value ~= nil then
        self.inner.covered = value
    end
    return self.inner.covered == true
end

function Life:script(path, name, ...)
    return self.inner.world:hook(self.inner, path, name, ...)
end

function Life:attack()
    return self.inner.world:attack(self.inner)
end

function Life:harmable(you)
    return you ~= nil and (you:is(self.inner.world.enums.OBJECT_TYPE.MOB) or self:is(self.inner.world.enums.OBJECT_TYPE.CHARACTER) == false)
end

function Life:fade()
    local inner = self.inner
    local faded = {}
    for name, buff in pairs(inner.buffs) do
        if (buff.strike or {}).fade_action == true then
            faded[#faded + 1] = name
        end
    end
    table.sort(faded)
    for _, name in ipairs(faded) do
        inner.world:unbuff(inner, name)
    end
end

function Life:normal_attack_damage(size)
    return self.inner.world:roll(self.inner, size)
end

function Life:damage_to(you, value, options)
    local world = self.inner.world
    if getmetatable(you) == Life then
        world:damage(self.inner, you.inner, value, options or {})
        return
    end
    for _, entry in ipairs(you) do
        world:damage(self.inner, entry[1].inner, entry[2], value or {})
    end
end

return M
