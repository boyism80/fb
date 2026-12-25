local M = {}

local magic   = require("crew.data.spells")
local runtime = require("sim.world.runtime")

local TABLE = "../game/json/spell.json"

local index = nil

function M.index()
    if index ~= nil then
        return index
    end
    index      = {}
    local file = assert(io.open(TABLE, "rb"))
    local text = file:read("a")
    file:close()
    local texts = runtime.texts()
    for id, key, kind in text:gmatch('"id":%s*(%d+),%s*"name":%s*"(.-)",%s*"type":%s*"(%u+)"') do
        local name = (texts[key] or {}).ko or key
        if index[name] == nil then
            index[name] = { id = tonumber(id), kind = kind }
        end
    end
    return index
end

function M.model(world, name)
    local entry = M.index()[name]
    if entry == nil then
        return nil
    end
    local id   = entry.id
    local kind = world.enums.SPELL_TYPE[entry.kind]
    return {
        key = id,
        label = name,
        kind = kind,
        id = function()
            return id
        end,
        name = function()
            return name
        end,
        named = function(_, text)
            return name == text
        end,
        type = function()
            return kind
        end,
        message = function()
            return ""
        end,
    }
end

function M.find(world, id)
    for name, entry in pairs(M.index()) do
        if entry.id == id then
            return M.model(world, name)
        end
    end
end

local scripts = {}

function M.script(world, id)
    if scripts[id] == nil then
        local ok, loaded = pcall(world.runtime.load, string.format("spell/%d.lua", id))
        scripts[id] = ok and (loaded or false) or false
        if ok == false then
            error(loaded)
        end
    end
    return scripts[id] or nil
end

function M.hook(world, object, model, name)
    local script = M.script(world, model.key)
    local hook   = script ~= nil and script[name] or nil
    if hook ~= nil then
        hook(object, model, {
            strike = function(_, effect)
                local buff = object.inner.buffs[model.label]
                if buff ~= nil then
                    buff.strike = effect
                end
            end,
        })
    end
end

function M.cast(world, me, name, target)
    local model = M.model(world, name)
    if model == nil then
        return false, "NO_SPELL"
    end
    local script = M.script(world, model.key)
    if script == nil or script.on_cast == nil then
        return false, "NO_SCRIPT"
    end
    local ends = me.inner.delays[model.label]
    if ends ~= nil and world.now < ends then
        return true
    end
    local SPELL_TYPE = world.enums.SPELL_TYPE
    if model.kind == SPELL_TYPE.TARGET then
        local raises = (magic.spells[name] or {}).role == "REVIVE"
        if target == nil or (target.inner.dead and raises == false) or world.map:sight(me.inner, target.inner) == false then
            return true
        end
        local fallen = target.inner.dead
        script.on_cast(me, target, model)
        if fallen and target.inner.dead == false then
            target.inner.raiser = me.inner.oid
        end
    elseif model.kind == SPELL_TYPE.INPUT then
        script.on_cast(me, model, "")
    else
        script.on_cast(me, model)
    end
    return true
end

return M
