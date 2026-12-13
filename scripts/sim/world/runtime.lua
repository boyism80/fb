local M = {}

local SCRIPTS = "../game/scripts/"
local HEADER  = "../../include/fb/model/model.h"
local STRINGS = "../game/json/string.json"
local STUBS   = { ["lib.npc"] = true, ["lib.command"] = true }
local BASICS  = { "assert", "error", "ipairs", "next", "pairs", "pcall", "rawequal", "rawget", "rawlen", "rawset",
    "select", "setmetatable", "getmetatable", "tonumber", "tostring", "type", "xpcall", "string", "table", "math",
    "utf8" }

local enums = nil
local texts = nil

local PARTICLES = { { "이", "가" }, { "을", "를" }, { "은", "는" }, { "과", "와" }, { "으로서", "로서" }, { "으로써", "로써" },
    { "으로", "로" }, { "이나", "나" }, { "이랑", "랑" }, { "이라고", "라고" }, { "이라", "라" }, { "이며", "며" }, { "이여", "여" },
    { "아", "야" }, { "이에요", "예요" } }
local DIGIT_CODA = { [0] = "ㅇ", "ㄹ", false, "ㅁ", false, false, "ㄱ", "ㄹ", "ㄹ", false }

local function korean_particle(value, particle)
    local pair = nil
    for _, candidate in ipairs(PARTICLES) do
        if candidate[1] == particle or candidate[2] == particle then
            pair = candidate
            break
        end
    end
    if pair == nil then
        error("unknown korean particle: " .. particle)
    end
    local last = nil
    for _, code in utf8.codes(value) do
        if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) then
            last = code
        end
    end
    local coda = false
    if last ~= nil and last >= 0xAC00 then
        local index = (last - 0xAC00) % 28
        coda = index == 8 and "ㄹ" or (index ~= 0 and "ㅇ" or false)
    elseif last ~= nil and last >= 48 and last <= 57 then
        coda = DIGIT_CODA[last - 48]
    end
    local exempt = pair[1]:sub(1, #"으로") == "으로"
    if coda and not (exempt and coda == "ㄹ") then
        return pair[1]
    end
    return pair[2]
end

function M.texts()
    if texts == nil then
        texts = require("sim.world.json").read(STRINGS)
    end
    return texts
end

local function text(key, ...)
    local row    = M.texts()[key]
    local format = row ~= nil and (row.ko or "") or key
    local values = { ... }
    local out    = {}
    local at     = 1
    local used   = 0
    while at <= #format do
        local char = format:sub(at, at)
        if char == "{" and format:sub(at + 1, at + 1) == "{" then
            out[#out + 1] = "{"
            at            = at + 2
        elseif char == "{" then
            local stop = format:find("}", at, true)
            if stop == nil then
                error("invalid format in text key: " .. tostring(key))
            end
            used = used + 1
            if used > #values then
                error("not enough format args for text key: " .. tostring(key))
            end
            local value    = math.type(values[used]) == "float" and string.format("%.14g", values[used]) or tostring(values[used])
            local particle = format:sub(at + 1, stop - 1):match("|(.+)$")
            out[#out + 1]  = value
            if particle ~= nil then
                out[#out + 1] = korean_particle(value, particle)
            end
            at = stop + 1
        elseif char == "}" and format:sub(at + 1, at + 1) == "}" then
            out[#out + 1] = "}"
            at            = at + 2
        else
            out[#out + 1] = char
            at            = at + 1
        end
    end
    return table.concat(out)
end

local function evaluate(expression, scope)
    local text = expression:gsub("%f[%w_][%a_][%w_]*", function(name)
        if scope[name] == nil then
            error("unknown enum reference " .. name)
        end
        return tostring(scope[name])
    end)
    return assert(load("return " .. text))()
end

function M.enums()
    if enums ~= nil then
        return enums
    end
    local file = assert(io.open(HEADER, "rb"))
    local text = file:read("a")
    file:close()
    local parsed = {}
    for name, body in text:gmatch("enum class ([%w_]+)[^{;]-{(.-)}") do
        local scope = {}
        for entry in body:gmatch("[^,]+") do
            local key, expression = entry:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
            if key ~= nil then
                scope[key] = evaluate(expression, scope)
            end
        end
        parsed[name] = scope
    end
    enums = parsed
    return enums
end

local function stub(name)
    return setmetatable({}, {
        __index = function(_, key)
            error(string.format("server module %s.%s is not available offline", name, tostring(key)), 2)
        end,
    })
end

function M.new(globals)
    local env    = {}
    local loaded = {}
    for _, name in ipairs(BASICS) do
        env[name] = _G[name]
    end
    env.unpack = table.unpack
    env.type   = function(value)
        local meta = getmetatable(value)
        if type(value) == "table" and type(meta) == "table" and rawget(meta, "__userdata") then
            return "userdata"
        end
        return type(value)
    end
    for name, values in pairs(M.enums()) do
        env[name] = values
    end
    env.debug     = function()
        return false
    end
    env.text      = text
    env.broadcast = function()
    end
    for name, value in pairs(globals or {}) do
        env[name] = value
    end
    env.require = function(name)
        if loaded[name] ~= nil then
            return loaded[name]
        end
        if STUBS[name] then
            loaded[name] = stub(name)
            return loaded[name]
        end
        local path   = SCRIPTS .. name:gsub("%.", "/") .. ".lua"
        local chunk  = assert(loadfile(path, "t", env))
        loaded[name] = chunk(name) or true
        return loaded[name]
    end
    setmetatable(env, {
        __index = function(_, key)
            error(string.format("server global %s is not available offline", tostring(key)), 2)
        end,
    })
    local runtime = { env = env }
    function runtime.load(path)
        local chunk = assert(loadfile(SCRIPTS .. path, "t", env))
        return chunk()
    end
    return runtime
end

return M
