local engine = require("crew.engine")

local M = {}

local at, blows, threat = engine.at, engine.blows, engine.threat

function M.view(crew, name)
    local map = crew.field
    if map.terrain == nil then
        map.terrain = engine.terrain(map.width, map.height, map.sides, map.faces, map.space, map.most)
    end
    local native, count, period = engine.view(map.terrain, crew.mobs, name, crew.now, 2 * crew.pace * crew.horizon)
    return { native = native, count = count, period = period, width = map.width, crew = crew }
end

function M.holds(crew, view, me, x, y, from)
    return engine.holds(view.native, crew.field.terrain, crew.taken, me, x, y, from, crew.pace, crew.margin, math.min(crew.horizon, 2 * math.ceil(view.period / crew.pace)))
end

function M.at(view, x, y)
    return at(view.native, x, y)
end

function M.blows(view, x, y, from, to)
    return blows(view.native, x, y, from, to)
end

function M.threat(view, x, y, within)
    return threat(view.native, x, y, within)
end

return M
