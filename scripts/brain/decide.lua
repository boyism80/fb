local data     = require("brain.data.combat")
local alert    = require("brain.policies.alert")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local danger   = require("brain.policies.danger")
local defend   = require("brain.tasks.defend")
local escort   = require("brain.policies.escort")
local raise    = require("brain.policies.raise")
local facing   = require("brain.policies.facing")
local failure  = require("brain.policies.failure")
local ground   = require("brain.policies.ground")
local party    = require("brain.policies.party")
local planner  = require("brain.planner")
local states   = require("brain.data.states")
local profile  = require("brain.profile")
local query    = require("brain.query")
local shadow   = require("brain.shadow")
local snapshot = require("brain.snapshot")
local trace    = require("brain.trace")
local traffic  = require("brain.policies.traffic")
local value    = require("brain.policies.value")
local walk     = require("brain.policies.walk")
local tree     = require("brain.tree")
local main     = require("brain.trees.main")
local gap      = require("brain.trees.gap")
local gather   = require("brain.tasks.gather")
local kite     = require("brain.tasks.kite")

local reflex = tree.act("DEFEND", tree.fought(kite.quick), "reflex")

for _, entry in ipairs({
    { value, "baseline" }, { ground, "ranked" }, { ground, "party" }, { party, "plan" }, { party, "offer" },
    { battle, "choose" }, { battle, "target" },
}) do
    entry[1][entry[2]] = profile.part(entry[2], entry[1][entry[2]])
end

local M = {}

M.offers = {}

local picks  = {}
local claims = {}
local paths  = {}
local lags   = {}

local ERRANDS = { SUPPLY = true, SELL = true, OUTFIT = true, LEARN = true }

local function module(name)
    return require("brain.tasks." .. string.lower(name))
end

local function describe(action)
    if action == nil then
        return "-"
    end
    local dest = action.dest
    return tostring(action.key or action.item or action.text or action.buff or (dest ~= nil and (dest.map or (dest.maps ~= nil and dest.maps[1]))) or action.kind)
end

local function decision(snap, facts, found, revisit)
    local state, name, task = found.state, found.name, found.task
    local result            = found.action or (task.propose ~= nil and profile.measure(snap.self.name, "propose:" .. name, task.propose, snap, facts)) or { kind = ACTION.TASK }
    local stages            = {}
    local stopped, wait     = walk.stopped(snap, facts, name, result)
    if stopped ~= nil then
        revisit = wait or revisit
        result  = { kind = ACTION.HOLD }
        table.insert(stages, "walk:" .. stopped)
    end
    -- A cast or swing still cooling is held only as long as the cooldown outlasts the time from the end of a hold to
    -- the decision made after it (lags: the wake, the wait for the thread and the decision itself): that decision
    -- starts that much before the cooldown ends, and its cast waits out what is left where it is sent (battle.cool,
    -- battle.step). Decided only once the cooldown was over, every cast went out a decision late: a poet under a 333ms
    -- cooldown healed every 433 to 492ms and a warrior under a 500ms backswing swung every 631 to 780ms (online
    -- 20261122-194438 and 162623, medians). Led by the decision's own time alone, the wake still came late and the
    -- poet cast every 404ms (online 20261122-205258).
    local casting  = combat.casting(result)
    local cooldown = casting and combat.cooldown(snap) or (combat.swinging(snap, result) and combat.backswing(snap)) or 0
    local lag      = lags[snap.self.name or ""]
    local lead     = lag ~= nil and lag.total / lag.count or 0
    if cooldown > lead then
        snap.gap            = { span = cooldown, casting = casting, task = name, oid = result.oid }
        local spare, walked = tree.run(gap, snap, facts)
        snap.gap            = nil
        if spare.cooling ~= true then
            result, name, task = spare.action, spare.name, module(spare.name)
        else
            if data.shadow then
                shadow.hold(snap, facts, name, result, casting)
            end
            result  = { kind = ACTION.HOLD, pause = cooldown - lead }
            revisit = math.min(revisit or result.pause, result.pause)
        end
        table.insert(stages, table.concat(walked, ">") .. (spare.via ~= nil and ">" .. spare.via or ""))
    elseif casting and result.roll == nil then
        -- A guard (금강불체, cast on a roll) spares every blow a step off would, so it is not put off for one: put off
        -- for a step first, a 진선 under two 흉노 chose its guard four times in 3s, stepped each time with the mobs after
        -- it, never cast it and died from 75% of its bar (online 20261202-145519, 195.9-201.3s).
        local step = gather.step_first(snap, facts)
        if step ~= nil then
            result, name, task = step, "FIELD", module("FIELD")
            table.insert(stages, "walk:step_first")
        end
    end
    if data.journal then
        local spell = nil
        for _, learned in ipairs(snap.spells or {}) do
            local slot = result.slot or (result.maneuver ~= nil and result.maneuver.slot) or nil
            if slot ~= nil and learned.slot == slot then
                spell = learned.name
            end
        end
        local seen, close, far = 0, 0, 0
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.x ~= nil then
                seen = seen + 1
                if math.abs(mob.x - snap.world.x) > data.sight.x or math.abs(mob.y - snap.world.y) > data.sight.y then
                    far = far + 1
                end
                if math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
                    close = close + 1
                end
            end
        end
        local partner = "-"
        for _, member in ipairs(party.members(snap)) do
            local ally = facts.ally(member.self.name)
            partner = string.format("%s:%s:%s:%s", tostring(member.world.map),
                member.world.x ~= nil and math.abs(member.world.x - snap.world.x) + math.abs(member.world.y - snap.world.y) or "?",
                ally ~= nil and tostring(ally.percent) or "unseen", tostring(member.self.hp))
        end
        log("debug",
            string.format(
                "[brain:act] bot=%s class=%s t=%s map=%s task=%s kind=%s key=%s item=%s spell=%s mob=%s hp=%s/%s mp=%s/%s exp=%s seen=%d close=%d far=%d lv=%s partner=%s text=%s",
                snap.self.name or "", tostring(snap.self.class), tostring(snap.now), tostring(snap.world.map), name,
                tostring(result.kind), tostring(result.key), tostring(result.item), tostring(spell), tostring(result.mob),
                tostring(snap.self.hp), tostring(snap.self.max_hp), tostring(snap.self.mp), tostring(snap.self.max_mp),
                tostring(snap.self.exp), seen, close, far, tostring(snap.self.level), partner, tostring(result.text)))
    end
    -- A blow walked up to is a walk first, and the walk is the clock's as any other near the mobs: walked as the
    -- blow's own approach, a 검성 two tiles from a pack went two tiles into it and stood beside three 흉노 as it
    -- arrived (offline floor-entry scene, profile w4pp seed 1416, 50.9-51.4s).
    if result.kind == ACTION.ATTACK and result.maneuver ~= nil and (result.maneuver.steps or 0) > 0 then
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.oid == result.oid and mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) > 1 then
                local clocked = require("brain.tasks.kite").toward(snap, facts, { map = snap.world.map, x = mob.x, y = mob.y }, true)
                if clocked == false then
                    result = { kind = ACTION.HOLD }
                    table.insert(stages, "walk:clocked")
                elseif clocked ~= nil then
                    result = { kind = ACTION.MOVE, dest = clocked }
                    table.insert(stages, "walk:clocked")
                end
                break
            end
        end
    end
    if result.kind == ACTION.MOVE then
        local clocked = require("brain.tasks.kite").toward(snap, facts, result.dest)
        if clocked == false then
            result = { kind = ACTION.HOLD }
            table.insert(stages, "walk:clocked")
        elseif clocked ~= nil then
            result.dest = clocked
        end
    end
    local leg = walk.leash(snap, facts, name, result)
    if leg ~= nil and leg <= 0 then
        result = { kind = ACTION.HOLD, leashed = true }
        table.insert(stages, "walk:leashed")
    elseif leg ~= nil then
        local dest = {}
        for key, entry in pairs(result.dest) do
            dest[key] = entry
        end
        dest.steps  = (dest.steps or 0) > 0 and math.min(dest.steps, leg) or leg
        result.dest = dest
    end
    local cadence = walk.cadence(snap, facts, name, result)
    if cadence ~= nil then
        local dest = {}
        for key, entry in pairs(result.dest) do
            dest[key] = entry
        end
        dest.steps  = (dest.steps or 0) > 0 and math.min(dest.steps, cadence) or cadence
        result.dest = dest
    end
    if result.kind == ACTION.MOVE and result.dest ~= nil then
        local dest = {}
        for key, entry in pairs(result.dest) do
            dest[key] = entry
        end
        dest.leeway = walk.leeway(snap, dest)
        result.dest = dest
    end
    if data.shadow and result.kind ~= ACTION.HOLD then
        shadow.acted(snap, facts, name, result)
    end
    result.rivals  = nil
    result.scale   = nil
    result.cooling = cooldown
    result.state   = state
    result.task    = name
    result.step    = task.step ~= nil and task.step(snap) or 0
    result.reason  = name
    if result.revisit ~= nil and revisit ~= nil then
        result.revisit = math.min(result.revisit, revisit)
    elseif result.revisit == nil then
        result.revisit = revisit
    end
    return result, table.concat(stages, ">")
end

local hops = {}

function M.forget()
    battle.forget()
    danger.forget()
    kite.forget()
end

function M.choose(snap, facts, current, sink)
    battle.focus(snap)
    if data.shadow then
        shadow.begin(snap)
    end
    local found, path = tree.run(reflex, snap, facts)
    if found == nil then
        found, path = tree.run(main, snap, facts)
        kite.keep(snap, found ~= nil and found.name or nil)
    end
    local revisit = snap.revisit
    local owner   = snap.self.name or ""
    if found == nil then
        return nil, revisit
    end
    local result  = nil
    local staged  = ""
    local awaited = planner.stale(snap)
    if current == nil or (found.name ~= current and states.required[current] == nil) then
        result, staged = decision(snap, facts, found, revisit)
        -- A plan made for another state holds what goes where the plan says (planner), not what I do under blows on a
        -- floor of the hunt without leaving it: held there too, a 검황 shut in by four 흉노 stood on the plan its
        -- crew's deaths kept outdating, 22s without a blow back, and died (online 20261120-214242, 21:53:33-55; the
        -- plan of its seven took 7.5s and 8.9s to make).
        if awaited ~= nil and states.planned[found.name] then
            local dest  = result.dest
            local stays = found.name == "FIELD" and result.kind ~= ACTION.TASK and (dest == nil or (dest.maps == nil and (dest.map == nil or dest.map == snap.world.map))) and
                gather.on_ground(snap, facts) and defend.attacked(snap, facts)
            if stays == false then
                result = {
                    state = found.state,
                    task = found.name,
                    step = 0,
                    reason = "plan",
                    kind = ACTION.HOLD,
                    awaits = awaited
                }
                staged = "wait:plan"
            end
        end
    end
    local walked = table.concat(path, ">") .. (found.via ~= nil and ">" .. found.via or "") .. (staged ~= "" and ">" .. staged or "")
    local names  = {}
    for name in string.gmatch(walked, "[^>]+") do
        if name ~= names[#names] then
            table.insert(names, name)
        end
    end
    local route = table.concat(names, ">")
    if sink ~= nil and sink.alarm ~= nil then
        trace.alarm(sink.brain, sink.bot, snap, sink.alarm, current, result ~= nil and result.task or found.name, route)
    end
    if sink ~= nil and found.name == "FIELD" and #(snap.party or {}) > 0 then
        local action = result or found.action or {}
        local dest   = action.dest or {}
        local seen   = string.format("%s kind=%s dest=%s:%s,%s maps=%s", route, tostring(action.kind),
            tostring(dest.map), tostring(dest.x), tostring(dest.y), table.concat(dest.maps or {}, ","))
        if paths[owner] ~= seen then
            paths[owner] = seen
            log("debug", string.format("[brain:path] bot=%s at %s:%s,%s %s", owner, tostring(snap.world.map),
                tostring(snap.world.x), tostring(snap.world.y), seen))
        end
    end
    -- The cooldown gap can turn the found task into the current one (a hit while drinking finds DEFEND, whose
    -- swing waits, and the gap drinks again): that is the task already running, so it is not interrupted.
    if result == nil or (current ~= nil and result.task == current) then
        return nil, revisit
    end
    if result.kind == ACTION.HOLD or result.kind == ACTION.ATTACK then
        result.guard = facing.guard(snap)
    end
    local picked = result.task .. ":" .. tostring(result.buff or result.text or "")
    if sink ~= nil and picks[owner] ~= picked then
        picks[owner] = picked
        trace.decide(sink.brain, sink.bot, snap, result, route, current)
    end
    if data.journal or data.trace then
        M.offers[owner] = { {
            task = result.task,
            value = found.worth or 0,
            action = describe(result),
            path = route
        } }
    end
    return result, revisit
end

function M.mark(snap, decision)
    local marks = snap.record.memory.marks
    if marks == nil and (decision == nil or decision.debuff == nil) then
        return false
    end
    local alive = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        alive[tostring(mob.oid)] = true
    end
    local kept    = {}
    local changed = false
    for key, names in pairs(marks or {}) do
        if alive[key] then
            kept[key] = names
        else
            changed = true
        end
    end
    if decision ~= nil and decision.debuff ~= nil and decision.oid ~= nil then
        local key   = tostring(decision.oid)
        local names = {}
        for name, at in pairs(kept[key] or {}) do
            names[name] = at
        end
        names[decision.debuff] = snap.now
        kept[key]              = names
        changed                = true
    end
    if changed == false then
        return false
    end
    snap.record.memory.marks = next(kept) ~= nil and kept or nil
    return true, snap.record.memory.marks
end

function M.errand(snap, decision)
    local errand = snap.record.memory.errand
    if decision ~= nil and decision.awaits ~= nil then
        return false
    end
    local going = decision ~= nil and ERRANDS[decision.task] and (decision.kind == ACTION.MOVE or decision.kind == ACTION.SAY or decision.kind == ACTION.TALK)
    if going and errand ~= nil and errand.name == decision.task then
        return false
    end
    local found = going and { name = decision.task, at = snap.now } or nil
    if found == nil and errand == nil then
        return false
    end
    snap.record.memory.errand = found
    return true, found
end

function M.fleeing(snap, decision)
    if decision == nil or decision.fleeing == nil then
        return nil
    end
    snap.record.memory.fleeing = decision.fleeing
    return decision.fleeing
end

function M.warded(snap, decision)
    if decision == nil or decision.ward == nil then
        return nil
    end
    local warded = snap.record.memory.warded or {}
    warded[decision.ward] = snap.now
    snap.record.memory.warded = warded
    return warded
end

function M.entered(snap, facts)
    local roster = ground.roster_of(snap.world.map)
    local entry  = snap.record.memory.entry
    if snap.self.ghost or (roster == nil and entry == nil) or (entry ~= nil and entry.roster == roster) then
        return false, entry
    end
    if roster == nil then
        return true, nil
    end
    if entry ~= nil then
        return true, { roster = roster, ready = entry.ready, at = entry.at, map = entry.map }
    end
    local rest  = require("brain.tasks.rest")
    local ready = rest.low(snap, facts) == false and (snap.self.mp or 0) >= rest.mana_need(snap, facts)
    return true, { roster = roster, ready = ready, at = snap.now, map = snap.world.map }
end

function M.flee(snap, decision)
    if decision == nil or decision.task ~= "ESCAPE" or snap.self.ghost or (danger.floor(snap.world.map) == false and decision.hemmed ~= true) then
        return nil
    end
    for _, member in ipairs(decision.hemmed and {} or party.members(snap)) do
        if member.world.map ~= snap.world.map then
            return nil
        end
    end
    local fled   = snap.record.memory.fled or {}
    local mine   = danger.power(snap)
    local roster = ground.roster_of(snap.world.map)
    local marked = false
    if decision.proven ~= false and danger.fled(snap, snap.world.map) == false then
        fled[tostring(snap.world.map)] = { power = mine, at = snap.now, ends = snap.now + (decision.revive or 0) }
        marked = true
    end
    if roster ~= nil then
        local prior   = fled["r:" .. roster]
        local strikes = type(prior) == "table" and prior.power == mine and prior.strikes or 0
        local entry   = snap.record.memory.entry
        if type(entry) == "table" and entry.roster == roster and entry.ready then
            strikes = strikes + 1
        end
        fled["r:" .. roster] = { power = mine, at = snap.now, strikes = strikes, map = snap.world.map }
        marked = true
    end
    if marked == false then
        return nil
    end
    snap.record.memory.fled = fled
    local plan              = snap.record.memory.commit or snap.record.memory.solo
    local released          = false
    local bundle            = roster ~= nil and ground.named(plan) or nil
    for _, floor in ipairs(bundle ~= nil and bundle.floors or {}) do
        released = released or floor.map == snap.world.map
    end
    return fled, released
end

function M.commit(snap, facts)
    local memory = snap.record.memory
    local alone = #(snap.group or {}) == 0
    if alone == false and party.known(snap) == false then
        return false, memory.commit, memory.swept, memory.solo
    end
    local pinned = party.pin(snap)
    if pinned ~= nil then
        local swept = memory.swept
        if swept == nil or swept.name ~= pinned then
            swept = { name = pinned, floors = {} }
        end
        return pinned ~= memory.commit or pinned ~= memory.solo or swept ~= memory.swept, pinned, swept, pinned
    end
    local plan = party.plan(snap, facts)
    if planner.stale(snap) ~= nil then
        return false, memory.commit, memory.swept, memory.solo
    end
    local chosen = plan ~= nil and plan.name or nil
    local name   = nil
    local solo   = nil
    if alone then
        solo = chosen
    else
        name = snap.leader == snap.self.name and chosen or memory.commit
    end
    local swept = memory.swept
    if plan ~= nil and (swept == nil or swept.name ~= plan.name) then
        swept = { name = plan.name, floors = {} }
    end
    return name ~= memory.commit or swept ~= memory.swept or solo ~= memory.solo, name, swept, solo
end

function M.sweep(snap, decision)
    local swept = snap.record.memory.swept
    if swept == nil or decision == nil or decision.kind ~= ACTION.ATTACK or swept.floors[tostring(snap.world.map)] ~= nil or decision.occupy == nil or decision.occupy.map ~= snap.world.map then
        return nil
    end
    local copy = { name = swept.name, floors = {} }
    for key, value in pairs(swept.floors) do
        copy.floors[key] = value
    end
    copy.floors[tostring(snap.world.map)] = true
    return copy
end

function M.lap(brain, bot, snap, decision, facts)
    local memory = snap.record.memory
    if decision == nil then
        return
    end
    if memory.servicing == nil and memory.serviced == nil then
        memory.servicing = { at = snap.now }
        brain:remember(bot, "servicing", memory.servicing)
        return
    end
    if decision.lap_done ~= nil then
        local dry = {}
        for map, at in pairs(memory.dry or {}) do
            dry[map] = at
        end
        for _, map in ipairs(decision.lap_done.maps) do
            dry[tostring(map)] = snap.now
        end
        memory.dry       = dry
        memory.servicing = { at = snap.now, leave = true, lapped = true, group = { table.unpack(snap.group or {}) } }
        local pinned     = party.pin(snap)
        memory.ground    = pinned or memory.ground
        memory.commit    = pinned
        memory.solo      = pinned
        memory.swept     = pinned ~= nil and { name = pinned, floors = {} } or nil
        memory.leg       = nil
        memory.aim       = nil
        memory.search    = nil
        memory.roam      = nil
        brain:remember(bot, "roam", nil)
        brain:remember(bot, "dry", dry)
        brain:remember(bot, "servicing", memory.servicing)
        if pinned ~= nil then
            brain:remember(bot, "ground", pinned)
        end
        brain:remember(bot, "commit", memory.commit)
        brain:remember(bot, "solo", memory.solo)
        brain:remember(bot, "swept", memory.swept)
        brain:remember(bot, "leg", nil)
        brain:remember(bot, "aim", nil)
        brain:remember(bot, "search", nil)
        return
    end
    if decision.searching then
        if memory.search == nil or memory.search.map ~= snap.world.map then
            memory.search = { map = snap.world.map, from = snap.now }
            brain:remember(bot, "search", memory.search)
        end
    elseif decision.kind == ACTION.ATTACK then
        if memory.search ~= nil then
            memory.search = nil
            brain:remember(bot, "search", nil)
        end
    end
    if decision.abandon == true then
        memory.sweep_off = snap.world.map
        memory.sweeping  = nil
        memory.sweep     = nil
        brain:remember(bot, "sweep_off", memory.sweep_off)
        brain:remember(bot, "sweeping", nil)
        brain:remember(bot, "sweep", nil)
    end
    if decision.onward ~= nil and (memory.sweep_goal == nil or memory.sweep_goal.map ~= decision.onward.map or memory.sweep_goal.x ~= decision.onward.x or memory.sweep_goal.y ~= decision.onward.y) then
        memory.sweep_goal = decision.onward
        brain:remember(bot, "sweep_goal", memory.sweep_goal)
    end
    if decision.viewed ~= nil then
        local roam = { map = snap.world.map, keys = {} }
        if memory.roam ~= nil and memory.roam.map == snap.world.map then
            for key in pairs(memory.roam.keys) do
                roam.keys[key] = true
            end
        end
        for _, key in ipairs(decision.viewed) do
            roam.keys[key] = true
        end
        memory.roam = roam
        brain:remember(bot, "roam", roam)
    end
    -- Deciding to service is shared by the whole group: whoever starts it (the bundle ended, or a member
    -- leaves the ground mid-hunt for supplies), everyone leaves the ground, services on its own and meets
    -- at the entrance again. Before, only the leader's servicing reached the others, and a member leaving
    -- for supplies started none, so the rest kept hunting alone on the floor (WA+PO 세작, 656s).
    local members = party.members(snap)
    if #members > 0 and memory.servicing == nil and party.errands[decision.task] and decision.kind == ACTION.MOVE and ground.floor_at(snap.world.map) ~= nil then
        memory.servicing = { at = snap.now, leave = true }
        brain:remember(bot, "servicing", memory.servicing)
    end
    local newest = nil
    for _, member in ipairs(members) do
        local started = member.servicing
        if started ~= nil and started.at ~= memory.serviced and (newest == nil or started.at > newest.at) and (memory.servicing == nil or started.at > memory.servicing.at) then
            newest = started
        end
    end
    if newest ~= nil then
        memory.servicing = newest
        memory.serviced  = newest.at
        brain:remember(bot, "servicing", memory.servicing)
        brain:remember(bot, "serviced", memory.serviced)
    end
    -- Servicing is over once I hunt again, or once I came back into the ground after it began: only the one in
    -- front takes a hunting spot, so a poet that followed its warrior back in kept its servicing and walked
    -- out again every time it entered (offline WA+PO, 482-911s).
    if memory.servicing ~= nil and decision.task == "FIELD" and (decision.occupy ~= nil or party.returned(snap, facts)) then
        local crew_busy = false
        for _, member in ipairs(party.members(snap)) do
            crew_busy = crew_busy or (member.errand ~= nil and member.self.ghost == false)
        end
        if crew_busy == false and require("brain.tasks.supply").ordered(snap, facts) == false then
            memory.serviced  = memory.servicing.at
            memory.servicing = nil
            brain:remember(bot, "serviced", memory.serviced)
            brain:remember(bot, "servicing", nil)
        end
    end
end

-- What a plan of an area cast keeps between decisions: the cast it began with, when its pack first held enough, and
-- the floor it was dropped on (policies.sweep).
function M.sweeping(brain, bot, snap, facts)
    local sweep   = require("brain.policies.sweep")
    local swept   = sweep.plan(snap, facts)
    local filling = swept ~= nil and swept.stage ~= "gather" and (snap.record.memory.sweep_owed == swept.owed and snap.record.memory.sweep or snap.now) or nil
    local owed    = filling ~= nil and swept.owed or nil
    if owed ~= snap.record.memory.sweep_owed then
        brain:remember(bot, "sweep_owed", owed)
        snap.record.memory.sweep_owed = owed
    end
    if filling ~= snap.record.memory.sweep then
        brain:remember(bot, "sweep", filling)
        snap.record.memory.sweep = filling
    end
    local going = swept ~= nil and swept.spell or nil
    if going ~= snap.record.memory.sweeping then
        brain:remember(bot, "sweeping", going)
        snap.record.memory.sweeping = going
    end
    local off = snap.record.memory.sweep_off
    if off ~= nil and off ~= snap.world.map then
        off = nil
    end
    if off ~= snap.record.memory.sweep_off then
        brain:remember(bot, "sweep_off", off)
        snap.record.memory.sweep_off = off
    end
end

function M.first(brain, bot, current, alarm)
    local owner = bot:name()
    local snap  = profile.measure(owner, "snapshot", snapshot.take, brain, bot)
    local facts = query.bind(brain, bot, snap)
    battle.focus(snap)
    local apart = #(snap.party or {}) > 0 and escort.complete(snap, facts) == false
    if apart and snap.record.memory.apart == nil then
        brain:remember(bot, "apart", snap.now)
        snap.record.memory.apart = snap.now
    elseif apart == false and snap.record.memory.apart ~= nil then
        brain:remember(bot, "apart", nil)
        snap.record.memory.apart = nil
    end
    local rising = raise.rising(snap, facts)
    if rising ~= snap.record.memory.rising then
        brain:remember(bot, "rising", rising)
        snap.record.memory.rising = rising
    end
    M.sweeping(brain, bot, snap, facts)
    -- Fallen, what I dealt the mobs is gone with me, as the server's mob forgets an attacker that is dead (ai
    -- forget_departed): kept past my fall, the mobs I had struck were taken for mine still, and a 검성 was raised
    -- beside 14 흉노 its two 진선 took for theirs after their own falls and raises, and struck down 0.6s and 0.8s after
    -- (online 20261128-221522, 22:25:20.6-21.2 and 22:27:57.5-58.3).
    if snap.self.ghost and snap.record.memory.dealt ~= nil then
        brain:remember(bot, "dealt", nil)
        snap.record.memory.dealt = nil
    end
    local threat = snap.self.ghost == false and profile.measure(owner, "fatal", danger.fatal, snap, facts) or nil
    if threat ~= nil then
        log("debug", string.format("[brain:decide] peril %s attack=%s at map=%d %d,%d", tostring(threat.name),
            tostring(threat.attack), snap.world.map, threat.x or -1, threat.y or -1))
        local perils = snap.record.memory.perils or {}
        perils[tostring(snap.world.map)] = { mob = threat.id, stats = threat, at = snap.now }
        brain:remember(bot, "perils", perils)
        snap.record.memory.perils = perils
    end
    local spot = snap.record.memory.spot
    if spot == nil or spot.map ~= snap.world.map or spot.x ~= snap.world.x or spot.y ~= snap.world.y then
        spot = { map = snap.world.map, x = snap.world.x, y = snap.world.y, at = snap.now }
        brain:remember(bot, "spot", spot)
        snap.record.memory.spot = spot
    end
    profile.measure(owner, "alert", alert.watch, brain, bot, snap, facts)
    local pinned = party.pin(snap)
    if pinned ~= nil and snap.record.memory.ground ~= pinned then
        brain:remember(bot, "ground", pinned)
        snap.record.memory.ground = pinned
    end
    local changed, commit, swept, solo = M.commit(snap, facts)
    if changed then
        brain:remember(bot, "commit", commit)
        brain:remember(bot, "swept", swept)
        brain:remember(bot, "solo", solo)
        snap.record.memory.commit = commit
        snap.record.memory.swept  = swept
        snap.record.memory.solo   = solo
    end
    local decision, revisit = M.choose(snap, facts, current, { brain = brain, bot = bot, alarm = alarm })
    if data.journal then
        local before = hops[owner]
        if before ~= nil and before.map ~= snap.world.map then
            log("debug",
                string.format("[brain:hop] bot=%s t=%s gap=%.0f from=%s:%s,%s to=%s:%s,%s task=%s kind=%s dest=%s", owner,
                    tostring(snap.now), snap.now - before.t,
                    tostring(before.map), tostring(before.x), tostring(before.y), tostring(snap.world.map),
                    tostring(snap.world.x), tostring(snap.world.y),
                    tostring(before.task), tostring(before.kind), tostring(before.dest)))
        end
        local dest = decision ~= nil and decision.dest or nil
        hops[owner] = {
            map = snap.world.map,
            x = snap.world.x,
            y = snap.world.y,
            t = snap.now,
            task = decision ~= nil and decision.task or nil,
            kind = decision ~= nil and decision.kind or nil,
            dest = dest ~= nil and (dest.map or (dest.maps ~= nil and dest.maps[1])) or nil
        }
    end
    M.lap(brain, bot, snap, decision, facts)
    local posted = party.profile(snap, facts, decision)
    brain:post(bot, posted)
    party.posted[snap.self.name or ""] = posted
    traffic.present(snap, facts, decision, posted)
    -- A ground is claimed from when it is chosen, not from when the walk to it starts: claimed then, three crews that
    -- chose within seconds of each other all saw 흑해골굴 free and went there together (online 170334, 174502). On a
    -- floor of the ground the floor hunted is claimed instead (hunt occupied).
    local chosen = snap.self.ghost == false and party.plan(snap, facts) or nil
    local first  = chosen ~= nil and chosen.floors ~= nil and chosen.floors[1] or nil
    local inside = false
    for _, floor in ipairs(chosen ~= nil and chosen.floors or {}) do
        inside = inside or floor.map == snap.world.map
    end
    if first ~= nil and (first.kills or 0) > 0 and inside == false then
        brain:occupy(bot, first.map, first.kills / (#(snap.party or {}) + 1))
        if claims[snap.self.name] ~= first.map then
            claims[snap.self.name] = first.map
            log("debug", string.format("[brain:claim] bot=%s map=%d rate=%.3f", snap.self.name, first.map,
                first.kills / (#(snap.party or {}) + 1)))
        end
    end
    local moved, entry = M.entered(snap, facts)
    if moved then
        snap.record.memory.entry = entry
        brain:remember(bot, "entry", entry)
        if entry ~= nil and party.entering(snap, facts, entry.map or snap.world.map) then
            snap.record.memory.joined      = entry.at
            snap.record.memory.joined_crew = { table.unpack(snap.group or {}) }
            brain:remember(bot, "joined", entry.at)
            brain:remember(bot, "joined_crew", snap.record.memory.joined_crew)
        end
    end
    local fled, released = M.flee(snap, decision)
    if fled ~= nil then
        brain:remember(bot, "fled", fled)
    end
    local pinned = party.pin(snap)
    if released and pinned == nil then
        for _, name in ipairs({ "commit", "solo", "aim" }) do
            snap.record.memory[name] = nil
            brain:remember(bot, name, nil)
        end
    elseif released then
        snap.record.memory.ground = pinned
        snap.record.memory.commit = pinned
        snap.record.memory.solo   = pinned
        snap.record.memory.aim    = nil
        brain:remember(bot, "ground", pinned)
        brain:remember(bot, "commit", pinned)
        brain:remember(bot, "solo", pinned)
        brain:remember(bot, "aim", nil)
    end
    local swept = M.sweep(snap, decision)
    if swept ~= nil then
        brain:remember(bot, "swept", swept)
    end
    local warded = M.warded(snap, decision)
    if warded ~= nil then
        brain:remember(bot, "warded", warded)
    end
    local fleeing = M.fleeing(snap, decision)
    if fleeing ~= nil then
        brain:remember(bot, "fleeing", fleeing)
    end
    local changed, errand = M.errand(snap, decision)
    if changed then
        brain:remember(bot, "errand", errand)
    end
    local remarked, marks = M.mark(snap, decision)
    if remarked then
        brain:remember(bot, "marks", marks)
    end
    if decision ~= nil and decision.looted ~= nil then
        snap.record.memory.looted = decision.looted
        brain:remember(bot, "looted", decision.looted)
    end
    if decision ~= nil and decision.kind == ACTION.HOLD and decision.guard ~= nil then
        brain:face(bot, decision.guard.x, decision.guard.y)
    end
    if decision ~= nil and decision.shop ~= nil then
        snap.record.memory.shop = decision.shop
        brain:remember(bot, "shop", decision.shop)
    end
    if decision ~= nil and decision.leg ~= nil then
        snap.record.memory.leg = decision.leg
        brain:remember(bot, "leg", decision.leg)
    end
    if decision ~= nil and decision.aim ~= nil and decision.aim ~= snap.record.memory.aim then
        snap.record.memory.aim = decision.aim
        brain:remember(bot, "aim", decision.aim)
    end
    return decision, revisit
end

local paused = {}

function M.decide(brain, bot)
    local owner = bot:name()
    local held  = paused[owner]
    local due   = nil
    if held ~= nil then
        local left = (held.ends - clock()) // 1000
        if left > 0 and bot:hp() >= held.hp and bot:map() == held.map then
            held.decision.revisit = left
            return held.decision
        end
        due           = left <= 0 and held.ends or nil
        paused[owner] = nil
    end
    profile.start(owner)
    local began             = clock()
    local decision, revisit = M.first(brain, bot, nil)
    -- A lag counts no longer than the hold it followed, and an action decided while cooling without a hold counts
    -- the time of its own decision: the holds alone are measured after, so one decision slower than its cooldown
    -- would lead every later one past its hold and never be measured again.
    local lagged            = nil
    if due ~= nil then
        lagged = math.min((clock() - due) / 1000, held.decision.pause)
    elseif decision ~= nil and decision.pause == nil and (decision.cooling or 0) > 0 then
        lagged = (clock() - began) / 1000
    end
    if lagged ~= nil then
        local lag   = lags[owner] or { count = 0, total = 0 }
        lag.count   = lag.count + 1
        lag.total   = lag.total + lagged
        lags[owner] = lag
    end
    profile.finish(brain, bot, owner)
    if decision ~= nil and decision.pause ~= nil then
        -- The hold runs from the look its cooldown was read in (began), not from the end of the decision that chose
        -- it: run from there, every cast went out later by that decision's time, a poet's every 365ms under a 333ms
        -- cooldown (online 20261122-213551, median). A hold that has run out by now is none, and I decide again.
        local ends = began + decision.pause * 1000
        local left = (ends - clock()) // 1000
        if left <= 0 then
            return M.decide(brain, bot)
        end
        paused[owner]    = { ends = ends, hp = bot:hp(), map = bot:map(), decision = decision }
        decision.revisit = math.min(decision.revisit, left)
    end
    return decision or { state = "PREPARE", reason = "idle", kind = ACTION.HOLD, revisit = revisit }
end

return M
