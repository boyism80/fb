local failure = require("brain.policies.failure")
local states  = require("brain.data.states")

local M = {}

local function module(name)
    return require("brain.tasks." .. string.lower(name))
end

local function state_of(name)
    for _, state in ipairs(states) do
        for _, task in ipairs(state.tasks) do
            if task == name then
                return state.name
            end
        end
    end
    return "PREPARE"
end

local function postpone(snap, remaining)
    if remaining ~= nil then
        snap.revisit = math.min(snap.revisit or remaining, remaining)
    end
end

-- A walk is no proposal while 차폐 roots me: the server turns down every step I send until it is over (move handler,
-- spell 4005), and what I do in its place is the next thing worth doing from where I stand. Proposed all the same, a
-- 진인 under it sent a walk that was turned down between every two of its casts for the 21s (offline profile wppp seed
-- 7, 278-296s, run 20261125-060404).
local function rooted(snap)
    return require("brain.policies.combat").covered(snap) > 0
end

-- Nor is a walk of my own a proposal while a plan moves me: I keep the tile my part left me on until every bot of
-- the plan has walked its part, and walk only the steps of the plan, or off the ground (user 11-26: the plan stops my
-- steps and nothing else).
local function held(snap, facts, found)
    return found.name ~= "TRAFFIC" and found.name ~= "ESCAPE" and
        require("brain.policies.traffic").underway(snap, facts)
end

local function action_node(name, run)
    return {
        kind = "act",
        name = name,
        run = function(snap, facts)
            local found = run(snap, facts)
            if found ~= nil and found.action ~= nil and found.action.kind == ACTION.MOVE and
                (rooted(snap) or held(snap, facts, found)) then
                return nil
            end
            return found
        end
    }
end

M.node = action_node

local function leaf(name, profitable)
    return action_node(name, function(snap, facts)
        local task = module(name)
        if task.wanted(snap, facts) == false then
            if task.revisit ~= nil then
                postpone(snap, task.revisit(snap, facts))
            end
            return nil
        end
        local remaining = failure.remaining(snap, name)
        if remaining ~= 0 then
            postpone(snap, remaining)
            return nil
        end
        if profitable and task.value ~= nil and task.value(snap, facts) < 0 then
            return nil
        end
        return { name = name, task = task, state = state_of(name) }
    end)
end

function M.select(children, name)
    return { kind = "select", children = children, name = name }
end

function M.when(test, child, name)
    local info  = debug.getinfo(test, "S")
    local label = name or (info.short_src:match("([%w_]+)%.lua$") .. ":" .. info.linedefined)
    return { kind = "when", test = test, child = child, name = name, label = label }
end

local function trailed(found, walked)
    if walked ~= "" then
        found.via = found.via ~= nil and (walked .. ">" .. found.via) or walked
    end
    return found
end

local function runnable(child)
    if child.run ~= nil then
        return {
            kind = "act",
            name = child.name,
            run = function(snap, facts)
                local found = child.run(snap, facts)
                if found ~= nil and child.name ~= nil then
                    return trailed(found, child.name)
                end
                return found
            end,
        }
    end
    return {
        kind = "act",
        name = child.name,
        inner = child,
        run = function(snap, facts)
            local found, path = run_tree(child, snap, facts)
            if found ~= nil then
                return trailed(found, table.concat(path, ">"))
            end
            return found
        end,
    }
end

function M.pick(children, measure, name)
    local wrapped = {}
    for index, child in ipairs(children) do
        wrapped[index] = runnable(child)
    end
    return { kind = "pick", children = wrapped, measure = measure, name = name }
end

function M.only(child, test, name)
    return {
        kind = "act",
        name = name,
        child = child,
        run = function(snap, facts)
            local found, path = nil, nil
            if child.run ~= nil then
                found = child.run(snap, facts)
            else
                found, path = run_tree(child, snap, facts)
            end
            if found == nil or test(snap, facts, found) == false then
                return nil
            end
            if path ~= nil then
                return trailed(found, table.concat(path, ">"))
            elseif child.name ~= nil then
                return trailed(found, child.name)
            end
            return found
        end,
    }
end

function M.given(source, child, name)
    local nested = runnable(child)
    return {
        kind = "act",
        name = name,
        child = source,
        inner = nested,
        run = function(snap, facts)
            local found = nil
            if source.run ~= nil then
                found = source.run(snap, facts)
            else
                local path = nil
                found, path = run_tree(source, snap, facts)
                if found ~= nil then
                    trailed(found, table.concat(path, ">"))
                end
            end
            if found == nil then
                return nil
            end
            local origin = found.via
            local before = snap.given
            found.via    = nil
            snap.given   = found
            local chosen = nested.run(snap, facts)
            snap.given   = before
            if chosen ~= nil and origin ~= nil then
                chosen.via = chosen.via ~= nil and (origin .. ">" .. chosen.via) or origin
            end
            return chosen
        end,
    }
end

function M.source(name)
    return {
        kind = "act",
        name = name,
        run = function(snap)
            return snap.given
        end,
    }
end

function M.postpone(snap, remaining)
    postpone(snap, remaining)
end

function M.compared(snap, facts, found)
    local worth = found.worth
    if worth == nil then
        worth = found.task.value(snap, facts)
    end
    return worth >= 0 and worth or nil
end

function M.act(name, propose, node, worth)
    return action_node(node or name, function(snap, facts)
        local remaining = failure.remaining(snap, name)
        if remaining ~= 0 then
            postpone(snap, remaining)
            return nil
        end
        local action = propose(snap, facts)
        if action == nil then
            return nil
        end
        local trail  = action.trail
        action.trail = nil
        return {
            name = name,
            task = module(name),
            state = state_of(name),
            action = action,
            via = trail,
            worth = worth ~= nil and worth(snap, facts, action) or nil
        }
    end)
end

function M.plain(label, propose)
    return {
        kind = "act",
        name = label,
        run = function(snap, facts)
            local action = propose(snap, facts)
            return action ~= nil and { action = action } or nil
        end,
    }
end

function M.proposed(child)
    return function(snap, facts)
        local found, path = run_tree(child, snap, facts)
        if found == nil then
            return nil
        end
        local walked = trailed(found, table.concat(path, ">")).via
        local own    = found.action.trail
        if walked ~= nil and walked ~= "" then
            found.action.trail = own ~= nil and (walked .. ">" .. own) or walked
        end
        return found.action
    end
end

function M.fought(propose)
    return function(snap, facts)
        local action = propose(snap, facts)
        if action == nil then
            return nil
        end
        local maneuver = action.kind == ACTION.ATTACK and (action.maneuver or {}) or nil
        if action.kind == ACTION.MOVE then
            action.trail = "approach"
        elseif maneuver ~= nil then
            action.trail = maneuver.kind == MANEUVER.USE and "drink" or
                maneuver.kind == MANEUVER.CAST and "cast" or "swing"
        end
        return action
    end
end

function M.run(root, snap, facts)
    return run_tree(root, snap, facts)
end

function M.task(name)
    return leaf(name, true)
end

function M.must(name)
    return leaf(name, false)
end

return M
