local combat   = require("brain.data.combat")
local battle   = require("brain.policies.battle")
local danger   = require("brain.policies.danger")
local dialog   = require("brain.policies.dialog")
local go       = require("brain.trees.go")
local party    = require("brain.policies.party")
local snapshot = require("brain.snapshot")
local query    = require("brain.query")
local trace    = require("brain.trace")
local traffic  = require("brain.policies.traffic")
local value    = require("brain.policies.value")

local M = {}

local function remember_block(brain, bot, event, destination, walls)
    local now   = snapshot.take(brain, bot).now
    local prior = brain:recall(bot, "blocked")
    local since = now
    if type(prior) == "table" and prior.map == event.map and prior.since ~= nil and
        (now - prior.at < combat.rerank or (walls and prior.walls)) then
        since = prior.since
    end
    local dest = {
        map = destination.map,
        maps = destination.maps,
        x = destination.x,
        y = destination.y,
        range = destination.range
    }
    local by   = event.detail == "CHARACTER" and event.x ~= nil and { x = event.x, y = event.y } or nil
    local goal = event.gx ~= nil and { map = event.map, x = event.gx, y = event.gy } or nil
    brain:remember(bot, "blocked",
        {
            detail = event.detail,
            at = now,
            since = since,
            map = event.map,
            walls = walls,
            dest = dest,
            by = by,
            goal =
                goal
        })
end

local function vaulted(brain, bot, destination, event)
    local x, y = destination.x, destination.y
    if x == nil then
        local route = query.bind(brain, bot, snapshot.take(brain, bot)).route(destination.maps or { destination.map })
        local exit  = route ~= nil and route.path ~= nil and route.path[1] or nil
        if exit == nil or exit.x == nil or exit.map ~= event.map then
            return false
        end
        x, y = exit.x, exit.y
    end
    return battle.vault_past(brain, bot, event, x, y)
end

local function patience(brain, bot, destination, detour, event)
    if event.detail == "MOB" then
        for _, mob in ipairs(brain:mobs(bot)) do
            if mob.oid == event.oid then
                return mob.speed or 0
            end
        end
        return 0
    end

    local step = brain:observe(bot).pace.step or combat.walk
    local base = brain:route(bot, destination, detour)
    local trial = { closed = { { map = event.map, x = event.gx, y = event.gy } } }
    for _, gate in ipairs(detour.closed) do
        table.insert(trial.closed, gate)
    end
    local alternative = brain:route(bot, destination, trial)
    if base == nil then
        return 0
    elseif alternative == nil then
        return base.cost * step
    else
        return math.max(0, alternative.cost - base.cost) * step
    end
end

-- A blocker I would not survive is waited out or walked around like any other occupant. Clearing took
-- whatever battle.choose returned, which is its best move even when no move survives: a level-5
-- commoner with 50 hp and no weapon swung at a deer (95 hp, 5-15 damage) that stood in its way and
-- had to walk to the shrine (job gather_offering, online 01:57).
local function blocker(brain, bot, event)
    local snap = snapshot.take(brain, bot)
    if event.detail ~= "MOB" or snap.self.ghost then
        return nil
    end
    local facts = query.bind(brain, bot, snap)
    for _, mob in ipairs(snap.world.mobs) do
        if mob.oid == event.oid and mob.hp ~= nil then
            local choice = battle.choose(snap, facts, mob)
            if choice ~= nil and choice.survives then
                return mob,
                    { maneuver = choice.maneuver, key = choice.key, opener = choice.opener, debuff = choice.debuff }
            end
        end
    end
    return nil
end

local function avoided(detour, event)
    for _, tile in ipairs(detour.avoid) do
        if tile.map == event.map and tile.x == event.x and tile.y == event.y then
            return true
        end
    end
    return false
end

local function passable(brain, bot, destination, detour, event)
    local trial = {
        closed = detour.closed,
        perilous = detour.perilous,
        shunned = detour.shunned,
        bounced = detour.bounced,
        avoid = { { map = event.map, x = event.x, y = event.y } }
    }
    if avoided(detour, event) then
        return false
    end
    for _, tile in ipairs(detour.avoid) do
        table.insert(trial.avoid, tile)
    end
    -- The way round an occupant is taken within the walk's leeway, as the walker takes it (decide): past that
    -- the occupant is cleared or waited for.
    local round = brain:route(bot, destination, trial)
    local bare  = round ~= nil and destination.leeway ~= nil and brain:route(bot, destination, detour) or nil
    return round ~= nil and (bare == nil or round.cost <= bare.cost + destination.leeway)
end

-- A character standing on the way to the warp my walk heads for is gone round by another warp to the same place when
-- one lies within the walk's leeway: held to the one warp, a warrior waited three minutes before 졸본흑해골굴 while the
-- other entrance tile beside it stood free (online 192906, 19:32:15-19:35:21). Only a walk to a map picks its warp by
-- route, and a warp is closed once: turned on a walk to the warp tile itself, the walk kept its tile and asked again
-- sixty times a second for six minutes (online 195236, 19:54:38-20:00).
local function rerouted(brain, bot, destination, detour, event)
    if destination.x ~= nil or event.gx == nil or brain:warp_at(event.map, event.gx, event.gy) ~= true then
        return false
    end
    for _, closed in ipairs(detour.closed) do
        if closed.map == event.map and closed.x == event.gx and closed.y == event.gy then
            return false
        end
    end
    local gate  = { map = event.map, x = event.gx, y = event.gy, by = event.oid }
    local trial = {
        closed = { gate },
        perilous = detour.perilous,
        shunned = detour.shunned,
        bounced = detour.bounced,
        avoid = detour.avoid
    }
    for _, closed in ipairs(detour.closed) do
        table.insert(trial.closed, closed)
    end
    local round = brain:route(bot, destination, trial)
    local bare  = round ~= nil and destination.leeway ~= nil and brain:route(bot, destination, detour) or nil
    if round == nil or (bare ~= nil and round.cost > bare.cost + destination.leeway) then
        return false
    end
    table.insert(detour.closed, gate)
    return true
end

-- A walk ends yielded, not failed, when what stopped it takes over: a fight with the blocker (ENGAGED) or a traffic
-- plan that moves every bot round the knot (UNTANGLED). Counted a failed walk, its retry wait was as long as the whole
-- walk and shut every field task: a warrior that walked 28s across 국내성 and was untangled at the door stood there 28s
-- with nothing to do while its crew waited beside it (online 20261115-132144, 13:24:09-13:24:37). A walk counted in
-- steps also yields to the decision taken where a jump set it down (JUMPED, journey).
function M.yielded(event)
    return event ~= nil and
        (event.type == "ENGAGED" or event.type == "UNTANGLED" or event.type == "JUMPED" or event.type == "OUTWAITED")
end

-- A walk a character stopped, with no plan underway to move it out of the way, found no way as one a wall stopped
-- (battle.unreached). Left unknown, the walk was chosen again at once: a 검황 on 1,17 of 부여비밀세작의집2, its 진선 on
-- 1,16, the only tile it had toward the 일본밀정 it walked at, set off 24 such walks in 38s, each stopped at the 진선 at
-- once (online 20261124-143159, 14:35:43-14:36:21).
function M.barred(brain, bot, event)
    if event.type ~= "CROWDED" and (event.type ~= "OCCUPIED" or event.detail ~= "CHARACTER") then
        return false
    end
    local snap = snapshot.take(brain, bot)
    return traffic.underway(snap, query.bind(brain, bot, snap)) == false
end

-- A warp closed for the character standing on it is waited for as any blocker is (patience), each for as long as the
-- walk through it takes: the walk goes on through it once that character steps off or leaves, and hands over to the
-- next decision when none does (OUTWAITED), so no decision waits on news that may never come. Failed instead, it left
-- the decision waiting for any change of sight, and a warrior whose crew had crossed into 흉노족5 ahead of it stood
-- outside alone for 37s while its five poets and its rogue waited for it among the 흉노 at the entrance (online
-- 20261122-141701, 14:18:54-14:19:31).
local function outwait(brain, bot, destination, detour)
    local waited = nil
    for index, gate in ipairs(detour.closed) do
        if gate.by ~= nil then
            local trial = {
                closed = {},
                perilous = detour.perilous,
                shunned = detour.shunned,
                bounced = detour.bounced,
                avoid = detour.avoid
            }
            for other, closed in ipairs(detour.closed) do
                if other ~= index then
                    table.insert(trial.closed, closed)
                end
            end
            local route = brain:route(bot, destination, trial)
            local wait  = route ~= nil and route.cost * (brain:observe(bot).pace.step or combat.walk) or 0
            if wait > 0 and brain:watch(bot, gate.by, wait) then
                table.remove(detour.closed, index)
                return true
            end
            waited = false
        end
    end
    return waited
end

function M.landing_ends(destination)
    return destination.steps ~= nil
end

local function expect(brain, bot, destination, detour)
    local step = brain:observe(bot).pace.step
    if step == nil then
        return
    end

    brain:expect(bot, step)
end

-- A tile or gate a mob stood on is given up only while that mob still stands there. Kept for the whole walk,
-- the tiles of rabbits and squirrels that had long wandered off closed all five exits of 고구려왕초보사냥1
-- (danger hit_on_way and recover guarded, online).
local function vacated(brain, bot, detour)
    local standing = {}
    for _, mob in ipairs(brain:mobs(bot)) do
        standing[mob.oid] = mob
    end
    for _, field in ipairs({ "avoid", "closed" }) do
        local kept = {}
        for _, tile in ipairs(detour[field]) do
            local mob = tile.oid ~= nil and standing[tile.oid] or nil
            if tile.oid == nil or (mob ~= nil and mob.x == tile.x and mob.y == tile.y) then
                table.insert(kept, tile)
            end
        end
        detour[field] = kept
    end
end

local function journey(brain, bot, destination, detour, since)
    while brain:active(bot) do
        vacated(brain, bot, detour)
        local snap = snapshot.take(brain, bot)
        go.choose(snap, query.bind(brain, bot, snap), destination, detour)
        local jump = detour.leap ~= nil and detour.jumps[detour.leap] or nil
        if jump ~= nil and jump.fuel ~= nil and dialog.consume(bot, jump.fuel) == false then
            detour.spent[jump.spell] = true
            go.choose(snap, query.bind(brain, bot, snap), destination, detour)
        end
        destination.pace = combat.walk
        local event = brain:walk(bot, destination, detour)
        local final = destination.x == event.x and destination.y == event.y
        if event.type == "ARRIVED" then
            return true, event
        elseif event.type == "HOPPED" then
            detour.spent = {}
        elseif event.type == "LEAP_FAILED" then
            detour.spent[event.detail] = true
        elseif event.type == "JUMPED" then
            log("debug", string.format("[brain:travel] bot=%s jumped by %s to map=%d %d,%d", bot:name(), event.detail,
                event.map, event.x, event.y))
            -- A walk counted in steps counts them from where it set off, and a jump sets me down elsewhere, so the
            -- walk ends where it landed and is decided again from there. Walked on, a mage that jumped from the far
            -- corner of 632 to its west side had the 40 steps of the corner left for a 12-step walk, stepped onto the
            -- door of 천상계제이계 at (11,29) it meant to stop four short of, went in alone, jumped back out and did so
            -- 141 times in ten minutes; a warrior leader did the same at the door of 고균도절벽 on 1596 every 50s
            -- (online 20261118-050809).
            if M.landing_ends(destination) then
                return false, event
            end
        elseif event.type == "OCCUPIED" and vaulted(brain, bot, destination, event) then
            detour.avoid = {}
        elseif event.type == "OCCUPIED" and passable(brain, bot, destination, detour, event) then
            table.insert(detour.avoid,
                { map = event.map, x = event.x, y = event.y, oid = event.detail == "MOB" and event.oid or nil })
            -- A step of a plan is walked as planned or fails, and the failure drops the plan: a mob on it is waited for as
            -- any occupant, not cleared. Cleared as on any walk, a poet swung 735 times in seven minutes at a skeleton on
            -- the tile its part stepped to, each blow handed over to the fight, the plan was never dropped and the poet
            -- healed only between its tries (online 20261122-153924, 15:43:50-15:51:00).
        elseif event.type == "OCCUPIED" and destination.traffic == nil and blocker(brain, bot, event) ~= nil then
            local mob, action = blocker(brain, bot, event)
            remember_block(brain, bot, event, destination)
            log("debug", string.format("[brain:travel] bot=%s clears %s %d at map=%d %d,%d", bot:name(), mob.name,
                event.oid, event.map, event.x, event.y))
            local fought = battle.step(brain, bot, event.oid, action)
            if fought.type ~= "KILLED" then
                log("debug", string.format("[brain:travel] bot=%s clearing ended %s", bot:name(), fought.type))
                return false, { type = "ENGAGED", map = event.map, x = event.x, y = event.y, oid = event.oid }
            end
        elseif event.type == "OCCUPIED" and event.detail == "CHARACTER" and
            rerouted(brain, bot, destination, detour, event) then
            log("debug", string.format("[brain:travel] bot=%s turns from warp %d,%d at map=%d", bot:name(), event.gx,
                event.gy, event.map))
        elseif event.type == "OCCUPIED" and event.detail == "CHARACTER" and destination.traffic == nil and
            traffic.untangle(brain, bot, snapshot.take(brain, bot), query.bind(brain, bot, snapshot.take(brain, bot)),
                destination, event, since) then
            return false, { type = "UNTANGLED", map = event.map, x = event.x, y = event.y }
        elseif event.type == "OCCUPIED" then
            local wait = patience(brain, bot, destination, detour, event)
            remember_block(brain, bot, event, destination)
            log("debug", string.format("[brain:travel] bot=%s blocked by %s %d at map=%d %d,%d wait=%dms", bot:name(),
                event.detail, event.oid, event.map, event.x, event.y, wait))
            local target   = event.x == event.gx and event.y == event.gy
            local moved    = wait > 0 and brain:watch(bot, event.oid, wait)
            local oid      = event.detail == "MOB" and event.oid or nil
            detour.blocker = event.detail == "CHARACTER" and { x = event.x, y = event.y } or detour.blocker
            if moved == false and ((target and final) or (target == false and avoided(detour, event))) then
                return false, event
            elseif moved == false and target then
                detour.crowded = detour.crowded or event.detail == "CHARACTER"
                table.insert(detour.closed, { map = event.map, x = event.x, y = event.y, oid = oid })
            elseif moved == false then
                table.insert(detour.avoid, { map = event.map, x = event.x, y = event.y, oid = oid })
            end
        elseif event.type == "THREATENED" then
            -- A mob I cannot beat stands beside the only way left. The way opens when it moves, so the walk waits
            -- for that instead of closing the exit for good, which kept a bot on 고구려왕초보사냥1 until it ran out
            -- of time (danger hit_on_way, online).
            local wait = patience(brain, bot, destination, detour, event)
            log("debug", string.format("[brain:travel] bot=%s kept off by %d at map=%d %d,%d wait=%dms", bot:name(),
                event.oid, event.map, event.x, event.y, wait))
            if wait <= 0 or brain:watch(bot, event.oid, wait) == false then
                -- A mob that did not move is passed when its blows on the way cost less than staying, and
                -- otherwise the walk is held so the crew comes for me: retried as it was, a poet kept off by a
                -- skeleton that never moved waited 80s while its warrior fought out of its sight (online
                -- group, 16:54).
                local snap = snapshot.take(brain, bot)
                local mob  = nil
                for _, seen in ipairs(snap.world.mobs) do
                    if seen.oid == event.oid then
                        mob = seen
                    end
                end
                if battle.braves(snap, query.bind(brain, bot, snap), mob, event.count or 0) then
                    table.insert(detour.braved, event.oid)
                    log("debug", string.format("[brain:travel] bot=%s braves %d beside %d steps at map=%d %d,%d",
                        bot:name(), event.oid, event.count or 0, event.map, event.x, event.y))
                else
                    remember_block(brain, bot, { map = event.map, detail = "THREAT" }, destination)
                    return false, event
                end
            end
        elseif event.type == "BOUNCED" and detour.bounced[event.dest] == nil then
            log("debug", string.format("[brain:travel] bot=%s bounced off map=%d at map=%d %d,%d", bot:name(),
                event.dest, event.map, event.x, event.y))
            detour.bounced[event.dest] = true
            table.insert(detour.shunned, event.dest)
        elseif event.type == "DENIED" or (event.type == "BLOCKED" and final == false) then
            table.insert(detour.closed, { map = event.map, x = event.x, y = event.y })
        elseif event.type == "NO_ROUTE" and #detour.closed > 0 and outwait(brain, bot, destination, detour) == true then
            log("debug", string.format("[brain:travel] bot=%s reopens a warp at map=%d %d,%d", bot:name(), event.map,
                event.x, event.y))
        elseif event.type == "NO_ROUTE" and #detour.closed > 0 then
            -- A walk the server keeps turning back is a block like any other: remembered only for occupants and
            -- walls, a bot whose every step was corrected never looked stuck, and its crew crossed without it
            -- (the online form of offline profile pair rooted healer seed 2, 273.9s).
            log("debug", string.format("[brain:travel] bot=%s blocked off at map=%d %d,%d", bot:name(), event.map,
                event.x, event.y))
            local blocker = detour.blocker or {}
            local held    = false
            for _, gate in ipairs(detour.closed) do
                held = held or gate.by ~= nil
            end
            remember_block(brain, bot,
                { map = event.map, detail = detour.crowded and "CHARACTER" or event.detail, x = blocker.x, y = blocker.y },
                destination)
            return false, {
                type = held and "OUTWAITED" or detour.crowded and "CROWDED" or "BLOCKED",
                map = event.map,
                x = event.x,
                y = event.y
            }
        else
            log("debug", string.format("[brain:travel] bot=%s stopped %s by %s at map=%d %d,%d", bot:name(), event.type,
                tostring(event.detail), event.map, event.x, event.y))
            if event.type == "NO_ROUTE" then
                remember_block(brain, bot, event, destination, true)
            elseif event.type == "BLOCKED" then
                remember_block(brain, bot, event, destination)
            end
            return false, event
        end
    end
    return false, nil
end

function M.go(brain, bot, destination)
    local snap  = snapshot.take(brain, bot)
    local facts = query.bind(brain, bot, snap)
    local risky = destination.risky
    if risky == nil then
        local choice = value.trip(snap, facts, destination, value.baseline(snap, facts))
        risky = choice ~= nil and choice.risky
        log("debug", string.format("[brain:travel] bot=%s route at map=%d %d,%d: %s", bot:name(), snap.world.map,
            snap.world.x, snap.world.y, choice == nil and "none" or string.format("risky=%s time=%.1f risk=%.1f",
                tostring(choice.risky), choice.time, choice.risk)))
    end
    -- A step to a place among the mobs (spacing.place) has its blows on the way and where it ends weighed already, so
    -- the walker is warned of no mob for it: warned of the 흉노 the ground was chosen for, it kept a 검황 among three of
    -- them off every tile it stepped for, 21s on end, and the 검황 struck twice meanwhile (online 20261120-193958,
    -- 19:42:07-19:42:28). A walk that names the mobs it keeps off is warned of those (together.off_landing).
    local detour = {
        closed = {},
        avoid = {},
        threats = destination.placed and {} or destination.threats or danger.threats(snap, facts),
        braved = {},
        perilous = destination.perilous or (risky and {} or party.perilous(snap, facts)),
        shunned = destination.shunned or (risky and {} or danger.shunned(snap, facts)),
        bounced = {}
    }
    expect(brain, bot, destination, detour)
    local arrived, event = journey(brain, bot, destination, detour, snap.now)
    brain:expect(bot, 0)
    if arrived == false then
        trace.walk(brain, bot, destination, detour, event)
    end
    return arrived, event
end

return M
