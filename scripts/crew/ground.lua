local combat  = require("crew.data.combat")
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
    local toll               = 0
    local mobs               = {}
    for index, floor in ipairs(bundle.floors) do
        local found = (crew.open == nil or crew.open[floor.map] == true) and yield.floor(crew, floor) or nil
        if found == nil then
            break
        end
        depth = index
        time  = time + found.time
        toll  = toll + found.toll
        thick = thick + (floor.density or 0)
        for _, entry in ipairs(found.mobs) do
            mobs[#mobs + 1] = entry
        end
    end
    if depth == 0 then
        return nil
    end
    local gain, farm, money = 0, 0, 0
    for _, entry in ipairs(mobs) do
        local share = entry.rezen > 0 and math.min(1, time / entry.rezen) or 1
        gain        = gain + entry.gain * share
        farm        = farm + (entry.farm or 0) * share
        money       = money + (entry.money or 0) * share
    end
    return {
        name = bundle.name,
        bundle = bundle,
        depth = depth,
        rank = bundle.floors[1].rank or 0,
        rate = gain / time,
        farm = farm / time,
        money = money / time,
        lap = time,
        toll = toll,
        density = thick / depth,
        mobs = mobs
    }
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

function M.paced(found, commute)
    local steps = found ~= nil and commute ~= nil and commute[found.bundle.floors[1].map] or nil
    if steps == nil then
        return found
    end
    local spent, paced = steps * combat.walk / 1000, {}
    for key, value in pairs(found) do
        paced[key] = value
    end
    local share   = found.lap / (found.lap + spent)
    paced.rate    = found.rate * share
    paced.farm    = found.farm * share
    paced.money   = found.money * share
    paced.commute = spent
    return paced
end

function M.crowded(found, crowd)
    if found == nil or crowd == nil or crowd <= 0 then
        return found
    end
    local share   = 1 / (1 + crowd)
    local crowded = {}
    for key, value in pairs(found) do
        crowded[key] = value
    end
    crowded.rate, crowded.farm, crowded.money, crowded.crowd = found.rate * share, found.farm * share, found.money * share, crowd
    return crowded
end

local function sweep(crew, open, farming, commute, taken)
    local best = nil
    for _, bundle in ipairs(hunting.bundles) do
        if open(bundle) then
            local found = M.paced(M.crowded(M.worth(bundle, crew), taken ~= nil and taken[bundle.floors[1].map] or nil), commute)
            if found ~= nil and crew.recovering == true then
                if best == nil or found.money > best.money or (found.money == best.money and found.rate > best.rate) then
                    best = found
                end
            elseif found ~= nil and farming then
                if found.farm > 0 and (best == nil or found.farm > best.farm or (found.farm == best.farm and found.rate > best.rate)) then
                    best = found
                end
            elseif found ~= nil and (best == nil or found.rate > best.rate or (found.rate == best.rate and found.density > best.density)) then
                best = found
            end
        end
    end
    return best
end

function M.opens(ways, gates)
    for _, way in pairs(ways) do
        local found = false
        for _, gate in ipairs(gates) do
            found = found or way[gate] ~= nil
        end
        if found == false then
            return false
        end
    end
    return #gates > 0
end

function M.choose(crew, reach, taken, barred, commute)
    M.calls = M.calls + 1
    if crew.lead == nil then
        return nil
    end
    local function near(bundle)
        return reach[bundle.floors[1].map] == true and (barred == nil or barred[bundle.name] == nil)
    end
    if crew.recovering ~= true and next(crew.wants or {}) ~= nil then
        local found = sweep(crew, near, true, commute, taken)
        if found ~= nil then
            return found
        end
    end
    return sweep(crew, near, false, commute, taken)
end

return M
