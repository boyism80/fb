local M = {}

local reaching = { target = true, around = true }

function M.reaches(skill)
    return reaching[skill.shape] == true and skill.chance > 0
end

function M.interval(skill, speed)
    return speed * (math.max(1, math.ceil(skill.delay / speed)) + 1 / skill.chance - 1)
end

local function fronts(kind)
    local found = {}
    for _, skill in ipairs(kind.skills or {}) do
        if skill.shape == "front" and skill.chance > 0 then
            found[#found + 1] = skill
        end
    end
    return found
end

function M.blow(kind, acts, damage)
    acts       = acts or 1
    local most = 0
    for _, skill in ipairs(fronts(kind)) do
        local casts = (acts - 1) // math.max(1, math.ceil(skill.delay / kind.speed)) + 1
        most        = math.max(most, casts * skill.damage)
    end
    return acts * (damage or kind.damage or 0) + most
end

function M.pour(skill, speed)
    return (skill.least + skill.damage) / 2 / M.interval(skill, speed)
end

function M.extra(kind)
    local sum = 0
    for _, skill in ipairs(fronts(kind)) do
        sum = sum + M.pour(skill, kind.speed) * kind.speed
    end
    return sum
end

function M.shots(kind, fresh, shape)
    local shots = {}
    for _, skill in ipairs(kind.skills or {}) do
        if reaching[skill.shape] and skill.chance > 0 and (shape == nil or skill.shape == shape) then
            shots[#shots + 1] = {
                odds = fresh and skill.chance or kind.speed / M.interval(skill, kind.speed),
                damage = skill.damage
            }
        end
    end
    return shots
end

function M.flow(kind, shape)
    local sum = 0
    for _, skill in ipairs(kind.skills or {}) do
        if reaching[skill.shape] and skill.chance > 0 and (shape == nil or skill.shape == shape) then
            sum = sum + M.pour(skill, kind.speed)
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
    till       = math.min(till, (caster.ends or math.huge) - 1)
    local turn = caster.acts + math.max(0, math.ceil((from - caster.acts) / caster.speed)) * caster.speed
    return turn <= till and (till - turn) // caster.speed + 1 or 0
end

local function bundled(shots)
    local kinds, list = {}, {}
    for _, shot in ipairs(shots) do
        if shot.damage > 0 then
            local kind = kinds[shot.damage]
            if kind == nil then
                kind               = { damage = shot.damage, count = 0, chances = { [0] = 1 } }
                kinds[shot.damage] = kind
                list[#list + 1]    = kind
            end
            local chances       = kind.chances
            kind.count          = kind.count + 1
            chances[kind.count] = 0
            for hits = kind.count, 1, -1 do
                chances[hits] = chances[hits] * (1 - shot.odds) + chances[hits - 1] * shot.odds
            end
            chances[0] = chances[0] * (1 - shot.odds)
        end
    end
    table.sort(list, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.damage > b.damage
    end)
    return list
end

local function spread(sums, kind, need)
    local after, seen = {}, {}
    for _, state in ipairs(sums) do
        for hits = 0, kind.count do
            local sum, share = math.min(need, state.sum + hits * kind.damage), state.share * kind.chances[hits]
            if seen[sum] ~= nil then
                seen[sum].share = seen[sum].share + share
            elseif share > 0 then
                seen[sum]         = { sum = sum, share = share }
                after[#after + 1] = seen[sum]
            end
        end
    end
    return after
end

local function graded(shots, need)
    local cells, sums = #shots * #shots, { [0] = 1 }
    for cell = 1, cells do
        sums[cell] = 0
    end
    for _, shot in ipairs(shots) do
        local step = math.min(cells, (shot.damage * cells / need + 0.5) // 1)
        if step > 0 then
            for cell = cells, 0, -1 do
                local share = sums[cell] * shot.odds
                local to    = math.min(cells, cell + step)
                sums[cell]  = sums[cell] - share
                sums[to]    = sums[to] + share
            end
        end
    end
    return sums[cells]
end

function M.sink(shots, hp)
    local whole = 0
    for _, shot in ipairs(shots) do
        whole = whole + shot.damage
    end
    if whole < hp then
        return 0
    end
    local kinds, least = bundled(shots), math.huge
    local cases        = 1
    for _, kind in ipairs(kinds) do
        least = math.min(least, kind.damage)
        cases = cases * (kind.count + 1)
    end
    if math.sqrt(cases) > #shots * #shots then
        return graded(shots, math.max(hp, least))
    end
    local left, right, need = { { sum = 0, share = 1 } }, { { sum = 0, share = 1 } }, math.max(hp, least)
    for _, kind in ipairs(kinds) do
        if #left <= #right then
            left = spread(left, kind, need)
        else
            right = spread(right, kind, need)
        end
    end
    table.sort(left, function(a, b) return a.sum < b.sum end)
    table.sort(right, function(a, b) return a.sum > b.sum end)
    local dead, reached, index = 0, 0, 1
    for _, state in ipairs(left) do
        while index <= #right and state.sum + right[index].sum >= need do
            reached = reached + right[index].share
            index   = index + 1
        end
        dead = dead + state.share * reached
    end
    return dead
end

function M.fall(casters, hp, from, till)
    return M.sink(M.volley(casters, from, till), hp)
end

return M
