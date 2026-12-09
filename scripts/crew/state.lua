local M = {}

function M.new(field)
    return { field = field, now = 0, members = {}, mobs = {}, dealt = {}, taken = {}, orders = {}, rev = 0, margin = 0, pace = 250, horizon = 16, brave = 8, beat = 1000 / 3, swing = 500, sweep = { most = 0.8, least = 0.4 }, catch = 10, exp = 1, dropped = 0 }
end

function M.member(crew, name)
    local member = crew.members[name]
    if member == nil then
        member = {
            name = name,
            x = 0,
            y = 0,
            hp = 0,
            max_hp = 0,
            mp = 0,
            max_mp = 0,
            facing = 3,
            dead = false,
            spells = {},
            ready = {},
            buffs = {},
            legs = 0,
            hands = 0
        }
        crew.members[name] = member
    end
    return member
end

function M.present(member)
    return member.dead ~= true and member.elsewhere == nil
end

function M.occupy(crew)
    local taken, width = {}, crew.field.width
    for _, mob in pairs(crew.mobs) do
        taken[mob.y * width + mob.x] = mob
    end
    for _, member in pairs(crew.members) do
        if M.present(member) then
            taken[member.y * width + member.x] = member
        end
    end
    crew.taken = taken
end

return M
