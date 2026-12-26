local M = {}

local reaching = { target = true, around = true }

function M.reaches(skill)
    return reaching[skill.shape] == true and skill.chance > 0
end

function M.interval(skill, speed)
    return speed * (math.max(1, math.ceil(skill.delay / speed)) + 1 / skill.chance - 1)
end

function M.shots(kind, fresh)
    local shots = {}
    for _, skill in ipairs(kind.skills or {}) do
        if reaching[skill.shape] and skill.chance > 0 then
            shots[#shots + 1] = {
                odds = fresh and skill.chance or kind.speed / M.interval(skill, kind.speed),
                damage = skill.damage
            }
        end
    end
    return shots
end

function M.flow(kind)
    local sum = 0
    for _, skill in ipairs(kind.skills or {}) do
        if reaching[skill.shape] and skill.chance > 0 then
            sum = sum + (skill.least + skill.damage) / 2 / M.interval(skill, kind.speed)
        end
    end
    return sum
end

function M.count(shots, rounds)
    if rounds == nil then
        return #shots
    end
    local chances = { [0] = 1 }
    for index, shot in ipairs(shots) do
        chances[index] = 0
        for hits = index, 1, -1 do
            chances[hits] = chances[hits] * (1 - shot.odds) + chances[hits - 1] * shot.odds
        end
        chances[0] = chances[0] * (1 - shot.odds)
    end
    local beyond, most = 0, #shots
    while most > 0 and (beyond + chances[most]) * rounds < 1 do
        beyond = beyond + chances[most]
        most = most - 1
    end
    return most
end

function M.worst(shots, rounds)
    local pains = {}
    for index, shot in ipairs(shots) do
        pains[index] = shot.damage
    end
    table.sort(pains, function(a, b) return a > b end)
    local sum = 0
    for index = 1, M.count(shots, rounds) do
        sum = sum + pains[index]
    end
    return sum
end

local function chance(skill, acts, speed, ready, from, till)
    local first = math.max(from, ready)
    local turn  = acts + math.max(0, math.ceil((first - acts) / speed)) * speed
    local count = turn <= till and (till - turn) // speed + 1 or 0
    return math.min(count, 1 + (till - turn) // math.max(speed, skill.delay)), 1 - (1 - skill.chance) ^ count
end

function M.volley(casters, from, till)
    local shots = {}
    for _, caster in ipairs(casters) do
        for index, skill in ipairs(caster.skills) do
            local most, odds = chance(skill, caster.acts, caster.speed, (caster.ready or {})[index] or 0, from, till)
            if reaching[skill.shape] and most > 0 then
                shots[#shots + 1] = { odds = odds, damage = most * skill.damage }
            end
        end
    end
    return shots
end

function M.turns(caster, from, till)
    local turn = caster.acts + math.max(0, math.ceil((from - caster.acts) / caster.speed)) * caster.speed
    return turn <= till and (till - turn) // caster.speed + 1 or 0
end

function M.sink(shots, hp)
    local taken, dead = { [0] = 1 }, 0
    for _, shot in ipairs(shots) do
        local after = {}
        for sum, share in pairs(taken) do
            local whole = sum + shot.damage
            after[sum]  = (after[sum] or 0) + share * (1 - shot.odds)
            if whole >= hp then
                dead = dead + share * shot.odds
            else
                after[whole] = (after[whole] or 0) + share * shot.odds
            end
        end
        taken = after
    end
    return dead
end

function M.fall(casters, hp, from, till)
    return M.sink(M.volley(casters, from, till), hp)
end

return M
