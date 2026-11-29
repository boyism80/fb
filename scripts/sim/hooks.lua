local rules = require("sim.world.rules")

local M = {}

M.SCENES = 20
M.OFFERS = 5

local SETTINGS = { "seconds", "share", "from", "count", "window", "ratio", "stop", "once", "every", "fails", "on" }

local kinds = nil

local function kind_of(value)
    if kinds == nil then
        kinds = {}
        for name, number in pairs(ACTION) do
            kinds[number] = name
        end
    end
    return kinds[value]
end

local function apart(left, right)
    if left == nil or right == nil or left.x == nil or right.x == nil or left.map ~= right.map then
        return math.huge
    end
    return math.abs(left.x - right.x) + math.abs(left.y - right.y)
end

local function seen(actor, snap, decision, path, result)
    local last  = result or actor.acted
    local found = {
        t = actor.clock / 1000,
        me = {
            name = actor.base.self.name,
            class = actor.base.self.class,
            level = actor.base.self.level,
            map = actor.active.map.id,
            x = actor.me.x,
            y = actor.me.y,
            hp = actor.me.hp,
            max_hp = snap ~= nil and snap.self.max_hp or nil,
            mp = actor.me.mp,
            max_mp = snap ~= nil and snap.self.max_mp or nil,
            kills = actor.me.stats.kills or 0,
            dead = actor.me.dead == true,
            held = ((actor.memory or {}).battle or {}).awaiting ~= nil and
                (actor.clock - actor.memory.battle.awaiting.since) / 1000 or nil,
            kited = type((actor.memory or {}).kite) == "table" and (actor.clock - actor.memory.kite.at) / 1000 or nil,
        },
        crew = {},
        mobs = {},
        decision = {
            task = decision ~= nil and decision.task or nil,
            kind = decision ~= nil and kind_of(decision.kind) or nil,
            key = decision ~= nil and (decision.key or decision.buff) or nil,
            path = path,
            dest = decision ~= nil and decision.dest or nil,
            oid = decision ~= nil and decision.oid or nil,
        },
        result = last ~= nil and {
            task = last.task,
            kind = kind_of(last.action),
            key = last.key,
            reason = last.reason,
            done = last.done,
        } or {},
    }
    for _, other in ipairs(actor.session.actors) do
        if other ~= actor then
            table.insert(found.crew, {
                name = other.base.self.name,
                class = other.base.self.class,
                map = other.active.map.id,
                x = other.me.x,
                y = other.me.y,
                hp = other.me.hp,
                mp = other.me.mp,
                dead = other.me.dead == true,
                covered = other.me.covered == true,
                oid = other.me.oid,
                max_hp = other.me.max_hp,
                task = other.performing,
            })
        end
    end
    for _, mob in pairs(actor.active.mobs) do
        table.insert(found.mobs, {
            oid = mob.oid,
            name = mob.data.name,
            map = found.me.map,
            x = mob.x,
            y = mob.y,
            hp = mob.hp,
            cursed = (mob.buffs or {})["혼마술"] ~= nil or (mob.buffs or {})["저주"] ~= nil,
        })
    end
    return found
end

local function tools(current)
    return {
        math = math,
        string = string,
        ipairs = ipairs,
        pairs = pairs,
        tostring = tostring,
        tonumber = tonumber,
        type = type,
        distance = apart,
        beside = function(left, right)
            return apart(left, right) == 1
        end,
        same_tile = function(left, right)
            return apart(left, right) == 0
        end,
        between = function(left, middle, right)
            return apart(left, middle) == 1 and apart(middle, right) == 1 and apart(left, right) == 2 and
                (left.x == right.x or left.y == right.y)
        end,
        any = function(list, test)
            for _, entry in ipairs(list) do
                if test(entry) then
                    return true
                end
            end
            return false
        end,
        count = function(list, test)
            local total = 0
            for _, entry in ipairs(list) do
                total = total + (test(entry) and 1 or 0)
            end
            return total
        end,
        broken = function(name)
            for _, entry in ipairs(rules.open(current.actor)) do
                if entry.rule == name then
                    return true
                end
            end
            return false
        end,
        lasted = function(seconds)
            local state   = current.state
            state.touched = true
            state.since   = state.since or current.now
            return current.now - state.since >= seconds * 1000
        end,
        times = function(count, seconds)
            local state = current.state
            state.hits  = state.hits or {}
            table.insert(state.hits, current.now)
            while current.now - state.hits[1] > seconds * 1000 do
                table.remove(state.hits, 1)
            end
            return #state.hits >= count
        end,
    }
end

function M.build(asked, added)
    local list  = {}
    local known = {}
    for _, basic in ipairs(require("sim.hooks.default")) do
        local hook = setmetatable({}, { __index = basic })
        table.insert(list, hook)
        known[basic.name] = hook
    end
    local current = {}
    local env     = tools(current)
    local wants   = {}
    for _, wanted in ipairs(asked or {}) do
        table.insert(wants, wanted)
    end
    for _, wanted in ipairs(added or {}) do
        table.insert(wants, wanted)
    end
    for _, wanted in ipairs(wants) do
        local hook = known[wanted.name]
        if hook == nil then
            hook                = { name = wanted.name, on = "decide", custom = true }
            local test, problem = load("return " .. tostring(wanted.when), "hook " .. tostring(wanted.name), "t", env)
            hook.problem        = test == nil and tostring(problem) or nil
            hook.when           = function(context, state)
                current.actor, current.state, current.now = context.actor, state, context.now
                local view                                = context.view()
                env.me, env.crew, env.mobs                = view.me, view.crew, view.mobs
                env.decision, env.result, env.t           = view.decision, view.result, view.t
                local active, detail                      = test()
                if state.touched ~= true then
                    state.since = nil
                end
                state.touched = nil
                return active, detail
            end
            table.insert(list, hook)
            known[wanted.name] = hook
        end
        hook.off = wanted.off == true
        for _, setting in ipairs(SETTINGS) do
            if wanted[setting] ~= nil then
                hook[setting] = wanted[setting]
            end
        end
    end
    return list
end

local basics = nil

local function listed(actor)
    local options = actor.options
    if actor.session.hooks ~= nil then
        return actor.session.hooks
    end
    if options ~= nil and options.hooks ~= nil then
        return options.hooks
    end
    basics = basics or M.build(nil)
    return basics
end

local function run(actor, hook, context)
    local hooked = actor.hooked
    local state  = hooked.states[hook.name]
    if state == nil then
        state                    = { fired = {} }
        hooked.states[hook.name] = state
    end
    local session  = actor.session
    session.hooked = session.hooked or { off = {}, shared = {} }
    if session.hooked.off[hook.name] then
        return
    end
    context.shared                   = session.hooked.shared[hook.name] or {}
    session.hooked.shared[hook.name] = context.shared
    local ok, active, detail         = true, nil, nil
    if hook.problem ~= nil then
        ok, active = false, hook.problem
    else
        ok, active, detail = pcall(hook.when, context, state, hook)
    end
    if ok == false then
        session.hooked.off[hook.name] = true
        actor:fire("hook_error:" .. hook.name, hook, context, tostring(active))
        return
    end
    local name = detail ~= nil and hook.name .. ":" .. tostring(detail) or hook.name
    local due  = false
    if active then
        local last = state.fired[name]
        if hook.once then
            due = last == nil
        elseif hook.every ~= nil then
            due = last == nil or context.now - last >= hook.every * 1000
        else
            due = state.active ~= true
        end
    end
    state.active = active and true or false
    if due then
        state.fired[name] = context.now
        actor:fire(name, hook, context)
    end
end

local function each(actor, on, context)
    local began = os.clock()
    for _, hook in ipairs(listed(actor)) do
        if hook.off ~= true and (hook.on or "decide") == on then
            run(actor, hook, context)
        end
    end
    actor.session.hook_seconds = (actor.session.hook_seconds or 0) + os.clock() - began
end

function M.check(actor, snap, bound, decision, path)
    local hooked = actor.hooked
    if hooked == nil then
        hooked       = { states = {} }
        actor.hooked = hooked
    end
    local now  = actor.clock
    local dt   = now - (hooked.at or now)
    hooked.at  = now
    local view = nil
    each(actor, "decide", {
        actor = actor,
        snap = snap,
        bound = bound,
        decision = decision,
        path = path,
        now = now,
        dt = dt,
        me = snap.self,
        task = decision ~= nil and decision.task or nil,
        kind = decision ~= nil and decision.kind or nil,
        key = decision ~= nil and decision.key or nil,
        memo = {},
        view = function()
            view = view or seen(actor, snap, decision, path, nil)
            return view
        end,
    })
end

function M.event(actor, on, record)
    local hooked = actor.hooked
    if hooked == nil then
        hooked       = { states = {} }
        actor.hooked = hooked
    end
    local snap = actor.seen_snap
    local view = nil
    each(actor, on, {
        actor = actor,
        snap = snap,
        record = record,
        now = actor.clock,
        dt = 0,
        me = snap ~= nil and snap.self or nil,
        memo = {},
        view = function()
            view = view or seen(actor, snap, nil, nil, record)
            return view
        end,
    })
end

return M
