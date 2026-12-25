local M = {}

local BODY = 60023
local FIRST_PART = 1288
local LAST_PART = 1306
local X = 9
local Y = 13

local function find_whale(map)
    local body = nil
    local parts = {}
    for _, mob in pairs(map:objects(OBJECT_TYPE.MOB)) do
        local id = mob:model():id()
        if id == BODY then
            body = mob
        elseif id >= FIRST_PART and id <= LAST_PART then
            table.insert(parts, mob)
        end
    end
    return body, parts
end

function M.alive(map)
    local body = find_whale(map)
    return body ~= nil and body:hp() > 0
end

function M.dismiss(map)
    local body = find_whale(map)
    if body ~= nil then
        body:destroy()
    end

    local _, left = find_whale(map)
    for _, part in ipairs(left) do
        part:destroy()
    end
end

function M.summon(map)
    M.dismiss(map)

    local option = { direction = DIRECTION.BOTTOM, notify = false }
    local body = map:spawn_mob(id2mob(BODY), X, Y, option)
    if body == nil then
        return nil
    end

    body:parts_mode(MOB_PARTS_MODE.BODY)
    for id = FIRST_PART, LAST_PART do
        local x = id - FIRST_PART
        if x ~= X then
            local part = map:spawn_mob(id2mob(id), x, Y, option)
            if part == nil then
                M.dismiss(map)
                return nil
            end
            body:parts(part)
        end
    end

    map:bulk_update({ body:oid() })
    return body
end

return M
