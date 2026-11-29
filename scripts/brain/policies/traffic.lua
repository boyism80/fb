local data   = require("brain.data.combat")
local magic  = require("brain.data.spells")
local combat = require("brain.policies.combat")
local party  = require("brain.policies.party")
local score  = require("brain.policies.score")
local value  = require("brain.policies.value")

local M = {}

local LIMIT = 64

local function aids(profile, going)
    if type(going) == "table" and going.x ~= nil then
        return false
    end
    if type(profile) ~= "table" then
        return false
    end
    for _, learned in ipairs(profile.spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "HEAL" and spell.self ~= true then
            return true
        end
    end
    return false
end

-- A walk stopped at a bot of ours in a narrow way is untangled for every bot of ours round it at once: their tiles,
-- the tiles their walks head for and who goes first make one plan of steps, solved in one pass (atlas untangle,
-- PIBT), which each of them then walks in step (follow). Left to each to step aside on its own, the one asked to make
-- way found its own way out taken by a third, and two crews stood in the way down to 흑해골굴 from 국내성 for ten
-- minutes (online 170334, 17:05-17:15; user 11-15: one computation moves every bot that has to). The bot whose walk
-- stopped goes first, a bot walking somewhere next, and a bot waiting moves only when pushed.
-- A bot already in a plan on this map is moved by that plan, never by a second one made over it: made by both bots of a
-- swap at once, each plan wiped the other's, the steps walked never matched, and a poet planned 39 times in ten minutes
-- on 평양흑해골굴 (online 200750, 20:17:07). In one made since my walk set off, I end my walk to follow it; with another
-- bot in one, I wait for that plan to end as I wait for any bot in my way, and so I do in one I was in before my walk
-- set off: the decision that set it off had my step to weigh and put the walk first. Handed to that plan again, a 검황
-- that walked to strike the skeleton on its poet ended 3317 walks at once in seven minutes, cast 건곤대나이 seven times
-- at the two mobs beside it and stood on its tile until the run ended (online 20261122-153924, 15:43:49-15:51:00).
-- A healer that stands is left where it is, but for the one my walk stopped at: it stands in my way and only the plan
-- takes it out of it, me stepping back first where it has no other way out (user 11-24). Left in place with the rest, a
-- poet between its rogue and a 칼든해골 in a one-tile neck of 국내해골굴 stood there 100s while the rogue's walk stopped
-- at it 36 times and no plan was made (online 20261123-063306, 06:37:50-06:39:30), and a rogue walking to the next
-- floor of 동부여유령굴 stopped at its standing poet 23 times in 200s (offline profile rp 유령굴 seed 6, 276-480s, run
-- 20261124-093118). A walk to a place I chose to stand on moves no healer: another place does as well.
-- A plan holds the steps that untangle and no more: it ends once my walk is on the tile it stopped at and every bot
-- that only made way has made its last step, and each walks on by its own decision. Made to the end of every walk,
-- 13 of 29 plans were 6 to 48 steps long and kept their bots in step for seconds (online 20261123-063306, 110553,
-- 112022, 150602, 153042; user 11-24: a plan is made and walked in the shortest time). A way round on which no bot
-- makes way and my walk never takes the tile it stopped at is no plan: it is my own walk, and made a plan it held a
-- bot that stood still on its tile for the 34 steps of another's walk round it (offline run 20261124-094621, map
-- 5244, 322.7s).
-- A plan lasts until each of its bots has walked its part or one of them cannot: a step that fails, a bot off its part
-- or off the map calls it off for all of them at once (cancel), so none waits on a part that is walked no more and none
-- walks on alone (user 11-26: the bot whose step failed tells it and the plan is called off there and then; with that
-- there is no time a plan has to be walked in). Before, the wait on a bot of a plan had no end, and a bot under blows
-- that struck back on its turn kept its crew waiting for up to 18% of a poet's time (online runs of 20261116); the
-- plan then ended by its time, 0.75s a step from when it was made (user 11-24), and a bot struck on its turn has since
-- walked its step first (fight, plan_step).
-- A crewmate under 차폐 walks no step until it is over (walk.rooted), so it is no bot of a plan and its tile is shut
-- as a wall's: planned for as the others are, it called the plan off on its turn and my walk asked for the next one,
-- 61 plans of 549 so ended in 24 8-minute seeds (offline profile trio, run 20261126-091806).
local function rooted(profile)
    for _, name in ipairs(type(profile) == "table" and profile.buffs or {}) do
        local spell = magic.spells[name]
        if spell ~= nil and spell.trigger == "COVER" then
            return true
        end
    end
    return false
end

local function engaged(query, snap, name)
    local plan = query.directed(name)
    return type(plan) == "table" and plan.map == snap.world.map
end

local function cancel(snap, facts, plan, why)
    log("debug", string.format("[brain:traffic] bot=%s drops %s at %s,%s done=%s/%d why=%s", snap.self.name,
        tostring(plan.id), tostring(snap.world.x), tostring(snap.world.y), tostring(plan.done), #(plan.steps or {}), why))
    for _, name in ipairs(plan.members or {}) do
        local other = facts.directed(name)
        if type(other) == "table" and other.id == plan.id then
            facts.direct(name, nil)
        end
    end
end

function M.underway(snap, facts)
    return facts.directed ~= nil and engaged(facts, snap, snap.self.name)
end

-- The steps of a plan are walked one at a time, a bot onto its tile once no other bot of the plan stands on it
-- (follow), so steps no such order walks are no plan: it would hold its bots for good. The calculator keeps one bot a
-- tile and of two on one tile sees one: for a 도적 on 15,13 of 사마귀굴 416 walking at the landing 16,13, where its
-- 전사 and its 도사 stood, it had the 도적 and the 전사 trade tiles, and the two waited on each other for 6.7s, until
-- the 전사 left the tile by a swing it walked up to (offline profile trio seed 16, 383.3-390.0s, run
-- 20261126-083130). A bot gone through a warp is in no bot's way.
local function walkable(query, map, paths)
    local at, length = {}, 0
    for index, path in ipairs(paths) do
        at[index] = path[1]
        length    = math.max(length, #path)
    end
    local function taken(index, tile)
        for other, stood in ipairs(at) do
            if other ~= index and stood.x == tile.x and stood.y == tile.y and
                (query.warp == nil or query.warp(map, stood.x, stood.y) ~= true) then
                return true
            end
        end
        return false
    end
    for step = 2, length do
        local left = {}
        for index, path in ipairs(paths) do
            local target = path[step]
            if target ~= nil and (target.x ~= at[index].x or target.y ~= at[index].y) then
                left[index] = target
            end
        end
        local moved = true
        while moved and next(left) ~= nil do
            moved = false
            for index, target in pairs(left) do
                if taken(index, target) == false then
                    at[index], left[index], moved = target, nil, true
                end
            end
        end
        if next(left) ~= nil then
            return false
        end
    end
    return true
end

-- A walk at a mob that no plan takes past the crewmate it stopped at leaves the strikers behind a crewmate that keeps
-- off the mobs, the mobs on it out of their reach: that crewmate comes in behind them instead, to a tile my side of
-- it, and a striker takes the tile my walk stopped from, the one the mobs then come to, I myself where the way lets
-- me and another of us beside it where not; the rest are pushed. Asked for the walk alone, the calculator had no plan
-- for a 전사 behind its 도사 at the mouth of the four tiles west of the landing of 사마귀굴 416, its 도적 in the tile
-- north of it, as the only tile beside the 거미 and the 사마귀랑 it walked at was the 도사's own, and the three stood
-- there for the last 60s of the run (offline profile trio seed 22, 420-480s, run 20261126-055111, the scene put to the
-- calculator; user 11-26: the striker gives way, the 도사 comes in behind and the 도적 fights at the mouth). A plan
-- counts only where it ends with that crewmate on its tile and the striker on mine.
local function behind(snap, query, movers, names, stood, blocked, destination, event)
    movers, names = { table.unpack(movers) }, { table.unpack(names) }
    for _, bot in ipairs(stood) do
        table.insert(movers, { x = bot.x, y = bot.y, range = 0, priority = 0 })
        table.insert(names, bot.name)
    end
    local stopper = nil
    for index, mover in ipairs(movers) do
        stopper = (mover.x == event.x and mover.y == event.y) and index or stopper
    end
    if destination.mob == nil or stopper == nil or query.walled == nil then
        return movers, names, nil
    end
    local melee = { [snap.self.name] = score.melee(snap, query) }
    for _, member in ipairs(party.members(snap)) do
        melee[member.self.name] = score.melee(member, query)
    end
    if melee[names[stopper]] ~= false then
        return movers, names, nil
    end
    local walls = { { x = event.x, y = event.y } }
    for _, tile in ipairs(blocked) do
        table.insert(walls, tile)
    end
    local reach = #movers
    local goals = {}
    for dx = -reach, reach do
        for dy = -(reach - math.abs(dx)), reach - math.abs(dx) do
            local x, y = snap.world.x + dx, snap.world.y + dy
            if (dx ~= 0 or dy ~= 0) and x >= 0 and y >= 0 and (query.floor == nil or query.floor(snap.world.map, x, y)) and
                (query.warp == nil or query.warp(snap.world.map, x, y) ~= true) then
                table.insert(goals, { x = x, y = y, range = 0 })
            end
        end
    end
    local steps = #goals > 0 and query.walled(snap.world.map, snap.world.x, snap.world.y, goals, walls) or {}
    local rooms = {}
    for index, goal in ipairs(goals) do
        if type(steps[index]) == "number" and steps[index] <= reach then
            table.insert(rooms, { x = goal.x, y = goal.y, steps = steps[index] })
        end
    end
    table.sort(rooms, function(left, right)
        if left.steps ~= right.steps then
            return left.steps < right.steps
        elseif left.x ~= right.x then
            return left.x < right.x
        else
            return left.y < right.y
        end
    end)
    local fronts = { 1 }
    for index, name in ipairs(names) do
        if index ~= 1 and index ~= stopper and melee[name] == true then
            table.insert(fronts, index)
        end
    end
    for _, room in ipairs(rooms) do
        for _, front in ipairs(fronts) do
            local asked, order = {}, {}
            local function add(index, gx, gy, priority)
                table.insert(asked,
                    { x = movers[index].x, y = movers[index].y, gx = gx, gy = gy, range = 0, priority = priority })
                table.insert(order, names[index])
            end
            add(stopper, room.x, room.y, 2)
            add(front, snap.world.x, snap.world.y, 1)
            for index in ipairs(movers) do
                if index ~= stopper and index ~= front then
                    add(index, nil, nil, 0)
                end
            end
            local paths = query.untangle(snap.world.map, asked, blocked, LIMIT)
            local came  = paths ~= nil and paths[1][#paths[1]] or nil
            local stood = paths ~= nil and paths[2][#paths[2]] or nil
            if came ~= nil and came.x == room.x and came.y == room.y and stood ~= nil and stood.x == snap.world.x and
                stood.y == snap.world.y then
                return asked, order, paths
            end
        end
    end
    return movers, names, nil
end

function M.untangle(brain, bot, snap, query, destination, event, since)
    if event.gx == nil or snap.world.x == nil or query.untangle == nil then
        return false
    end
    if engaged(query, snap, snap.self.name) then
        return (query.directed(snap.self.name).made or 0) > since
    end
    local radius = math.max(data.sight.x, data.sight.y)
    local lead   = #(snap.group or {}) > 0 and party.vanguard_name(snap, query) or nil
    local movers = { {
        x = snap.world.x,
        y = snap.world.y,
        gx = event.gx,
        gy = event.gy,
        range = destination.range or 0,
        priority = snap.self.name == lead and 3 or 2
    } }
    local names  = { snap.self.name }
    local listed = { [snap.self.name] = true }
    local taken  = { [snap.world.x .. "," .. snap.world.y] = true }
    local held   = false
    local stood  = {}
    local bound  = {}
    local function join(name, at, going, profile)
        if listed[name] ~= nil or at == nil or at.x == nil or math.abs(at.x - event.x) + math.abs(at.y - event.y) > radius then
            return
        end
        if name ~= snap.self.name and rooted(profile) then
            listed[name] = true
            table.insert(bound, { x = at.x, y = at.y })
            return
        end
        local stopper = at.x == event.x and at.y == event.y and (destination.placed ~= true or destination.mob ~= nil)
        if name ~= snap.self.name and stopper == false and aids(profile, going) then
            listed[name] = true
            table.insert(stood, { name = name, x = at.x, y = at.y })
            return
        end
        local walking = type(going) == "table" and going.x ~= nil
        table.insert(movers, {
            x = at.x,
            y = at.y,
            gx = walking and going.x or nil,
            gy = walking and going.y or nil,
            range = 0,
            priority = name == lead and 3 or (walking and 1 or 0),
        })
        table.insert(names, name)
        listed[name]               = true
        taken[at.x .. "," .. at.y] = true
        held                       = held or (at.x == event.x and at.y == event.y)
    end
    for _, entry in ipairs(query.roster()) do
        local profile = entry.profile
        local ally    = query.ally(entry.name)
        local world   = type(profile) == "table" and profile.world or nil
        local going   = type(profile) == "table" and profile.going or nil
        if type(profile) == "table" and profile.self ~= nil and profile.self.ghost == false and
            (ally ~= nil or (world ~= nil and world.map == snap.world.map)) then
            join(entry.name, ally ~= nil and ally.x ~= nil and ally or world,
                type(going) == "table" and going.map == snap.world.map and going or nil, profile)
        end
    end
    for _, entry in ipairs(query.presences ~= nil and query.presences(snap.self.name) or {}) do
        local ally = query.ally(entry.name)
        if entry.map == snap.world.map then
            join(entry.name, ally ~= nil and ally.x ~= nil and ally or entry,
                entry.gx ~= nil and { x = entry.gx, y = entry.gy } or nil, nil)
        end
    end
    if held == false then
        return false
    end
    for _, name in ipairs(names) do
        if engaged(query, snap, name) then
            return false
        end
    end
    local blocked = {}
    local shut    = {}
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and shut[mob.x .. "," .. mob.y] == nil then
            shut[mob.x .. "," .. mob.y] = true
            table.insert(blocked, { x = mob.x, y = mob.y })
        end
    end
    for _, tile in ipairs(snap.world.occupied or {}) do
        if taken[tile.x .. "," .. tile.y] == nil and shut[tile.x .. "," .. tile.y] == nil then
            shut[tile.x .. "," .. tile.y] = true
            table.insert(blocked, { x = tile.x, y = tile.y })
        end
    end
    for _, tile in ipairs(bound) do
        if shut[tile.x .. "," .. tile.y] == nil then
            shut[tile.x .. "," .. tile.y] = true
            table.insert(blocked, tile)
        end
    end
    local fixed = { table.unpack(blocked) }
    for _, bot in ipairs(stood) do
        table.insert(fixed, { x = bot.x, y = bot.y })
    end
    local paths   = query.untangle(snap.world.map, movers, fixed, LIMIT)
    local through = 1
    if paths == nil then
        movers, names, paths = behind(snap, query, movers, names, stood, blocked, destination, event)
        if paths == nil then
            return false
        end
        for _, path in ipairs(paths) do
            for step = 2, #path do
                if path[step].x ~= path[step - 1].x or path[step].y ~= path[step - 1].y then
                    through = math.max(through, step)
                end
            end
        end
    else
        for step, at in ipairs(paths[1]) do
            if at.x == event.x and at.y == event.y then
                through = step
                break
            end
        end
        for index, path in ipairs(paths) do
            local moved = 1
            for step = 2, #path do
                if path[step].x ~= path[step - 1].x or path[step].y ~= path[step - 1].y then
                    moved = step
                end
            end
            through = movers[index].gx == nil and math.max(through, moved) or through
        end
    end
    if through == 1 then
        return false
    end
    local walked = {}
    for index, path in ipairs(paths) do
        walked[index] = { table.unpack(path, 1, through) }
    end
    if walkable(query, snap.world.map, walked) == false then
        log("debug", string.format("[brain:traffic] bot=%s has no plan at map=%d %d,%d: no order walks its steps",
            snap.self.name, snap.world.map, snap.world.x, snap.world.y))
        return false
    end
    local id    = snap.self.name .. "@" .. tostring(snap.now)
    local parts = {}
    for index, steps in ipairs(walked) do
        query.direct(names[index],
            { id = id, map = snap.world.map, steps = steps, done = 1, made = snap.now, members = names })
        local last = steps[#steps] or {}
        table.insert(parts, string.format("%s %d,%d>%s,%s/%d", names[index], movers[index].x, movers[index].y,
            tostring(last.x), tostring(last.y), #steps))
    end
    log("debug", string.format("[brain:traffic] bot=%s plans %s at map=%d: %s", snap.self.name, id, snap.world.map,
        table.concat(parts, "; ")))
    return true
end

-- Where a bot stands and where its walk heads are told to every agent while it stands where a plan may be needed: its
-- walk stopped, a plan moves it, or it waits by a warp. Told for every step of every bot, two thousand bots would
-- flood the master; told only here, a bot of another agent is moved by the plan as a bot of mine is.
function M.present(snap, facts, decision, posted)
    if facts.present == nil then
        return
    end
    local here    = snap.world
    local planned = facts.directed ~= nil and facts.directed(snap.self.name) ~= nil
    local blocked = type(posted) == "table" and posted.blocker ~= nil
    local near    = false
    if decision ~= nil and decision.kind == ACTION.HOLD and here.x ~= nil and facts.warp ~= nil then
        for dx = -data.adjacent, data.adjacent do
            for dy = -(data.adjacent - math.abs(dx)), data.adjacent - math.abs(dx) do
                near = near or facts.warp(here.map, here.x + dx, here.y + dy) == true
            end
        end
    end
    local going = type(posted) == "table" and posted.going or nil
    if here.x ~= nil and snap.self.ghost == false and (planned or near or blocked) then
        facts.present(snap.self.name, {
            map = here.map,
            x = here.x,
            y = here.y,
            gx = type(going) == "table" and going.map == here.map and going.x or nil,
            gy = type(going) == "table" and going.map == here.map and going.y or nil,
        })
    else
        facts.present(snap.self.name, nil)
    end
end

local waits = {}

local function same(step, x, y)
    return step ~= nil and step.x == x and step.y == y
end

-- A plan is mine while I stand on its map and no step failed since it was made. A failed step drops it, so no bot of
-- the plan waits on a part that is not walked any more, and the walk that failed asks for a new plan from where all
-- stand now. The failure is ordered against the plan by time, not by the retry wait still running: the wait is gone
-- in 100ms to a few seconds, a mage that next decided seconds later found none and stepped seven times into a poet
-- that had left the plan, while its warrior waited 29s before the door (online 20261115-125736, 13:00:22-13:00:51).
function M.planned(snap, facts)
    local plan = facts.directed ~= nil and facts.directed(snap.self.name) or nil
    if type(plan) ~= "table" then
        return false
    end
    local record = snap.record.failures["TRAFFIC"]
    local failed = record ~= nil and snap.now - record.age >= (plan.made or 0)
    if plan.map ~= snap.world.map or failed then
        cancel(snap, facts, plan, failed and "step" or "map")
        return false
    end
    return true
end

-- It is my turn to step: my part has a step left and no bot of the plan is still to walk before it.
function M.stepping(snap, facts)
    local action = M.follow(snap, facts)
    return action ~= nil and action.kind == ACTION.MOVE
end

-- My next step keeps every bot of the plan still walking on its way, so whatever else I do first costs each of them
-- the time of that action. Ordered before every other answer, a poet waited on its plan 14s beside its vanguard
-- falling to two mobs without one heal, and the vanguard died (online 180725, 18:14:14-18:14:30; user 11-14:
-- survival comes first).
function M.worth(snap, facts)
    local plan    = facts.directed(snap.self.name)
    local walking = 0
    for _, name in ipairs(type(plan) == "table" and plan.members or {}) do
        local other = facts.directed(name)
        if type(other) == "table" and other.id == plan.id and (other.done or 1) < #(other.steps or {}) then
            walking = walking + 1
        end
    end
    local worth = value.baseline(snap, facts)
    local base  = walking * (snap.pace.swing or data.swing) / 1000 * worth.value
    if base <= 0 or #(snap.group or {}) == 0 then
        return base
    end
    local mend = false
    for _, heal in ipairs(combat.options(snap, {}).heal) do
        if heal.others and heal.mp <= (snap.self.mp or 0) then
            mend = true
            break
        end
    end
    if mend == false then
        return base
    end
    local risk = 0
    local cast = combat.cast(snap)
    for _, member in ipairs(party.members(snap)) do
        local hp = member.self.hp or 0
        if member.self.ghost == false and hp > 0 and facts.ally(member.self.name) ~= nil and
            combat.pressure(snap, member, cast) >= hp then
            risk = risk + party.death(snap, facts, member, worth)
        end
    end
    return math.max(0, base - risk)
end

-- My part of a plan is walked one step at a time, a step once every other bot of the plan has walked the one before:
-- walked ahead, a bot that only had to wait reached a tile another had yet to pass through. Steps that keep me where I
-- am are passed at once, and only a bot in sight and on its own part is waited for, as its next step is what wakes me:
-- waiting on one out of sight, a poet held in 국내성 for minutes after its rogue had crossed (online 174502, 17:46:27).
-- A bot whose part stepped it aside keeps that tile while any other bot of the plan walks: back on the tile it waited
-- on as soon as its own part ended, a poet took again the tile its rogue had to step to, and their vanguard stood 45s
-- before the door (online 180725, 18:09:41-18:10:21). One that has just stepped and not yet counted the step is still
-- on its part: taken as off it, a 전사 pushed to the end of a dead end ended its part 0.58s into a plan of five steps,
-- walked back onto the tile its 도사 had yet to step to, and the 도사 and the 도적 dropped the plan at their third
-- step (offline profile trio seed 13, 339.2-340.6s, run 20261126-064151). A crewmate fallen with steps left walks them
-- no more, and the plan is called off; so is it by me under 차폐 with a step left, as I send no step until it is over
-- and the server would turn each down (walk.rooted): a step that fails, known before it is sent (brain unit test). A
-- step waits for any bot of the plan on its tile to leave it, whatever step that bot has counted. A part that ends on
-- a warp ends one step before it, and my own
-- walk takes me through: walked as a step on this map, the walk went on after the warp and came back to its tile, by a
-- 비영사천문 that left the vanguard 123 steps away (online 180725, 18:10:21).
function M.follow(snap, facts)
    if facts.directed == nil or snap.world.x == nil then
        return nil
    end
    local plan = facts.directed(snap.self.name)
    if type(plan) ~= "table" or type(plan.steps) ~= "table" then
        return nil
    end
    local steps = plan.steps
    local done  = plan.done or 1
    local last  = #steps
    if plan.map ~= snap.world.map then
        cancel(snap, facts, plan, "map")
        return nil
    end
    if last > 1 and facts.warp ~= nil and facts.warp(plan.map, steps[last].x, steps[last].y) == true then
        last = last - 1
    end
    local moved = false
    while done < last and same(steps[done + 1], snap.world.x, snap.world.y) do
        done  = done + 1
        moved = true
    end
    if same(steps[done], snap.world.x, snap.world.y) == false then
        cancel(snap, facts, plan, "off")
        return nil
    end
    if moved then
        plan.done = done
        facts.direct(snap.self.name, plan)
    end
    local finished = done >= last
    if finished == false and combat.covered(snap) > 0 then
        cancel(snap, facts, plan, "rooted")
        return nil
    end
    local aside  = finished and last == #steps
    local fallen = {}
    for _, member in ipairs(party.members(snap)) do
        fallen[member.self.name] = member.self.ghost == true
    end
    for _, name in ipairs(plan.members or {}) do
        local other  = name ~= snap.self.name and facts.directed(name) or nil
        local seen   = type(other) == "table" and facts.ally(name) or nil
        local walked = type(other) == "table" and other.steps or {}
        local at     = type(other) == "table" and other.done or 1
        if type(other) == "table" and other.id == plan.id and at < #walked and fallen[name] == true then
            cancel(snap, facts, plan, "fallen")
            return nil
        end
        if seen ~= nil and seen.x ~= nil and other.id == plan.id and at < #walked and
            same(walked[at], seen.x, seen.y) == false and same(walked[at + 1], seen.x, seen.y) then
            at = at + 1
        end
        if seen ~= nil and seen.x ~= nil and other.id == plan.id and (aside or at < done) and at < #walked and
            same(walked[at], seen.x, seen.y) then
            local reason = string.format("%s for %s at %d,%d done=%d/%d mine=%d/%d aside=%s", tostring(plan.id), name,
                seen.x, seen.y, at, #walked, done, #steps, tostring(aside))
            if waits[snap.self.name] ~= reason then
                waits[snap.self.name] = reason
                log("debug", string.format("[brain:traffic] bot=%s waits %s", snap.self.name, reason))
            end
            return { kind = ACTION.HOLD }
        end
    end
    if finished then
        log("debug", string.format("[brain:traffic] bot=%s ends %s in %.0fms", snap.self.name, tostring(plan.id),
            snap.now - (plan.made or snap.now)))
        facts.direct(snap.self.name, nil)
        return nil
    end
    -- A step onto a tile a bot of the plan leaves at that same step waits until it has left: walked at once, a warrior
    -- reached 2,12 before its poet had stepped off it to 3,12, the step failed and the plan was dropped, and the crew
    -- stood in the one-tile corridor of 흑령굴 for five minutes (online 004028, 00:43:20).
    local target = steps[done + 1]
    for _, name in ipairs(plan.members or {}) do
        local other = name ~= snap.self.name and facts.directed(name) or nil
        local seen  = type(other) == "table" and other.id == plan.id and facts.ally(name) or nil
        if seen ~= nil and seen.x == target.x and seen.y == target.y then
            local reason = string.format("%s for %s to leave %d,%d mine=%d/%d", tostring(plan.id), name, target.x,
                target.y, done, #steps)
            if waits[snap.self.name] ~= reason then
                waits[snap.self.name] = reason
                log("debug", string.format("[brain:traffic] bot=%s waits %s", snap.self.name, reason))
            end
            return { kind = ACTION.HOLD }
        end
    end
    return { kind = ACTION.MOVE, dest = { map = snap.world.map, x = target.x, y = target.y, range = 0, traffic = plan.id } }
end

return M
