local hunting = require("crew.data.hunting")
local yield   = require("crew.yield")

local M = {}

M.calls = 0

M.crew = yield.crew

function M.safe(floor, crew)
    return yield.floor(crew, floor) ~= nil
end

local function weigh(bundle, crew)
    local depth, time, thick = 0, 0, 0
    local mobs               = {}
    for index, floor in ipairs(bundle.floors) do
        local found = yield.floor(crew, floor)
        if found == nil then
            break
        end
        depth = index
        time  = time + found.time
        thick = thick + (floor.density or 0)
        for _, entry in ipairs(found.mobs) do
            mobs[#mobs + 1] = entry
        end
    end
    if depth == 0 then
        return nil
    end
    local gain = 0
    for _, entry in ipairs(mobs) do
        gain = gain + entry.gain * (entry.rezen > 0 and math.min(1, time / entry.rezen) or 1)
    end
    return { name = bundle.name, bundle = bundle, depth = depth, rank = bundle.floors[1].rank or 0, rate = gain / time, lap = time, density = thick / depth }
end

function M.worth(bundle, crew)
    crew.worths = crew.worths or {}
    local found = crew.worths[bundle]
    if found == nil then
        found               = weigh(bundle, crew) or false
        crew.worths[bundle] = found
    end
    return found or nil
end

function M.depth(bundle, crew)
    local found = M.worth(bundle, crew)
    return found ~= nil and found.depth or 0
end

local function sweep(crew, open)
    local best = nil
    for _, bundle in ipairs(hunting.bundles) do
        if open(bundle) then
            local found = M.worth(bundle, crew)
            if found ~= nil and (best == nil or found.rate > best.rate or (found.rate == best.rate and found.density > best.density)) then
                best = found
            end
        end
    end
    return best
end

function M.choose(crew, reach, taken, barred)
    M.calls = M.calls + 1
    if crew.lead == nil then
        return nil
    end
    local function near(bundle)
        return reach[bundle.floors[1].map] == true and (barred == nil or barred[bundle.name] == nil)
    end
    local function free(bundle)
        for _, floor in ipairs(bundle.floors) do
            if taken[floor.map] ~= nil then
                return false
            end
        end
        return true
    end
    return sweep(crew, function(bundle)
        return near(bundle) and (taken == nil or free(bundle))
    end) or sweep(crew, near)
end

return M
