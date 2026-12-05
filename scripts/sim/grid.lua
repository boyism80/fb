local M = {}

local MAPS = "../game/maps/"
local SOBJ = "../game/SObj.tbl"
local ALL  = 0x0F

local collisions = nil
local grids      = {}

local function slurp(path)
    local file = io.open(path, "rb")
    if file == nil then
        return nil
    end
    local text = file:read("a")
    file:close()
    return text
end

local function sobj()
    if collisions ~= nil then
        return collisions
    end
    local text      = assert(slurp(SOBJ), "SObj.tbl not found")
    local count, at = string.unpack("<I4", text)
    at              = at + 2
    collisions      = { [0] = 0 }
    for id = 1, count - 1 do
        local collision, extra = string.unpack("<I1 I1", text, at + 5)
        collisions[id]         = collision
        at                     = at + 7 + extra * 2
    end
    return collisions
end

function M.load(map)
    if grids[map] ~= nil then
        return grids[map] or nil
    end
    local text = slurp(string.format("%s%06d.map", MAPS, map))
    if text == nil or #text < 4 then
        grids[map] = false
        return nil
    end
    local width, height = string.unpack(">I2 I2", text)
    local size          = width * height
    local table_        = sobj()
    local blocked, wall = {}, {}
    for i = 0, size - 1 do
        local tile, object = string.unpack(">I2 I2", text, 5 + i * 4)
        local collision    = table_[object] or 0
        blocked[i + 1]     = (tile == 0 or (collision & ALL) == ALL) and 1 or 0
        wall[i + 1]        = collision
    end
    local block = slurp(string.format("%s%06d.block", MAPS, map))
    if block ~= nil and #block >= 4 then
        local count = string.unpack("<I4", block)
        for i = 0, count - 1 do
            if 4 + i * 4 + 4 > #block then
                break
            end
            local x, y = string.unpack("<I2 I2", block, 5 + i * 4)
            if x < width and y < height then
                blocked[y * width + x + 1] = 1
            end
        end
    end
    local grid = {
        width = width,
        height = height,
        blocked = string.char(table.unpack(blocked)),
        collisions = string.char(table.unpack(wall)),
        warped = string.rep("\0", size),
        warps = {},
        option = 0,
        spawns = {},
    }
    grids[map] = grid
    return grid
end

return M
