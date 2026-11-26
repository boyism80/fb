local data     = require("brain.data.combat")
local battle   = require("brain.policies.battle")
local combat   = require("brain.policies.combat")
local escort   = require("brain.policies.escort")
local party    = require("brain.policies.party")
local recovery = require("brain.policies.recovery")
local value    = require("brain.policies.value")
local rest     = require("brain.tasks.rest")

local WORKING = { care = true, weigh = true, rescue = true, strike = true, cure = true, cure_first = true }
local TRIPS   = { OUTFIT = true, LEARN = true, SELL = true }

local function counted(state, active)
    state.count = active and (state.count or 0) + 1 or 0
    return state.count
end

local function members(c)
    c.memo.members = c.memo.members or party.members(c.snap)
    return c.memo.members
end

local function rooted(c)
    if c.memo.rooted == nil then
        local found = false
        for _, other in ipairs(c.actor.session.actors) do
            local window = other.rooted
            found        = found or (window ~= nil and c.now >= window.from and c.now < window.to)
        end
        c.memo.rooted = found
    end
    return c.memo.rooted
end

local function hunting(c)
    if c.memo.hunting == nil then
        local plan  = #members(c) > 0 and party.plan(c.snap, c.bound) or nil
        local found = false
        for _, floor in ipairs(plan ~= nil and plan.floors or {}) do
            found = found or floor.map == c.snap.world.map
        end
        c.memo.hunting = found
    end
    return c.memo.hunting
end

local function wound(c)
    if c.memo.wound == nil then
        local me      = c.me
        local deficit = me.max_hp - me.hp
        local mending = deficit > 0 and recovery.mending(c.snap, deficit) or nil
        c.memo.wound  = { mending = mending, low = mending ~= nil and me.hp < me.max_hp / 2 and rest.low(c.snap, c.bound) }
    end
    return c.memo.wound
end

local function fled(c, state)
    if c.task == "ESCAPE" and state.from ~= c.snap.world.map then
        state.from = c.snap.world.map
        return true
    elseif c.task ~= "ESCAPE" then
        state.from = nil
    end
    return false
end

local function alive(when)
    return function(c, state, hook)
        if c.me.ghost then
            return false
        end
        return when(c, state, hook)
    end
end

return {
    {
        name = "nothing",
        seconds = 60,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            if c.task == nil or c.task == "NOTHING" then
                state.since = state.since or c.now
                return c.now - state.since >= hook.seconds * 1000
            end
            state.since = nil
            return false
        end),
    },
    {
        name = "idle",
        seconds = 60,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local crew = {}
            for _, member in ipairs(members(c)) do
                local world = member.world or {}
                table.insert(crew, tostring(world.map) .. ":" .. tostring(world.x) .. ":" .. tostring(world.y))
            end
            local stats = c.actor.me.stats
            local here  = table.concat({ c.snap.world.map, c.snap.world.x, c.snap.world.y, c.me.hp, c.me.mp or 0,
                stats.kills or 0, stats.exp or 0, table.concat(crew, ",") }, "|")
            if state.here ~= here or rooted(c) then
                state.here, state.since = here, c.now
                return false
            end
            return c.now - state.since >= hook.seconds * 1000
        end),
    },
    {
        name = "waiting",
        from = 300,
        share = 0.4,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local others = {}
            local quiet  = true
            for _, member in ipairs(members(c)) do
                local world = member.world or {}
                table.insert(others, tostring(world.map) .. "," .. tostring(world.x) .. "," .. tostring(world.y))
                quiet = quiet and (member.task == "FIELD" or member.task == "NOTHING" or member.task == nil)
            end
            local spots  = table.concat(others, "/")
            local still  = state.others == spots
            state.others = spots
            if c.kind == ACTION.HOLD and rooted(c) == false and still and quiet then
                local node = (tostring(c.path or ""):match("([^>]+)$")) or ""
                if WORKING[node] ~= true then
                    state.held       = state.held or {}
                    state.held[node] = (state.held[node] or 0) + c.dt
                    if c.now >= hook.from * 1000 and state.held[node] >= hook.share * c.now then
                        return true, node
                    end
                end
            end
            return false
        end),
    },
    {
        name = "split",
        seconds = 45,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local going = {}
            local dest  = c.kind == ACTION.MOVE and c.decision.dest or nil
            for _, map in ipairs(dest ~= nil and (dest.maps or { dest.map }) or {}) do
                going[map] = true
            end
            local apart = false
            for _, member in ipairs(hunting(c) and members(c) or {}) do
                local coming = member.task == "FIELD" and
                    require("brain.policies.ground").floor_at(member.world.map) == nil
                for _, map in ipairs(member.heading or {}) do
                    coming = coming or map == c.snap.world.map
                end
                apart = apart or (member.self.ghost == false and member.world.map ~= c.snap.world.map and
                    coming == false and going[member.world.map] == nil)
            end
            if apart then
                state.since = state.since or c.now
                return c.now - state.since >= hook.seconds * 1000
            end
            state.since = nil
            return false
        end),
    },
    {
        name = "spread",
        seconds = 45,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local here  = c.snap.world
            local apart = false
            for _, member in ipairs(hunting(c) and members(c) or {}) do
                local world = member.world
                apart = apart or (member.self.ghost == false and member.pinned ~= true and world.map == here.map and
                    world.x ~= nil and
                    (math.abs(world.x - here.x) > data.sight.x or math.abs(world.y - here.y) > data.sight.y))
            end
            if apart then
                state.since = state.since or c.now
                return c.now - state.since >= hook.seconds * 1000
            end
            state.since = nil
            return false
        end),
    },
    {
        name = "walk_low_hp",
        count = 3,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local mended = state.hp ~= nil and c.me.hp > state.hp
            state.hp     = c.me.hp
            local crew   = escort.present(c.snap, c.bound)
            local tended = crew ~= nil and crew.heal > 0 and mended
            return counted(state, wound(c).low and tended == false and c.task == "FIELD" and c.kind == ACTION.MOVE) >=
                hook.count
        end),
    },
    {
        name = "attack_low_hp",
        count = 3,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local decision  = c.decision
            local spells    = require("brain.data.spells").spells
            local burst     = battle.burst(c.snap)
            local attacking = decision ~= nil and c.kind == ACTION.ATTACK and c.key ~= "CHARGE" and c.key ~= nil and
                burst > 0 and c.me.hp <= 2 * burst and wound(c).mending ~= nil and
                (decision.choice == nil or decision.choice.kind ~= "HEAL") and c.task == "DEFEND" and
                (decision.hp == nil or decision.hp <= 0)
            return counted(state, attacking and spells[c.key] ~= nil and spells[c.key].role ~= "HEAL") >= hook.count
        end),
    },
    {
        name = "escape_stuck",
        count = 5,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local spot  = c.snap.world.x .. "," .. c.snap.world.y
            local stuck = counted(state, c.task == "ESCAPE" and state.at == spot) >= hook.count
            state.at    = c.task == "ESCAPE" and spot or nil
            return stuck
        end),
    },
    {
        name = "no_kills",
        from = 300,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            if c.task == "SUPPLY" or TRIPS[c.task] or string.find(tostring(c.path or ""), "errand", 1, true) ~= nil then
                state.away = (state.away or 0) + c.dt
            end
            if c.now - (state.away or 0) < hook.from * 1000 then
                return false
            end
            local kills = 0
            for _, other in ipairs(c.actor.session.actors) do
                kills = kills + (other.me.stats.kills or 0)
            end
            return kills == 0
        end),
    },
    {
        name = "frail",
        from = 120,
        ratio = 0.25,
        share = 0.5,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local burst = battle.burst(c.snap)
            if c.me.hp < c.me.max_hp * hook.ratio and burst > 0 and c.me.hp <= 2 * burst then
                state.frail = (state.frail or 0) + c.dt
            end
            return c.now >= hook.from * 1000 and (state.frail or 0) >= hook.share * c.now
        end),
    },
    {
        name = "swing_with_spell",
        count = 5,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local snap, me = c.snap, c.me
            local least    = recovery.least(snap)
            local spare    = least ~= nil and (me.mp or 0) >= least
            local cloak    = false
            for _, learned in ipairs(snap.spells or {}) do
                cloak = cloak or learned.name == "투명"
            end
            local near   = 0
            local target = nil
            for _, mob in ipairs(snap.world.mobs or {}) do
                if mob.x ~= nil and math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1 then
                    near = near + 1
                end
                if c.decision ~= nil and mob.oid == c.decision.oid then
                    target = mob
                end
            end
            local neutral = {}
            local spell   = 0
            for _, choice in ipairs(combat.options(snap, neutral).offense) do
                spell = math.max(spell, choice.damage)
            end
            local fueled = target ~= nil and value.fuel(snap, c.bound, snap, members(c), target) > 0
            local melee  = me.class == "WARRIOR" or (me.class == "ROGUE" and cloak == false) or
                combat.strike(snap, c.bound, neutral) >= spell or fueled
            return counted(state, c.key == "SWING" and me.cloaked ~= true and near > 0 and melee == false and
                (spare or cloak)) >= hook.count
        end),
    },
    {
        name = "dry_with_doses",
        seconds = 30,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local snap, me = c.snap, c.me
            local hurt     = wound(c)
            local least    = recovery.least(snap)
            local thirsty  = (me.class ~= "WARRIOR" and value.mana(snap, c.bound) > 0) or
                (hurt.low and hurt.mending.hp > battle.burst(snap))
            if thirsty and least ~= nil and (me.mp or 0) < least and #recovery.doses(snap, "mp") > 0 then
                state.since = state.since or c.now
                return c.now - state.since >= hook.seconds * 1000
            end
            state.since = nil
            return false
        end),
    },
    {
        name = "errand_in_group",
        once = true,
        fails = true,
        when = alive(function(c)
            return #members(c) > 0 and c.snap.record.memory.servicing == nil and TRIPS[c.task] == true and
                (c.kind == ACTION.MOVE or c.kind == ACTION.HOLD)
        end),
    },
    {
        name = "supply_early",
        seconds = 60,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local stocked = 0
            for _, item in ipairs(c.snap.bag.items or {}) do
                stocked = stocked + (item.count or 0)
            end
            state.stocked = state.stocked or stocked
            return c.snap.record.memory.untaught ~= nil and c.task == "SUPPLY" and c.kind == ACTION.MOVE and
                c.now < hook.seconds * 1000 and stocked >= state.stocked
        end),
    },
    {
        name = "unready_flight",
        once = true,
        fails = true,
        when = alive(function(c, state)
            if fled(c, state) == false then
                return false
            end
            local roster = require("brain.policies.ground").roster_of(c.snap.world.map)
            local entry  = c.snap.record.memory.entry
            return roster ~= nil and type(entry) == "table" and entry.roster == roster and entry.ready == false and
                entry.at > 0
        end),
    },
    {
        name = "repeat_flight",
        once = true,
        fails = true,
        when = alive(function(c, state)
            if fled(c, state) == false then
                return false
            end
            local roster = require("brain.policies.ground").roster_of(c.snap.world.map)
            local struck = roster ~= nil and (c.snap.record.memory.fled or {})["r:" .. roster] or nil
            return type(struck) == "table" and struck.power == require("brain.policies.danger").power(c.snap) and
                (struck.strikes or 0) > 1
        end),
    },
    {
        name = "ground_flip",
        window = 300,
        count = 3,
        once = true,
        fails = true,
        when = alive(function(c, state, hook)
            local memory = c.snap.record.memory
            local plan   = memory.commit or memory.solo
            if plan == nil or plan == state.plan then
                return false
            end
            state.flips = state.flips or {}
            if state.plan ~= nil then
                table.insert(state.flips, c.now)
            end
            state.plan = plan
            while state.flips[1] ~= nil and c.now - state.flips[1] > hook.window * 1000 do
                table.remove(state.flips, 1)
            end
            return #state.flips >= hook.count
        end),
    },
    {
        name = "stall",
        once = true,
        fails = true,
        when = function(c, _, hook)
            local actor = c.actor
            if actor.active == nil then
                return false
            end
            local parts = {}
            for _, other in ipairs(actor.session.actors) do
                table.insert(parts, table.concat(
                    { other.active.map.id, other.me.x, other.me.y, other.me.hp, other.me.mp,
                        other.me.stats.kills or 0, other.me.exp or 0 }, "|"))
            end
            local here = table.concat(parts, "/")
            local seen = c.shared
            if seen.key ~= here then
                seen.key, seen.at = here, c.now
                return false
            end
            return c.now - seen.at >= (hook.seconds ~= nil and hook.seconds * 1000 or actor.options.stall)
        end,
    },
    {
        name = "bounce",
        count = 3,
        window = 60,
        once = true,
        fails = true,
        when = function(c, state, hook)
            local actor = c.actor
            if actor.active == nil then
                return false
            end
            local decision = c.decision
            local errand   = decision ~= nil and (party.errands[decision.task] == true or decision.task == "ESCAPE")
            local map      = actor.active.map.id
            local hop      = state.hop
            local last     = state.spot
            local bounced  = false
            if hop == nil or hop.map ~= map then
                if hop ~= nil and hop.from == map and c.now - hop.at < actor.options.bounce and errand == false and
                    hop.errand == false and math.abs(actor.me.x - hop.x) <= data.sight.x and
                    math.abs(actor.me.y - hop.y) <= data.sight.y then
                    state.bounces = state.bounces or {}
                    table.insert(state.bounces, c.now)
                    while c.now - state.bounces[1] > hook.window * 1000 do
                        table.remove(state.bounces, 1)
                    end
                    bounced = #state.bounces >= hook.count
                end
                state.hop = {
                    map = map,
                    from = hop ~= nil and hop.map or nil,
                    at = c.now,
                    errand = errand,
                    x = last ~= nil and last.x or actor.me.x,
                    y = last ~= nil and last.y or actor.me.y
                }
            end
            state.spot = { x = actor.me.x, y = actor.me.y }
            return bounced
        end,
    },
    {
        name = "died",
        on = "death",
        once = true,
        fails = true,
        when = function()
            return true
        end,
    },
    {
        name = "cache_divergence",
        on = "audit",
        once = true,
        fails = true,
        when = function()
            return true
        end,
    },
}
