local M = {}

function M.onward(plan, here, leg, route)
    local floors, at = plan.floors, nil
    for index, map in ipairs(floors) do
        if map == here then
            at = index
        end
    end
    if at == nil then
        return nil
    end
    local kept = leg ~= nil and leg.name == plan.name
    if kept and leg.map ~= here then
        for _, map in ipairs(floors) do
            if map == leg.map then
                return map
            end
        end
    end
    local left = kept and leg.left or {}
    for offset = 1, #floors - 1 do
        local map = floors[(at + offset - 1) % #floors + 1]
        if left[map] == nil and (route == nil or route(map) ~= nil) then
            return map
        end
    end
    return nil
end

function M.hop(links, floors, here, target)
    local inside = {}
    for _, map in ipairs(floors) do
        inside[map] = true
    end
    local first       = { [here] = false }
    local queue, head = { here }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        if at == target then
            return first[at] or nil
        end
        for _, dest in ipairs(links(at)) do
            if inside[dest] == true and first[dest] == nil then
                first[dest]       = first[at] or dest
                queue[#queue + 1] = dest
            end
        end
    end
    return nil
end

function M.through(links, floors, rank)
    local inside, limit = {}, 0
    for _, map in ipairs(floors) do
        inside[map] = true
        limit       = math.max(limit, rank(map) or 0)
    end
    local found = {}
    for index, map in ipairs(floors) do
        found[#found + 1] = map
        local target      = floors[index + 1]
        if target ~= nil and M.hop(links, floors, map, target) == nil then
            local from        = { [map] = false }
            local queue, head = { map }, 1
            while queue[head] ~= nil and from[target] == nil do
                local at = queue[head]
                head     = head + 1
                for _, dest in ipairs(links(at)) do
                    local level = rank(dest)
                    if from[dest] == nil and (dest == target or (inside[dest] == nil and level ~= nil and level <= limit)) then
                        from[dest]        = at
                        queue[#queue + 1] = dest
                    end
                end
            end
            local path, at = {}, from[target]
            while at ~= nil and at ~= false and at ~= map do
                table.insert(path, 1, at)
                at = from[at]
            end
            for _, passage in ipairs(path) do
                inside[passage]   = true
                found[#found + 1] = passage
            end
        end
    end
    return found
end

function M.passing(floors, own)
    local found = {}
    for _, map in ipairs(floors) do
        if own[map] == true then
            break
        end
        found[map] = true
    end
    return found
end

function M.far(links, map, outside)
    local hops        = { [map] = 0 }
    local queue, head = { map }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        if outside(at) then
            return hops[at]
        end
        for _, dest in ipairs(links(at)) do
            if hops[dest] == nil then
                hops[dest]        = hops[at] + 1
                queue[#queue + 1] = dest
            end
        end
    end
    return nil
end

function M.approach(links, floors, rank)
    local first, inside = floors[1], {}
    for _, map in ipairs(floors) do
        inside[map] = true
    end
    if first == nil then
        return {}
    end
    local function joined(from, to)
        for _, dest in ipairs(links(from)) do
            if dest == to then
                return true
            end
        end
        return false
    end
    local from        = { [first] = false }
    local queue, head = { first }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        for _, dest in ipairs(links(at)) do
            local level = rank(dest)
            if inside[dest] == nil and joined(dest, at) then
                if level == nil then
                    local path = {}
                    while at ~= first do
                        path[#path + 1] = at
                        at              = from[at]
                    end
                    return path
                elseif from[dest] == nil then
                    from[dest]        = at
                    queue[#queue + 1] = dest
                end
            end
        end
    end
    return {}
end

function M.course(mine, kept, posted, leads, whole)
    if mine == nil then
        return nil, nil
    end
    if leads then
        if kept ~= nil and kept.name == mine.name then
            return kept, kept
        elseif whole then
            local made = { name = mine.name, floors = mine.floors, team = mine.team, toll = mine.toll, gate = mine.gate, lap = mine.lap, money = mine.money, commute = mine.commute, afar = mine.trek }
            return made, made
        else
            return nil, nil
        end
    else
        if type(posted) == "table" and posted.name == mine.name then
            return posted, nil
        else
            return nil, nil
        end
    end
end

function M.gate(plan, here, doors, heading, hunting)
    local first, beside = plan.floors[1], false
    if hunting == true or (plan.gate ~= nil and plan.gate ~= here) then
        return false
    end
    for _, map in ipairs(plan.floors) do
        if map == here then
            return false
        end
    end
    for _, dest in ipairs(doors) do
        beside = beside or dest == first
    end
    for _, map in ipairs(heading or {}) do
        if map ~= here and map ~= first then
            return false
        end
    end
    return beside
end

function M.leg(plan, here, leg, target, now)
    local left = {}
    for map, at in pairs(leg ~= nil and leg.name == plan.name and leg.left or {}) do
        left[map] = at
    end
    left[here] = now
    return { name = plan.name, map = target, left = left }
end

return M
