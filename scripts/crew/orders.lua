local M = {}

local OPEN = { waiting = true, running = true, stopped = true }

function M.new()
    return { items = {}, seq = 0 }
end

function M.view(list)
    return list.items
end

local function find(list, id)
    for at, order in ipairs(list.items) do
        if order.id == id then
            return order, at
        end
    end
    return nil
end

local function first(list)
    for at, order in ipairs(list.items) do
        if OPEN[order.state] then
            return at
        end
    end
    return #list.items + 1
end

local function rewalk(list, order, seen)
    for _, id in ipairs(order.needs) do
        local need = find(list, id)
        if need ~= nil and seen[id] == nil then
            seen[id] = true
            if need.kind == "walk" and need.state == "done" then
                need.state = "waiting"
            end
            rewalk(list, need, seen)
        end
    end
end

function M.put(list, batch, where, issuer, why)
    local at = #list.items + 1
    if where == "front" then
        for _, order in ipairs(list.items) do
            if order.state == "running" or order.state == "stopped" then
                order.state                     = "waiting"
                order.paused[#order.paused + 1] = why or ""
            end
        end
        for _, order in ipairs(list.items) do
            if OPEN[order.state] then
                rewalk(list, order, {})
            end
        end
        at = first(list)
    elseif where == "next" then
        at = first(list)
        if list.items[at] ~= nil and list.items[at].state ~= "waiting" then
            at = at + 1
        end
    end
    for _, given in ipairs(batch) do
        local places = 0
        for _, need in ipairs(given.needs or {}) do
            places = places + (batch[need].kind == "walk" and 1 or 0)
        end
        if places > 1 then
            error("an order needs one place at most", 2)
        end
    end
    local ids = {}
    for offset, given in ipairs(batch) do
        list.seq    = list.seq + 1
        ids[offset] = list.seq
        local order = { id = list.seq, state = "waiting", issuer = issuer, paused = {}, needs = {} }
        for key, value in pairs(given) do
            if key ~= "needs" then
                order[key] = value
            end
        end
        for _, need in ipairs(given.needs or {}) do
            order.needs[#order.needs + 1] = ids[need]
        end
        table.insert(list.items, at + offset - 1, order)
    end
    return ids
end

function M.cancel(list, pick, issuer)
    local gone = {}
    local kept = {}
    for at, order in ipairs(list.items) do
        local chosen = pick == "all" or (pick == "current" and at == first(list)) or
            (type(pick) == "table" and ((pick.id ~= nil and pick.id == order.id) or (pick.source ~= nil and pick.source == order.source)))
        local bound  = false
        for _, id in ipairs(order.needs) do
            bound = bound or gone[id] == true
        end
        if OPEN[order.state] and (bound or (chosen and (issuer == "group" or order.issuer == issuer))) then
            gone[order.id] = true
        else
            kept[#kept + 1] = order
        end
    end
    local removed = #list.items - #kept
    list.items    = kept
    return removed
end

function M.next(list)
    for _, order in ipairs(list.items) do
        if OPEN[order.state] then
            local ready, dead = true, false
            for _, id in ipairs(order.needs) do
                local need = find(list, id)
                dead       = dead or need == nil or need.state == "failed" or need.state == "skipped"
                ready      = ready and need ~= nil and need.state == "done"
            end
            local away = false
            for _, id in ipairs(order.needs) do
                local need = find(list, id)
                away       = away or (need ~= nil and need.kind == "walk" and list.stood ~= nil and list.stood ~= id)
            end
            if dead then
                order.state = "skipped"
            elseif ready and away then
                rewalk(list, order, {})
                return M.next(list)
            elseif ready then
                order.state = "running"
                return order
            end
        end
    end
    return nil
end

function M.finish(list, id, result, reason)
    local order = find(list, id)
    if order ~= nil then
        order.state, order.reason = result, reason
        if order.kind == "walk" and result == "done" then
            list.stood = id
        end
    end
end

function M.idle(list)
    return first(list) > #list.items
end

return M
