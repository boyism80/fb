local ferry   = require("brain.policies.ferry")
local terrain = require("brain.policies.terrain")

local M = {}

local npcs  = {}
local items = {}

local function origin(snap, from)
    local place = from or snap.world
    return {
        map = place.map,
        x = place.x,
        y = place.y,
        level = place.level or snap.self.level,
    }
end

function M.bind(mind, snap, world)
    world         = world or {}
    local demands = {}
    local alone   = {}
    local function raw_reach(perilous, shunned, from)
        return mind:reach(nil, { perilous = perilous or {}, shunned = shunned or {} }, from or origin(snap))
    end
    local function raw_route(dest, perilous, shunned, from)
        return mind:route(nil, dest, { perilous = perilous or {}, shunned = shunned or {} }, from or origin(snap))
    end
    return {
        npcs = function(names)
            local key = table.concat(names, "|")
            if npcs[key] == nil then
                npcs[key] = mind:npcs(nil, names)
            end
            return npcs[key]
        end,
        item = function(name)
            local found = items[name]
            if found == nil then
                found = mind:item(name) or false
                items[name] = found
            end
            return found or nil
        end,
        native = function(map, mob)
            return mind:native(nil, map, mob)
        end,
        habitats = function(names)
            return mind:habitats(nil, names)
        end,
        spawns = function(map, names)
            return mind:spawns(nil, names, map or snap.world.map)
        end,
        demands = function(crew)
            local names = crew or alone
            local found = demands[names]
            if found == nil then
                local excluded = { [snap.self.name or ""] = true }
                for _, name in ipairs(names) do
                    excluded[name] = true
                end
                found = {}
                for name, entry in pairs(world.occupants or {}) do
                    if excluded[name] == nil then
                        found[entry.map] = (found[entry.map] or 0) + entry.load
                    end
                end
                demands[names] = found
            end
            return found
        end,
        roster = function()
            return world.roster or {}
        end,
        steps = function(map, x, y, goals, traced, strict)
            return terrain.steps(mind, map, x, y, goals, terrain.blocking(snap, map, x, y), traced, strict)
        end,
        detour = function(map, from, to, avoided)
            return terrain.detour(mind, map, from, to, avoided)
        end,
        walled = function(map, x, y, goals, walls)
            return mind:steps(map, x, y, goals, walls)
        end,
        floor = function(map, x, y)
            return terrain.floor(mind, map, x, y)
        end,
        crosses = function(map, x, y, dx, dy)
            return terrain.crosses(mind, map, x, y, dx, dy)
        end,
        warp = function(map, x, y)
            return mind:warp_at(map, x, y)
        end,
        lane = function(map, x, y)
            return mind:lane(map, x, y)
        end,
        untangle = function(map, movers, blocked, limit)
            return mind:untangle(nil, map, movers, blocked, limit)
        end,
        direct = function(name, plan)
            if world.plans ~= nil then
                world.plans[name] = plan
                return
            end
            return mind:direct(name, plan)
        end,
        directed = function(name)
            if world.plans ~= nil then
                return world.plans[name]
            end
            return mind:directed(name)
        end,
        present = function(name, at)
            if world.plans ~= nil then
                return
            end
            return mind:present(name, at)
        end,
        presences = function(except)
            if world.plans ~= nil then
                return {}
            end
            return mind:presences(except)
        end,
        region = function(map, x, y)
            return mind:region(map, x, y)
        end,
        ally = function(name)
            return world.ally ~= nil and world.ally(name) or nil
        end,
        reach = function(perilous, shunned, from)
            return ferry.widen(raw_reach, perilous, shunned, from or origin(snap))
        end,
        leaps = function(destination, detour, from)
            return mind:leaps(nil, destination, detour, from)
        end,
        distances = function(detour, from)
            return mind:distances(nil, detour, from or origin(snap))
        end,
        route = function(maps, perilous, shunned)
            return ferry.bridge(raw_route, { maps = maps }, perilous, shunned, origin(snap))
        end,
        path = function(dest, perilous, shunned, from)
            return ferry.bridge(raw_route, dest, perilous, shunned, origin(snap, from))
        end,
    }
end

return M
