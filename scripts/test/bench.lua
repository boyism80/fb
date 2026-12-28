local field    = require("crew.field")
local profiles = require("test.profiles")
local state    = require("crew.state")
local tactics  = require("crew.tactics")

local M = {}

function M.open(width, height, walls, exits)
    local blocked = {}
    for index = 1, width * height do
        blocked[index] = "\0"
    end
    for _, wall in ipairs(walls or {}) do
        blocked[wall[2] * width + wall[1] + 1] = "\1"
    end
    local doors = {}
    for _, exit in ipairs(exits or {}) do
        blocked[exit[2] * width + exit[1] + 1] = "\1"
        table.insert(doors, { x = exit[1], y = exit[2], far = exit[3] ~= false and 0 or 1, dest = exit[4] })
    end
    return field.new({
        width = width,
        height = height,
        blocked = table.concat(blocked),
        collisions = string.rep("\0", width * height),
        exits = doors
    })
end

function M.crew(width, height, walls, exits)
    local crew  = state.new(M.open(width or 21, height or 21, walls, exits))
    crew.now    = 100000
    crew.margin = 100
    return crew
end

function M.join(crew, name, profile, x, y, change)
    local base               = profiles[profile]
    local member             = state.member(crew, name)
    member.x, member.y       = x, y
    member.hp, member.max_hp = base.hp, base.hp
    member.mp, member.max_mp = base.mp, base.mp
    member.defense           = base.defense
    member.stock             = {}
    for _, spell in ipairs(base.spells) do
        member.spells[spell] = true
    end
    for key, value in pairs(change or {}) do
        member[key] = value
    end
    return member
end

function M.mob(crew, oid, x, y, change)
    local mob = { oid = oid, x = x, y = y, hp = 2000000, max_hp = 2000000, damage = 67000, period = 750, acted = crew.now }
    for key, value in pairs(change or {}) do
        mob[key] = value
    end
    crew.mobs[oid] = mob
    return mob
end

function M.ready(crew)
    state.occupy(crew)
    tactics.review(crew)
    return crew
end

function M.equal(got, want, what)
    if got ~= want then
        error(string.format("%s: got %s, want %s", what or "value", tostring(got), tostring(want)), 2)
    end
end

return M
