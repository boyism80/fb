local combat   = require("crew.data.combat")
local magic    = require("crew.data.spells")
local hunting  = require("crew.data.hunting")
local supplies = require("crew.data.items")
local ail      = require("crew.ail")
local danger   = require("crew.danger")
local field    = require("crew.field")
local tactics  = require("crew.tactics")
local state    = require("crew.state")

local M = {}

local abs   = math.abs
local SPANS = setmetatable({}, { __mode = "k" })

function M.affords(crew, me, order, cost, face)
    if tactics.stands(crew, me, order, me.hp - cost, face, tactics.relief(crew, me), { dire = true }) then
        return true
    elseif me.corpse ~= nil then
        local window = crew.pace * crew.horizon
        local pace   = (me.swing or 0) / crew.swing
        local strike = order.strike
        local paid   = math.min(window, (tactics.lasts(crew, me, order, me.hp - cost, face or me.facing, tactics.relief(crew, me))))
        local kept   = math.min(window, (tactics.lasts(crew, me, order, me.hp, face or me.facing, tactics.relief(crew, me))))
        local now    = crew.now
        local first  = now + crew.beat
        for index, flow in ipairs(tactics.relief(crew, me)) do
            first = index == 1 and flow.at or math.min(first, flow.at)
        end
        local hit = (order.blow or 0) * (1 + combat.critical.chance * (combat.critical.factor - 1))
        return danger.blows(danger.view(crew, me.name), me.x, me.y, now, first + crew.margin) * hit < me.hp - cost and
            cost * (strike ~= nil and strike.rate or 1) + pace * paid > pace * kept
    elseif (order.cure or 0) <= 0 then
        return false
    end
    local now  = crew.now
    local view = danger.view(crew, me.name)
    if danger.at(view, me.x, me.y) < now + crew.pace + crew.margin or tactics.outlasts(crew, me, me.hp - cost) == false then
        return false
    end
    for step = 1, #field.DX do
        local x, y, key = field.walk(crew.field, me.x, me.y, step)
        if x ~= nil and crew.taken[key] == nil and danger.holds(crew, view, me, x, y, now + crew.pace) then
            return true
        end
    end
    local leap = me.leap
    if leap ~= nil and leap.x == me.x and leap.y == me.y then
        local x, y = M.landing(crew, me, { x = me.x + field.DX[leap.face], y = me.y + field.DY[leap.face] }, leap.face)
        if x == nil then
            return false
        end
        local arrive = now + crew.beat
        local worst  = (order.blow or 0) * combat.behind * combat.critical.factor
        return danger.blows(view, x, y, arrive, arrive + crew.beat + crew.margin) * worst < me.hp - cost
    end
    return false
end

function M.brink(crew, me, by)
    local level = me.max_hp
    for name, plan in pairs(crew.orders) do
        local healer = crew.members[name]
        if healer ~= nil and healer ~= me and plan.lead == me.name and state.present(healer) and field.sees(crew.field, healer.x, healer.y, me.x, me.y) then
            if plan.burst ~= nil and (healer.ready[plan.burst.spell] or 0) <= by then
                level = math.min(level, me.max_hp - tactics.amount(magic.spells[plan.burst.spell].hp, healer))
            end
            if plan.wave ~= nil and (healer.ready[plan.wave.spell] or 0) <= by then
                local mates, body = tactics.flock(crew, healer)
                for index, mate in ipairs(mates) do
                    level = mate == me and math.min(level, me.max_hp - magic.spells[plan.wave.spell].share(body, index)) or level
                end
            end
        end
    end
    return level
end

function M.rest(crew, me, order, strike, flows)
    local window     = crew.pace * crew.horizon
    local heal, dose = 0, 0
    for _, flow in ipairs(flows) do
        local plan = crew.orders[flow.by]
        heal       = heal + (flow.at <= crew.now + window and flow.hp / flow.every or 0)
        dose       = math.max(dose, plan ~= nil and plan.steady ~= nil and plan.steady.hp or flow.hp)
    end
    local room = math.min(me.max_hp - 2 * dose, M.brink(crew, me, crew.now + window))
    if heal == 0 or me.hp > room then
        return 0, me.hp
    end
    local beats = math.min(window // crew.beat, math.max(1, math.ceil((room - me.hp) / (heal * crew.beat))))
    return beats, math.min(me.max_hp, me.hp + heal * beats * crew.beat)
end

function M.closes(crew, me, strike)
    for _, mob in pairs(crew.mobs) do
        if math.abs(mob.x - me.x) + math.abs(mob.y - me.y) == 1 and tactics.struck(crew, me, strike, mob) >= mob.hp then
            return true
        end
    end
    return false
end

local function opening(crew, me, order)
    local strike, now = order.strike, crew.now
    if strike == nil or order.bereft == true or (me.vow ~= nil and next(me.vow.spells) ~= nil) or (me.mp < strike.mp and order.drink == nil and order.charge == nil) then
        return nil
    end
    local window          = crew.pace * crew.horizon
    local at, flows, heal = math.max(now, me.ready[strike.spell] or 0, me.casting or 0), tactics.relief(crew, me), 0
    for _, flow in ipairs(flows) do
        heal = heal + flow.hp / flow.every
    end
    if heal == 0 and order.steady ~= nil and me.mp >= order.steady.mp then
        heal = order.steady.hp / crew.beat
    end
    if me.mp < strike.mp then
        at = at + crew.beat
    end
    local hp = me.hp
    if M.affords(crew, me, order, math.floor(hp * strike.cost)) == false then
        local function body(beats)
            return math.min(me.max_hp, me.hp + heal * beats * crew.beat)
        end
        local function ripe(beats)
            local level = body(beats)
            return tactics.stands(crew, me, order, level - math.floor(level * strike.cost), nil, flows, { dire = true })
        end
        local low, high = 0, window // crew.beat
        if heal == 0 or ripe(high) == false then
            return nil
        end
        while high - low > 1 do
            local middle = (low + high) // 2
            if ripe(middle) then
                high = middle
            else
                low = middle
            end
        end
        at, hp = math.max(at, now + high * crew.beat), body(high)
    end
    if M.closes(crew, me, strike) == false then
        local beats, level = M.rest(crew, me, order, strike, flows)
        if beats > 0 then
            at, hp = math.max(at, now + beats * crew.beat), math.max(hp, level)
        end
    end
    local every = heal > 0 and math.min(window, math.max(crew.beat, hp * strike.cost / heal)) or window
    local spare = strike.cost <= 0 and 0 or heal > 0 and math.min(window, (me.max_hp - hp) / heal) or window
    return at, every, tactics.power(crew, setmetatable({ hp = hp }, { __index = me }), strike.damage), spare
end

function M.sustain(crew, me, order)
    if order.charge ~= nil then
        return 1
    end
    local beats       = crew.pace * crew.horizon / crew.beat
    local sip         = order.drink ~= nil and ((me.stock or {})[order.drink] or 0) > 0 and supplies[order.drink].mp or 0
    local best, share = 0, 1
    for _, nuke in ipairs(order.casts) do
        local cost = tactics.amount(nuke.mp, me)
        local gain = cost > 0 and tactics.amount(nuke.damage, me) / cost or 0
        if gain > best then
            best, share = gain, math.min(1, (me.mp / beats + sip) / (cost + sip))
        end
    end
    return share
end

function M.stroke(crew, me, order, power)
    return power > 0 and (me.swing or 0) * (order.cloak ~= nil and order.cloak.rate or 1) / power or crew.swing
end

function M.strokes(crew, me, order, power, near, apart)
    local now, found = crew.now, {}
    local function add(kind, at, every, worth, spare)
        found[#found + 1] = worth > 0 and { kind = kind, at = math.max(0, at - now), every = every, worth = worth, spare = spare or 0 } or nil
    end
    if near then
        add(1, me.swung or 0, crew.swing, M.stroke(crew, me, order, power))
        if power > 0 then
            local at, every, damage, spare = opening(crew, me, order)
            if at ~= nil then
                add(2, at, every, damage / power, spare)
            end
            add(2, me.casting or 0, crew.beat, crew.bents[me.name].touch * crew.beat / power)
        end
    end
    add(3, me.casting or 0, crew.beat, apart * crew.beat)
    return found
end

function M.fatal(crew, me, order, prey)
    return tactics.harm(crew, prey, tactics.power(crew, me, order.doom.damage, prey), order.doom.spell)
end

function M.doom(crew, me, order, prey)
    local doom = order.doom
    if doom == nil or order.bereft == true or order.cure <= 0 or (me.ready[doom.spell] or 0) > crew.now or me.mp < doom.mp or
        prey.hp <= me.hp or prey.hp > M.fatal(crew, me, order, prey) then
        return false
    end
    local go = M.affords(crew, me, order, doom.spend(me))
    pcall(function()
        local near = {}
        for _, mob in pairs(crew.mobs) do
            local gap = abs(mob.x - me.x) + abs(mob.y - me.y)
            if gap <= 3 then
                near[#near + 1] = string.format("%s@%.0f,%.0f/g%.0f/due%.0f/p%.0f/aim=%s", tostring(mob.oid), mob.x, mob.y, gap, mob.acted + mob.period - crew.now, mob.period,
                    tostring(mob.aims))
            end
        end
        log("debug",
            string.format("[crew:doom] bot=%s at=%.0f,%.0f hp=%.0f prey=%s/%.0f blow=%.0f go=%s near=%s", me.name, me.x, me.y, me.hp, tostring(prey.oid), prey.hp, order.blow,
                tostring(go), table.concat(near, " ")))
    end)
    return go
end

function M.swelled(crew, me)
    for _, name in ipairs(crew.roster) do
        local healer, aura = crew.members[name], crew.orders[name].aura
        if aura ~= nil and state.present(healer) and (healer.buffs[aura.spell] or 0) > crew.now and
            abs(healer.x - me.x) <= aura.reach.x and abs(healer.y - me.y) <= aura.reach.y then
            return true
        end
    end
    return false
end

function M.warden(crew, boon, ward)
    local wardens = {}
    for _, name in ipairs(crew.roster) do
        local healer = crew.members[name]
        if crew.orders[name].boons ~= nil and state.present(healer) and healer.spells[boon.spell] ~= nil then
            wardens[#wardens + 1] = name
        end
    end
    local rank = 1
    for name, member in pairs(crew.members) do
        if state.present(member) and name < ward then
            rank = rank + 1
        end
    end
    return wardens[(rank - 1) % math.max(#wardens, 1) + 1]
end

function M.renews(crew, me, boon, ward)
    local now, window = crew.now, crew.pace * crew.horizon
    local member      = crew.members[ward]
    local plan        = crew.orders[ward] or {}
    local steady      = (crew.orders[me.name] or {}).steady
    local shielded    = setmetatable({ buffs = setmetatable({ [boon.spell] = math.huge }, { __index = member.buffs }) }, { __index = member })
    local eased       = tactics.bear(crew, shielded, crew.brunt or 0)
    local blows       = danger.blows(danger.view(crew, ward), member.x, member.y, now + crew.beat, now + window)
    if steady == nil or blows * ((plan.blow or 0) - eased) <= tactics.amount(steady.hp, me) then
        return false
    end
    for name, other in pairs(crew.members) do
        if other ~= me and state.present(other) and tactics.dying(crew, other) and field.sees(crew.field, me.x, me.y, other.x, other.y) then
            local own = crew.orders[name] or {}
            local function survives(order, waits)
                local flows = tactics.relief(crew, other)
                for _, flow in ipairs(flows) do
                    if waits and flow.by == me.name then
                        flow.at = flow.at + crew.beat
                    end
                end
                return math.min(window, (tactics.lasts(crew, other, order, other.hp, other.facing, flows)))
            end
            local after = name == ward and setmetatable({ blow = eased }, { __index = own }) or own
            if tactics.mended(crew, other, own) > 0 or survives(after, true) < survives(own, false) then
                return false
            end
        end
    end
    return true
end

function M.leap(crew, me, order)
    local period = nil
    for _, mob in pairs(crew.mobs) do
        period = (period == nil or mob.period < period) and mob.period or period
    end
    for _, leap in ipairs(period ~= nil and tactics.backed(crew, me.name) and order.leaps or {}) do
        if order.bereft ~= true and (me.ready[leap.spell] or 0) <= crew.now and me.mp >= leap.mp and
            M.affords(crew, me, order, math.floor(me.hp * leap.cost)) then
            return leap
        end
    end
    return nil
end

function M.lands(crew, me, order, leap, spot)
    local mob    = spot.mob
    local x, y   = mob.x, mob.y
    local mx, my = me.x, me.y
    if leap.dash ~= nil then
        me.x, me.y = mob.x - field.DX[spot.face], mob.y - field.DY[spot.face]
    else
        me.x, me.y   = spot.x, spot.y
        mob.x, mob.y = spot.x + field.DX[spot.face], spot.y + field.DY[spot.face]
    end
    local stood  = tactics.stands(crew, me, order, me.hp - math.floor(me.hp * leap.cost), spot.face, tactics.relief(crew, me), { dire = true })
    mob.x, mob.y = x, y
    me.x, me.y   = mx, my
    return stood
end

function M.dive(crew, me, order)
    local leap = M.leap(crew, me, order)
    local pick = nil
    for _, spot in ipairs(leap ~= nil and tactics.lanes(crew, me, leap) or {}) do
        if spot.x == me.x and spot.y == me.y and (pick == nil or spot.mob.hp > pick.mob.hp or (spot.mob.hp == pick.mob.hp and spot.mob.oid < pick.mob.oid)) and
            M.lands(crew, me, order, leap, spot) then
            pick = spot
        end
    end
    if pick == nil then
        return nil
    end
    tactics.deal(crew, pick.mob.oid, me, tactics.power(crew, me, leap.damage, pick.mob))
    return { kind = "cast", spell = leap.spell, face = pick.face, oid = pick.mob.oid, lane = { spell = leap.spell, x = me.x, y = me.y, oid = pick.mob.oid, mx = pick.mob.x, my = pick.mob.y } }
end

function M.exposure(crew, me, face)
    local bx, by = me.x - field.DX[face], me.y - field.DY[face]
    for _, mob in pairs(crew.mobs) do
        if mob.x == bx and mob.y == by then
            return 2
        end
    end
    return field.walk(crew.field, me.x, me.y, field.BACK[face]) ~= nil and 1 or 0
end

function M.facing(crew, me)
    local beset = false
    for _, mob in pairs(crew.mobs) do
        beset = beset or field.beside(mob, me)
    end
    if beset == false then
        return nil
    end
    local best, least = nil, me.facing ~= nil and M.exposure(crew, me, me.facing) or math.huge
    for face = 1, #field.DX do
        local exposure = M.exposure(crew, me, face)
        if exposure < least then
            best, least = face, exposure
        end
    end
    return best
end

function M.lingers(crew, me, strike, prey)
    local left = 0
    for _, mob in pairs(crew.mobs) do
        if tactics.hunted(crew, mob) then
            left = left + mob.hp
        end
    end
    return left > tactics.struck(crew, me, strike, prey)
end

local function sober(me, order)
    return order.charge ~= nil and me.mp >= order.charge.mp
end

function M.roomy(crew, me)
    local map = crew.field
    for dx = -1, 1 do
        for dy = -1, 1 do
            local x, y = me.x + dx, me.y + dy
            if (dx ~= 0 or dy ~= 0) and x >= 0 and y >= 0 and x < map.width and y < map.height and map.open[y * map.width + x] == true then
                local free = true
                for _, mob in pairs(crew.mobs) do
                    free = free and (mob.x ~= x or mob.y ~= y)
                end
                for _, member in pairs(crew.members) do
                    free = free and (member.dead == true or member.x ~= x or member.y ~= y)
                end
                if free then
                    return true
                end
            end
        end
    end
    return false
end

function M.pays(crew, me, order, strike, prey, wide, aim)
    local now    = crew.now
    local dealt  = tactics.struck(crew, me, strike, prey)
    local guard  = math.max(-combat.defense_limit, math.min(combat.defense_limit, tactics.guard(crew, wide)))
    local drinks = 0
    if me.mp < strike.mp and order.drink ~= nil then
        drinks = math.ceil((strike.mp - me.mp) / math.max(1, supplies[order.drink].mp or 0))
    end
    local climb = (me.max_hp - me.hp) * (1 - strike.cost)
    local cure  = order.cure or 0
    local spent = crew.beat * (1 + drinks) + (climb <= 0 and 0 or cure > 0 and climb / cure or math.huge)
    local swing = me.swing or 0
    local cloak = order.cloak
    local rate  = cloak ~= nil and (me.buffs[cloak.spell] or 0) > now and cloak.rate or 1
    local other = (me.swung or 0) <= now and math.min(tactics.soak(swing * rate, guard), wide.hp) or 0
    if cloak ~= nil and rate == 1 and me.mp >= cloak.mp and (me.ready[cloak.spell] or 0) <= now then
        other = math.max(other, math.min(tactics.soak(swing * (cloak.rate - 1), guard), wide.hp))
    end
    local ambush = order.ambush
    local spot   = ambush ~= nil and me.mp >= ambush.mp and (me.ready[ambush.spell] or 0) <= now and M.vault(crew, me, wide, aim) or nil
    if spot ~= nil then
        other = math.max(other, math.min(tactics.soak(swing * rate * spot.rate, guard), wide.hp))
    end
    return dealt / spent >= other / crew.beat
end

local function walked(crew, me, mob)
    local trail = me.strides
    if trail == nil or trail.x ~= me.x or trail.y ~= me.y or trail.field ~= crew.field then
        trail      = { x = me.x, y = me.y, field = crew.field, steps = field.flow(crew.field, me.x, me.y, combat.sight.x + combat.sight.y) }
        me.strides = trail
    end
    return trail.steps[mob.y * crew.field.width + mob.x] ~= nil
end

local function hexers(crew)
    local casters = {}
    for _, name in ipairs(crew.menders) do
        local other, plan = crew.members[name], crew.orders[name]
        if plan.curse ~= nil and plan.curse.gain >= crew.curse and state.present(other) and other.mp >= plan.curse.mp then
            casters[#casters + 1] = other
        end
    end
    return casters
end

local function hexer(crew, casters, mob)
    for turn = 0, #casters - 1 do
        local caster = casters[(mob.oid + turn) % #casters + 1]
        if field.sees(crew.field, caster.x, caster.y, mob.x, mob.y) then
            return caster
        end
    end
    return nil
end

local function felling(crew, owner, worn, left)
    local rate = 0
    for name, member in pairs(crew.members) do
        local order = crew.orders[name]
        if state.present(member) and order ~= nil then
            local body = member == owner and worn or member
            local full = order.charge ~= nil and setmetatable({ mp = member.max_mp }, { __index = body }) or body
            local hits = { { damage = member.swing or 0, period = crew.swing, every = crew.swing } }
            if order.strike ~= nil then
                hits[#hits + 1] = { damage = tactics.power(crew, body, order.strike.damage), spell = order.strike.spell, mark = order.strike.mark, period = crew.beat, every = crew.beat }
            end
            for _, nuke in ipairs(order.casts or {}) do
                local cost   = tactics.amount(nuke.mp, full)
                local refill = order.charge ~= nil and cost / math.max(1, member.max_mp) / order.charge.chance or 0
                if full.mp >= cost then
                    hits[#hits + 1] = { damage = tactics.power(crew, full, nuke.damage), spell = nuke.spell, limit = nuke.limit, period = crew.beat * (1 + refill), every = tactics
                    .amount(nuke.delay, full) * 1000 }
                end
            end
            local span = math.huge
            for _, hit in ipairs(hits) do
                local acts = hit.damage > 0 and 0 or math.huge
                for _, one in ipairs(acts == 0 and left or {}) do
                    local harm = (hit.limit == nil or (one.mob.max_hp or one.mob.hp) <= hit.limit) and tactics.harm(crew, one.mob, hit.damage, hit.spell, hit.mark) or 0
                    acts       = harm > 0 and acts + math.ceil(one.hp / harm) or math.huge
                end
                span = math.min(span, acts * hit.period + (acts - 1) * math.max(0, hit.every - hit.period))
            end
            rate = rate + 1 / span
        end
    end
    return rate > 0 and 1 / rate or math.huge
end

local function force(crew, blast, body, swell, mob)
    return tactics.harm(crew, mob, tactics.amount(magic.spells[blast.spell].damage, body, mob) * swell, blast.spell)
end

local function chaser(crew, owner, worn, left, span)
    local each, best = span / #left, span
    for name, member in pairs(crew.members) do
        local order = crew.orders[name]
        local surge = order ~= nil and order.surge or nil
        for _, blast in ipairs(state.present(member) and order ~= nil and order.blasts or {}) do
            local body  = member == owner and worn or member
            local fills = blast.drain == true and order.charge ~= nil and body.mp < member.max_mp
            local mp    = fills and member.max_mp or body.mp
            if (member ~= owner or blast.spell ~= crew.blast.spell) and mp >= blast.mp + (surge ~= nil and surge.mp or 0) then
                local full  = setmetatable({ mp = mp }, { __index = body })
                local swell = tactics.boost(crew, order, blast, member, { after = math.huge }, 0)
                local rest  = 0
                for _, one in ipairs(left) do
                    local mob  = one.mob
                    local held = abs(mob.x - member.x) <= blast.reach.x and abs(mob.y - member.y) <= blast.reach.y
                    rest       = held and force(crew, blast, full, swell, mob) >= one.hp and rest or rest + 1
                end
                local wait = math.max(0, (member.ready[blast.spell] or 0) - crew.now, surge ~= nil and (member.ready[surge.spell] or 0) - crew.now or 0)
                local acts = 1 + (fills and 1 / order.charge.chance or 0) + (surge ~= nil and 1 or 0)
                best       = math.min(best, wait + acts * crew.beat + (rest > 0 and rest * each or 0))
            end
        end
    end
    return best
end

local function swelling(crew, owner, order)
    local blast = crew.blast
    if blast.swell == nil or blast.swell.at ~= crew.now then
        local name, soon = tactics.aide(crew, owner)
        blast.swell      = { at = crew.now, name = name, after = (soon or math.huge) + crew.beat }
    end
    local aide = blast.swell or { after = math.huge }
    local wait = aide.after < math.huge and tactics.boost(crew, order, blast, owner, aide, aide.after) > tactics.boost(crew, order, blast, owner, aide, 0) and aide.after or 0
    return tactics.boost(crew, order, blast, owner, aide, wait), wait
end

function M.rents(crew, mana)
    local blast   = crew.blast
    local owner   = blast ~= nil and crew.members[crew.blaster] or nil
    local casters = owner ~= nil and (crew.curse or 0) > 0 and hexers(crew) or {}
    if #casters == 0 then
        return nil
    end
    local order       = crew.orders[owner.name]
    local curse       = crew.orders[casters[1].name].curse.spell
    local swell, wait = swelling(crew, owner, order)
    local joins       = false
    for _, caster in ipairs(casters) do
        joins = joins or caster == owner
    end
    if crew.firing == true and joins == false and wait < crew.beat then
        return nil
    end
    local body       = setmetatable({ mp = mana }, { __index = owner })
    local left, mobs = {}, {}
    blast.rented     = blast.rented or {}
    for oid, mob in pairs(crew.mobs) do
        if mob.cursed ~= true and blast.rented[oid] == nil and abs(mob.x - owner.x) <= blast.reach.x and abs(mob.y - owner.y) <= blast.reach.y then
            local bare = force(crew, blast, body, swell, mob)
            local open = bare < mob.hp and force(crew, blast, body, swell, setmetatable({ cursed = true }, { __index = mob })) or 0
            if open >= mob.hp and tactics.pending(crew, mob, curse) == false then
                left[#left + 1] = { mob = mob, hp = mob.hp - bare }
                mobs[oid]       = mob
            end
        end
    end
    if #left == 0 then
        return nil
    end
    local spell = magic.spells[blast.spell]
    local worn  = setmetatable({ hp = math.max(1, owner.hp - tactics.amount(spell.hp_spend or 0, body)), mp = math.max(0, mana - tactics.amount(spell.mp, body)) },
        { __index = owner })
    local saved = chaser(crew, owner, worn, left, felling(crew, owner, worn, left)) - #left * crew.beat / #casters
    if saved <= 0 or saved == math.huge then
        return nil
    end
    local power = 0
    for name, member in pairs(crew.members) do
        if state.present(member) and crew.orders[name] ~= nil then
            power = power + M.earning(crew, member, crew.orders[name])
        end
    end
    local held = joins and crew.firing == true and crew.beat * M.earning(crew, owner, order) or 0
    return { mobs = mobs, casters = casters, worth = saved / #left * power + held }
end

function M.rend(crew, me, order, mana)
    local curse = order.curse
    if curse == nil or curse.gain < crew.curse or me.mp < curse.mp or tactics.dying(crew, me) then
        return nil
    end
    local rents = M.rents(crew, mana)
    local pick, mine = nil, false
    for oid, mob in pairs(rents ~= nil and rents.mobs or {}) do
        local own = hexer(crew, rents.casters, mob) == me
        if field.sees(crew.field, me.x, me.y, mob.x, mob.y) and (pick == nil or (own and mine == false) or (own == mine and oid < pick.oid)) then
            pick, mine = mob, own
        end
    end
    if pick == nil then
        return nil
    end
    crew.blast.rented[pick.oid] = true
    tactics.casting(crew, me, pick, curse.spell)
    return { kind = "cast", spell = curse.spell, prey = pick.oid }
end

function M.burst(crew, me, order, hasty)
    local now         = crew.now
    local blast       = crew.blast
    local surge, draw = order.surge or { mp = 0 }, order.draw
    local primed      = surge.spell == nil or (me.buffs[surge.spell] or 0) > now
    local need        = blast.mp + (primed and 0 or surge.mp)
    if me.mp < need then
        if sober(me, order) == false and order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
            return { kind = "drink", item = order.drink }
        end
    elseif blast.fire == true and blast.hold ~= true then
        local charge = order.charge
        local fills  = blast.drain == true and M.tops(crew, me, order)
        local spare  = order.curse ~= nil and (fills or me.mp >= need + order.curse.mp)
        local rent   = hasty ~= true and spare and M.rend(crew, me, order, fills and me.max_mp or me.mp) or nil
        if rent ~= nil then
            return rent
        elseif fills then
            return { kind = "cast", spell = charge.spell }
        elseif primed == false then
            return { kind = "cast", spell = surge.spell }
        elseif blast.held > 0 then
            for _, mob in pairs(crew.mobs) do
                if abs(mob.x - me.x) <= blast.reach.x and abs(mob.y - me.y) <= blast.reach.y then
                    tactics.deal(crew, mob.oid, me, tactics.power(crew, me, magic.spells[blast.spell].damage, mob))
                end
            end
            return { kind = "cast", spell = blast.spell, count = blast.held }
        end
    elseif draw ~= nil and (me.ready[draw.spell] or 0) <= now and me.mp >= need + draw.mp then
        local pick, near = nil, nil
        for _, mob in pairs(crew.mobs) do
            local gap = abs(mob.x - me.x) + abs(mob.y - me.y)
            if (tactics.lured(crew, mob, me, draw.damage) or (next(mob.dealt or {}) == nil and tactics.rivaled(crew, me))) and field.sees(crew.field, me.x, me.y, mob.x, mob.y) and walked(crew, me, mob) and (pick == nil or gap < near or (gap == near and mob.oid < pick.oid)) then
                pick, near = mob, gap
            end
        end
        if pick ~= nil then
            tactics.deal(crew, pick.oid, me, tactics.power(crew, me, draw.damage, pick))
            return { kind = "cast", spell = draw.spell, prey = pick.oid }
        end
    end
    return nil
end

function M.foe(crew, me, order)
    local draw                      = order.draw
    local hit                       = math.max(me.swing or 0, draw ~= nil and type(draw.damage) == "number" and tactics.power(crew, me, draw.damage) or 0)
    local best, facing, open, least = nil, nil, nil, nil
    local fetching                  = tactics.retrieving(crew)
    local beside, front             = 0, false
    for _, mob in pairs(crew.mobs) do
        if field.beside(mob, me) and (fetching == false or tactics.hunted(crew, mob) or tactics.hostile(crew, mob)) then
            local direction = field.toward(me.x, me.y, mob.x, mob.y)
            local exposure  = M.exposure(crew, me, direction)
            local harm      = tactics.harm(crew, mob, hit)
            local swings    = harm > 0 and math.ceil(mob.hp / harm) or math.huge
            beside          = beside + 1
            front           = front or direction == me.facing
            if best == nil or swings < least or (swings == least and (exposure < open or (exposure == open and (mob.hp < best.hp or (mob.hp == best.hp and direction == me.facing))))) then
                best, facing, open, least = mob, direction, exposure, swings
            end
        end
    end
    return best, facing, open, beside, front
end

function M.veil(crew, me, spell)
    me.pending        = me.pending or {}
    me.pending[spell] = crew.now + crew.beat * 2
    me.buffs[spell]   = me.pending[spell]
end

function M.mark(crew, me, order)
    local now                         = crew.now
    local wide, aim, most, bare, rear = nil, nil, nil, nil, false
    local loosed                      = false
    local soon, near, beside          = 1 + math.ceil(crew.beat / crew.pace), math.huge, false
    for _, mob in pairs(crew.mobs) do
        near   = math.min(near, abs(mob.x - me.x) + abs(mob.y - me.y))
        beside = beside or field.beside(mob, me)
    end
    me.nigh        = near <= soon and me.swing ~= 0
    local casting  = (me.casting or 0) > now
    local swinging = beside and me.swing ~= 0 and (me.swung or 0) <= now
    local touched  = beside and (casting == false or swinging)
    local fetching = touched and tactics.retrieving(crew)
    local best, facing
    if touched and casting == false then
        best, facing = M.foe(crew, me, order)
    end
    for _, mob in pairs(touched and crew.mobs or {}) do
        if field.beside(mob, me) and (fetching == false or tactics.hunted(crew, mob) or tactics.hostile(crew, mob)) then
            local direction = field.toward(me.x, me.y, mob.x, mob.y)
            local exposure  = M.exposure(crew, me, direction)
            local score     = 0
            for name, splash in pairs(magic.splashes or {}) do
                if (me.buffs[name] or 0) > now then
                    for _, other in pairs(crew.mobs) do
                        local side = field.toward(me.x, me.y, other.x, other.y)
                        if other ~= mob and field.beside(other, me) then
                            if splash.sides == 1 and side == field.BACK[direction] then
                                score = score + splash.rate * tactics.flank(me, 1)
                            elseif splash.sides == 2 and side ~= direction and side ~= field.BACK[direction] then
                                score = score + splash.rate * tactics.flank(me, 2)
                            end
                        end
                    end
                end
            end
            local behind = order.ambush ~= nil and mob.face == direction
            local looses = tactics.frees(crew, me, mob)
            local better = most == nil
            if better == false and order.brawl == true and score ~= most then
                better = score > most
            elseif better == false and (exposure == 2) ~= (bare == 2) then
                better = bare == 2
            elseif better == false and behind ~= rear then
                better = behind
            elseif better == false and exposure ~= bare then
                better = exposure < bare
            elseif better == false and looses ~= loosed then
                better = looses
            elseif better == false and score ~= most then
                better = score > most
            elseif better == false then
                better = mob.hp < wide.hp or (mob.hp == wide.hp and direction == me.facing)
            end
            if better then
                wide, aim, most, bare, rear = mob, direction, score, exposure, behind
                loosed                      = looses
            end
        end
    end
    me.poised = beside and me.poised or nil
    return { best = best, facing = facing, wide = wide, aim = aim, rear = rear, swinging = swinging and wide ~= nil }
end

function M.swing(crew, me, order, mark)
    if mark.swinging == false then
        return nil
    end
    local now     = crew.now
    local cloak   = order.cloak
    local cloaked = cloak ~= nil and (me.buffs[cloak.spell] or 0) > now
    local wide    = mark.wide
    local damage  = (me.swing or 0) * (cloaked and cloak.rate or 1)
    local stake   = M.stake(crew, me, order)
    if M.holder(crew, me, wide, stake) ~= nil and M.gain(crew, me, { shape = "one", damage = damage, every = crew.swing }, wide, stake) <= 0 then
        return nil
    end
    local spot = cloaked and (me.casting or 0) > now and mark.rear == false and M.ambush(crew, me, order, wide) or nil
    me.poised  = spot ~= nil and (me.poised or now) or nil
    if spot ~= nil and now - me.poised < crew.swing * cloak.rate * (spot.rate - 1) then
        me.held = me.casting
        return nil
    end
    tactics.deal(crew, wide.oid, me, damage)
    return { kind = "swing", face = mark.aim, oid = wide.oid }
end

local function span(sweep)
    local length = SPANS[sweep.cone]
    if length == nil then
        length = 0
        for _, tile in ipairs(sweep.cone) do
            length = math.max(length, tile[1] + abs(tile[2]))
        end
        SPANS[sweep.cone] = length
    end
    return length
end

function M.poised(crew, me, order)
    local now, found = crew.now, {}
    if order.sweeps == nil or order.bereft == true then
        return found
    end
    local idle = true
    for _, sweep in ipairs(order.sweeps) do
        idle = idle and (me.ready[sweep.spell] or 0) > now
    end
    if idle then
        return found
    end
    local rate = 0
    for _, flow in ipairs(tactics.relief(crew, me)) do
        rate = rate + flow.hp / flow.every
    end
    local full  = me.hp >= me.max_hp - rate * crew.beat
    local trail = me.strides
    if trail == nil or trail.x ~= me.x or trail.y ~= me.y or trail.field ~= crew.field then
        trail      = { x = me.x, y = me.y, field = crew.field, steps = field.flow(crew.field, me.x, me.y, combat.sight.x + combat.sight.y) }
        me.strides = trail
    end
    local around = {}
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - me.x) <= combat.sight.x and abs(mob.y - me.y) <= combat.sight.y and trail.steps[mob.y * crew.field.width + mob.x] ~= nil then
            around[#around + 1] = mob
        end
    end
    for _, sweep in ipairs(order.sweeps) do
        local ready = me.ready[sweep.spell] or 0
        if ready <= now then
            local since  = math.min(1, (now - ready) / sweep.delay)
            local length = span(sweep)
            local need   = #sweep.cone * (combat.sweep.start - (combat.sweep.start - combat.sweep.floor) * since)
            local count  = math.ceil(need)
            local hit    = tactics.power(crew, me, sweep.damage)
            local enough = full or #around > 0
            if full == false and rate > 0 and me.mp >= sweep.mp then
                local crowd = {}
                for index, mob in ipairs(around) do
                    local walk   = trail.steps[mob.y * crew.field.width + mob.x]
                    crowd[index] = { mob = mob, time = math.max(0, walk - length) * (mob.period or crew.pace) }
                end
                table.sort(crowd, function(a, b)
                    return a.time < b.time
                end)
                for index = 1, math.min(count, #crowd) do
                    if tactics.harm(crew, crowd[index].mob, hit, sweep.spell) < crowd[index].mob.hp then
                        enough = false
                        break
                    end
                end
            end
            found[#found + 1] = {
                sweep = sweep,
                need  = need,
                hit   = hit,
                whole = enough or rate <= 0,
                armed = (enough or rate <= 0) and me.mp >= sweep.mp,
                lean  = math.min(1, math.max(0, (#around - #sweep.cone) / #sweep.cone)),
                crowd = #around,
                mobs  = around,
                fed   = rate,
            }
        end
    end
    return found
end

function M.armed(crew, me, stances)
    local vow, found = me.vow, {}
    for _, poise in ipairs(vow ~= nil and vow.map == crew.map and stances or {}) do
        if poise.armed and vow.spells[poise.sweep.spell] ~= nil then
            found[#found + 1] = poise
        end
    end
    return found
end

function M.wasted(crew, me, order, poise)
    local strike, gain, loss = order.strike, 0, 0
    if strike == nil then
        return 0, 0
    end
    local spent = math.min(poise.fed, me.max_hp * strike.cost / crew.beat) * strike.rate * tactics.empowered(me, crew.now)
    for _, mob in ipairs(poise.mobs) do
        gain = gain + math.min(tactics.harm(crew, mob, poise.hit, poise.sweep.spell), mob.hp)
        loss = loss + tactics.harm(crew, mob, spent, strike.spell)
    end
    return gain * poise.need / #poise.mobs, loss / #poise.mobs
end

function M.resolve(crew, me, order, best)
    local now, vow = crew.now, me.vow
    if vow == nil or vow.map ~= crew.map or order.bereft == true then
        vow    = { map = crew.map, spells = {} }
        me.vow = vow
    end
    local leans = vow.leans or {}
    vow.leans   = leans
    for _, sweep in ipairs(order.sweeps or {}) do
        if (me.ready[sweep.spell] or 0) > now then
            vow.spells[sweep.spell] = nil
            leans[sweep.spell]      = nil
        end
    end
    local pick, aim, most = nil, nil, 0
    local dry             = false
    for _, poise in ipairs(M.poised(crew, me, order)) do
        local sweep = poise.sweep
        local lean  = leans[sweep.spell] or { stock = 0, at = now }
        local past  = math.min(now - lean.at, crew.swing)
        lean.stock  = poise.lean > 0 and lean.stock + poise.lean * (now - lean.at) or 0
        lean.at     = now
        if poise.lean <= 0 then
            vow.spells[sweep.spell] = nil
            leans[sweep.spell]      = nil
        else
            leans[sweep.spell] = lean
            if vow.spells[sweep.spell] == nil and lean.stock / sweep.delay + poise.lean >= 1 then
                vow.spells[sweep.spell] = now
            end
        end
        local angle = vow.spells[sweep.spell] ~= nil and poise.armed and tactics.angle(crew, sweep, me.x, me.y) or nil
        if angle ~= nil and angle.hits >= poise.need then
            if angle.hits * poise.hit > most then
                pick, aim, most = sweep, angle, angle.hits * poise.hit
            end
        elseif vow.spells[sweep.spell] ~= nil and poise.whole and best ~= nil then
            local gain, loss = M.wasted(crew, me, order, poise)
            lean.lost        = (lean.lost or 0) + loss * past
            if lean.lost > gain then
                vow.spells[sweep.spell] = nil
                lean.lost, lean.stock   = 0, -sweep.delay
            end
        end
        dry = dry or (vow.spells[sweep.spell] ~= nil and me.mp < sweep.mp)
    end
    if pick == nil then
        return dry and order.drink ~= nil and sober(me, order) == false and { kind = "drink", item = order.drink } or nil
    end
    local action = M.sweep(crew, me, order, pick, aim)
    if action ~= nil and action.spell == pick.spell then
        pcall(function()
            log("debug",
                string.format("[crew:sweep] bot=%s spell=%s at=%.0f,%.0f hp=%.0f/%.0f hits=%d age=%.0f full=%s", me.name, pick.spell, me.x, me.y, me.hp, me.max_hp, aim.hits,
                    now - vow.spells[pick.spell], tostring(me.hp >= me.max_hp - 1)))
        end)
    end
    return action
end

function M.sweep(crew, me, order, sweep, angle)
    if M.affords(crew, me, order, math.floor(me.hp * sweep.cost)) == false then
        return nil
    end
    local now, surge = crew.now, order.surge
    if surge ~= nil and (crew.saving == nil or crew.saving > surge.delay) and (me.ready[surge.spell] or 0) <= now and (me.buffs[surge.spell] or 0) <= now and
        me.mp >= surge.mp + sweep.mp then
        return { kind = "cast", spell = surge.spell }
    end
    local dx, dy = field.DX[angle.face], field.DY[angle.face]
    for _, mob in pairs(crew.mobs) do
        for _, tile in ipairs(sweep.cone) do
            if mob.x == me.x + dx * tile[1] - dy * tile[2] and mob.y == me.y + dy * tile[1] + dx * tile[2] then
                tactics.deal(crew, mob.oid, me, tactics.power(crew, me, magic.spells[sweep.spell].damage, mob))
            end
        end
    end
    return { kind = "cast", spell = sweep.spell, face = angle.face, count = angle.hits }
end

function M.strike(crew, me, order, strike, mark)
    local now, best = crew.now, mark.best
    if tactics.struck(crew, me, strike, best) < best.hp and M.rest(crew, me, order, strike, tactics.relief(crew, me)) > 0 then
        return me.mp < strike.mp and order.drink ~= nil and sober(me, order) == false and { kind = "drink", item = order.drink } or nil
    end
    if M.affords(crew, me, order, math.floor(me.hp * strike.cost), mark.facing) == false or M.pays(crew, me, order, strike, best, mark.wide, mark.aim) == false then
        return nil
    end
    local surge, copy = order.surge, order.copy
    if copy ~= nil and (me.ready[copy.spell] or 0) <= now and (me.buffs[copy.spell] or 0) <= now and me.mp >= copy.mp + strike.mp and M.lingers(crew, me, strike, best) and
        M.roomy(crew, me) then
        M.veil(crew, me, copy.spell)
        return { kind = "cast", spell = copy.spell }
    elseif surge ~= nil and (crew.saving == nil or crew.saving > surge.delay) and (me.ready[surge.spell] or 0) <= now and (me.buffs[surge.spell] or 0) <= now and
        me.mp >= surge.mp + strike.mp then
        return { kind = "cast", spell = surge.spell }
    elseif me.mp >= strike.mp then
        tactics.deal(crew, best.oid, me, tactics.struck(crew, me, strike, best))
        return { kind = "cast", spell = strike.spell, face = mark.facing, oid = best.oid }
    elseif order.drink ~= nil and sober(me, order) == false then
        return { kind = "drink", item = order.drink }
    end
    return nil
end

function M.lure(crew, me, order)
    local draw = order.draw
    if draw == nil or crew.lead ~= me.name or order.bereft == true or (me.ready[draw.spell] or 0) > crew.now or me.mp < draw.mp + (order.strike ~= nil and order.strike.mp or 0) then
        return nil
    end
    local pick, near = nil, nil
    for _, mob in pairs(crew.mobs) do
        local gap = abs(mob.x - me.x) + abs(mob.y - me.y)
        if gap > 1 and tactics.hunted(crew, mob) and tactics.lured(crew, mob, me, draw.damage) and field.sees(crew.field, me.x, me.y, mob.x, mob.y) and walked(crew, me, mob) and (pick == nil or gap < near or (gap == near and mob.oid < pick.oid)) then
            pick, near = mob, gap
        end
    end
    if pick == nil then
        return nil
    end
    tactics.deal(crew, pick.oid, me, tactics.power(crew, me, draw.damage, pick))
    return { kind = "cast", spell = draw.spell, prey = pick.oid }
end

function M.options(crew, me, order, mark, salve, worth, held)
    local now, best, found = crew.now, mark.best, {}
    local strike, cloak    = order.strike, order.cloak
    local thrifty          = order.charge == nil and strike == nil
    local vowed            = mark.breach ~= true and me.vow ~= nil and next(me.vow.spells) ~= nil
    local function price(value, mana)
        return thrifty and value > 0 and value / mana or value
    end
    local function offer(value, mana, act)
        found[#found + 1] = { worth = price(value, mana), act = act }
    end
    if salve ~= nil then
        offer(worth, order.steady.mp, function()
            return salve
        end)
    end
    if order.leaps ~= nil and next(crew.mobs) ~= nil and ((order.leaps[1].cost or 0) <= 0 or vowed == false) then
        offer(tactics.power(crew, me, order.leaps[1].damage), order.leaps[1].mp, function()
            return M.dive(crew, me, order)
        end)
    end
    if best ~= nil and order.doom ~= nil and vowed == false then
        local fatal = M.fatal(crew, me, order, best)
        offer(math.min(fatal, best.hp), order.doom.mp, function()
            if M.doom(crew, me, order, best) == false then
                return nil
            end
            tactics.deal(crew, best.oid, me, fatal)
            return { kind = "cast", spell = order.doom.spell, face = mark.facing, oid = best.oid }
        end)
    end
    if best ~= nil and strike ~= nil and order.bereft ~= true and vowed == false then
        local pick, most = strike, (me.ready[strike.spell] or 0) <= now and tactics.struck(crew, me, strike, best) or nil
        for _, spare in ipairs(order.spares or {}) do
            local hit = (me.ready[spare.spell] or 0) <= now and tactics.struck(crew, me, spare, best) or nil
            if hit ~= nil and (most == nil or (me.mp >= spare.mp and (hit > most or (hit == most and spare.mp < pick.mp)))) then
                pick, most = spare, hit
            end
        end
        if most ~= nil then
            offer(most, pick.mp, function()
                return M.strike(crew, me, order, pick, mark)
            end)
        end
    end
    local cloaked = cloak ~= nil and (me.buffs[cloak.spell] or 0) > now
    if best ~= nil and cloak ~= nil and cloaked == false and me.mp >= cloak.mp and (me.ready[cloak.spell] or 0) <= now then
        offer(math.min(tactics.harm(crew, best, (me.swing or 0) * (cloak.rate - 1)), best.hp), cloak.mp, function()
            M.veil(crew, me, cloak.spell)
            return { kind = "cast", spell = cloak.spell }
        end)
    end
    if best ~= nil and order.ambush ~= nil then
        local blow = (me.swing or 0) * (cloaked and cloak.rate or 1)
        offer(math.min(tactics.harm(crew, best, blow * magic.back_attack), best.hp), order.ambush.mp, function()
            local spot, over, toward = M.ambush(crew, me, order, mark.wide)
            if spot == nil then
                return nil
            end
            me.poised  = nil
            me.vaulted = { x = me.x, y = me.y, over = over.y * crew.field.width + over.x }
            tactics.deal(crew, over.oid, me, blow * spot.rate)
            return { kind = "cast", spell = order.ambush.spell, face = toward, oid = over.oid }
        end)
    end
    local spell, value, mana = nil, 0, 0
    if held == false then
        spell, value, mana = M.conjure(crew, me, order, M.spare(crew, me, order), salve ~= nil and math.max(0, price(worth, order.steady.mp)) or 0)
    end
    if spell ~= nil then
        offer(value, mana, spell)
    end
    return found
end

function M.cast(crew, me, order, mark)
    local now, best = crew.now, mark.best
    local cloak     = order.cloak
    if best == nil and next(crew.mobs) ~= nil and cloak ~= nil and (me.buffs[cloak.spell] or 0) <= now and me.mp >= cloak.mp and (me.ready[cloak.spell] or 0) <= now then
        M.veil(crew, me, cloak.spell)
        return { kind = "cast", spell = cloak.spell }
    end
    if best == nil and crew.blast == nil then
        local spare = order.strike ~= nil and order.strike.mp or 0
        for _, keep in ipairs(order.keeps or {}) do
            if (me.buffs[keep.spell] or 0) <= now + crew.beat and me.mp >= keep.mp + spare then
                return { kind = "cast", spell = keep.spell }
            end
        end
    end
    local duty, held = M.duty(crew, me, order)
    if duty ~= nil then
        return duty, duty.kind == "drink"
    end
    local salve, worth = nil, 0
    if held == false then
        salve, worth = M.salve(crew, me, order)
        local relief = salve ~= nil and M.relieve(crew, me, order, salve.target) or nil
        if relief ~= nil then
            return relief
        end
        if worth == math.huge then
            return salve
        end
    end
    if crew.blast ~= nil and crew.blaster == me.name and mark.breach ~= true then
        return salve or M.mend(crew, me, order)
    end
    local sweep = M.resolve(crew, me, order, best)
    if sweep ~= nil then
        return sweep
    end
    local found = M.options(crew, me, order, mark, salve, worth, held)
    while #found > 0 do
        local top = 1
        for index = 2, #found do
            top = found[index].worth > found[top].worth and index or top
        end
        local action = found[top].act()
        if action ~= nil then
            return action
        end
        table.remove(found, top)
    end
    local last = M.lure(crew, me, order) or (held == false and M.fill(crew, me, order) or nil)
    if last ~= nil then
        return last
    end
    return held == false and M.thirst(crew, me, order) or nil, true
end

function M.spread(crew, me, mark)
    local blast = crew.blast
    if blast == nil or crew.blaster ~= me.name or mark.swinging == false or mark.breach == true then
        return mark
    end
    local damage            = magic.spells[blast.spell].damage
    local body              = setmetatable({ mp = blast.mana }, { __index = me })
    local hit               = me.swing or 0
    local pick, face, least = nil, nil, nil
    for _, mob in pairs(crew.mobs) do
        if field.beside(mob, me) then
            local full = tactics.amount(damage, body, mob)
            local cut  = math.min(full, mob.hp) - math.min(full, math.max(0, mob.hp - tactics.harm(crew, mob, hit)))
            if pick == nil or cut < least or (cut == least and (mob.hp > pick.hp or (mob.hp == pick.hp and mob.oid < pick.oid))) then
                pick, face, least = mob, field.toward(me.x, me.y, mob.x, mob.y), cut
            end
        end
    end
    if pick == nil then
        return mark
    end
    return setmetatable({ wide = pick, aim = face, rear = false }, { __index = mark })
end

function M.cleave(crew, me, order)
    local kept, best = me.vow ~= nil and me.vow.map == crew.map and me.vow or nil, nil
    if kept == nil or next(kept.spells) == nil or order.strike == nil or order.bereft == true or tactics.boxed(crew, me) == false then
        return nil
    end
    local mark = tactics.besieged(crew, me)
    if kept.cleave == nil or kept.cleave.mark ~= mark then
        for _, poise in ipairs(M.poised(crew, me, order)) do
            local sweep, spots, levels = poise.sweep, {}, {}
            if kept.spells[sweep.spell] ~= nil and me.mp >= sweep.mp and #poise.mobs > 0 then
                for key, hits in pairs(tactics.angles(crew, sweep, poise.need)) do
                    if crew.taken[key] == nil then
                        spots[key]   = hits
                        levels[hits] = true
                    end
                end
            end
            local each = 0
            for _, mob in ipairs(poise.mobs) do
                each = each + math.min(tactics.harm(crew, mob, poise.hit, sweep.spell), mob.hp) / #poise.mobs
            end
            local here = tactics.angle(crew, sweep, me.x, me.y)
            local scale = tactics.scaled(crew, sweep.damage, me)
            local drop = #sweep.cone * (combat.sweep.start - combat.sweep.floor) / sweep.delay
            local wait = here ~= nil and here.hits >= #sweep.cone * combat.sweep.floor and math.max(0, poise.need - here.hits) / drop or nil
            local sure = {}
            for _ = 1, wait ~= nil and here.hits or 0 do
                sure[#sure + 1] = wait
            end
            for level in pairs(levels) do
                local goals, freed = {}, {}
                for key, hits in pairs(spots) do
                    goals[#goals + 1] = hits >= level and key or nil
                end
                for index = 1, level do
                    freed[index] = 0
                end
                local view = { held = 0, each = each, cost = level * each / sweep.delay, scale = scale, far = 0, room = level, sure = sure, fetched = {}, led = {}, freed = freed }
                local plan = tactics.weighed(crew, me, order, { goals = goals, still = true, steps = field.airy(crew.field, goals) }, view, mark)
                best       = (best == nil or plan.worth - plan.stay > best.worth - best.stay) and plan or best
            end
        end
        kept.cleave = best or { mark = mark }
        if best ~= nil then
            pcall(function()
                log("debug",
                    string.format("[crew:cleave] bot=%s at=%.0f,%.0f worth=%.0f stay=%.0f room=%d tries=%d after=%.0f hp=%.2f prey=%s", me.name, me.x, me.y, best.worth, best.stay,
                        best.view.room, best.count, best.after or 0, best.hp or 0, tostring(best.oid)))
            end)
        end
    end
    return kept.cleave.view ~= nil and tactics.presses(crew, kept.cleave, kept.cleave.view, kept.cleave.stay) or nil
end

function M.breach(crew, me, order, mark)
    local blast = crew.blast ~= nil and crew.blaster == me.name and crew.blast or nil
    local prey  = nil
    if blast ~= nil then
        prey = blast.breach
    else
        prey = M.cleave(crew, me, order)
    end
    local mob = prey ~= nil and crew.mobs[prey] or nil
    if mob == nil or field.beside(mob, me) == false then
        return mark
    end
    local face = field.toward(me.x, me.y, mob.x, mob.y)
    return setmetatable({ best = mob, wide = mob, facing = face, aim = face, rear = false, breach = true }, { __index = mark })
end

function M.act(crew, me, order)
    local mark = M.breach(crew, me, order, M.mark(crew, me, order))
    local action, yields
    if (me.casting or 0) <= crew.now then
        action, yields = M.cast(crew, me, order, mark)
    end
    if action ~= nil and yields ~= true then
        return action
    end
    return M.swing(crew, me, order, M.spread(crew, me, mark)) or action
end

function M.ambush(crew, me, order, wide)
    local ambush             = order.ambush
    local spot, over, toward = nil, nil, nil
    local view               = nil
    local cloak              = order.cloak
    local veil               = cloak ~= nil and (me.buffs[cloak.spell] or 0) > crew.now and cloak.rate or 1
    for _, mob in pairs(ambush ~= nil and me.mp >= ambush.mp and (me.ready[ambush.spell] or 0) <= math.max(crew.now, me.casting or 0) and crew.mobs or {}) do
        local direction = field.beside(mob, me) and field.toward(me.x, me.y, mob.x, mob.y) or nil
        view            = view or (direction ~= nil and danger.view(crew, me.name) or nil)
        local here      = mob.face == direction and magic.back_attack or 1
        local found     = direction ~= nil and M.vault(crew, me, mob, direction, view) or nil
        local gain      = found ~= nil and found.rate + here + (found.rate - here) * (crew.beat / crew.swing + veil - 1) or 0
        if gain > 0 and (spot == nil or found.rate > spot.rate or (found.rate == spot.rate and (mob == wide or (over ~= wide and mob.oid < over.oid)))) then
            spot, over, toward = found, mob, direction
        end
    end
    return spot, over, toward
end

function M.landing(crew, from, over, face)
    local map = crew.field
    for _, turn in ipairs({ 0, 3, 1 }) do
        local side   = (face - 1 + turn) % #field.DX + 1
        local tx, ty = over.x + field.DX[side], over.y + field.DY[side]
        local key    = ty * map.width + tx
        local inside = tx >= 0 and ty >= 0 and tx < map.width and ty < map.height
        if inside and map.warped ~= nil and map.warped:byte(key + 1) ~= 0 and crew.taken[key] == nil then
            return nil
        end
        if inside and map.open[key] == true and crew.taken[key] == nil then
            if map.land[key] ~= map.land[from.y * map.width + from.x] then
                return nil
            end
            return tx, ty, turn
        end
    end
    return nil
end

function M.vault(crew, me, over, face, view)
    local map, vaulted = crew.field, me.vaulted
    if me.planned == true or (vaulted ~= nil and vaulted.x == me.x and vaulted.y == me.y and vaulted.over == over.y * map.width + over.x) then
        return nil
    end
    local tx, ty, turn = M.landing(crew, me, over, face)
    if tx == nil then
        return nil
    end
    view = view or danger.view(crew, me.name)
    if danger.holds(crew, view, me, tx, ty, crew.now + crew.pace) == false then
        if danger.at(view, tx, ty) < danger.at(view, me.x, me.y) then
            return nil
        end
        local x, y  = me.x, me.y
        me.x, me.y  = tx, ty
        local stood = tactics.stands(crew, me, crew.orders[me.name], me.hp, field.toward(tx, ty, over.x, over.y), tactics.relief(crew, me))
        me.x, me.y  = x, y
        if stood == false then
            return nil
        end
    end
    local back = over.face == nil and turn == 0 or over.face == field.toward(tx, ty, over.x, over.y)
    return { x = tx, y = ty, rate = back and magic.back_attack or 1 }
end

function M.escape(crew, me, order)
    local ambush = order.ambush
    if ambush == nil or me.dead == true or (me.casting or 0) > crew.now or me.mp < ambush.mp or (me.ready[ambush.spell] or 0) > crew.now then
        return nil
    end
    local map    = crew.field
    local leap   = me.leap
    local pocket = crew.lead == me.name and crew.pocket or nil
    if leap ~= nil and leap.x == me.x and leap.y == me.y and leap.at + crew.pace >= crew.now then
        local over = { x = me.x + field.DX[leap.face], y = me.y + field.DY[leap.face] }
        local strike = order.strike
        if me.boxed == true and strike ~= nil and (me.ready[strike.spell] or 0) <= crew.now and me.mp >= strike.mp and M.affords(crew, me, order, math.floor(me.hp * (strike.cost or 0))) then
            return nil
        end
        me.leap = nil
        if crew.taken[over.y * map.width + over.x] ~= nil and M.landing(crew, me, over, leap.face) ~= nil then
            me.vaulted = { x = me.x, y = me.y, over = over.y * map.width + over.x }
            return { kind = "cast", spell = ambush.spell, face = leap.face }
        end
    end
    if pocket == nil then
        return nil
    end
    for face = 1, #field.DX do
        local nx, ny = me.x + field.DX[face], me.y + field.DY[face]
        local inside = nx >= 0 and ny >= 0 and nx < map.width and ny < map.height
        local spot   = inside and crew.taken[ny * map.width + nx] ~= nil and M.vault(crew, me, { x = nx, y = ny }, face) or nil
        if spot ~= nil and pocket[spot.y * map.width + spot.x] == nil then
            me.vaulted = { x = me.x, y = me.y, over = ny * map.width + nx }
            return { kind = "cast", spell = ambush.spell, face = face }
        end
    end
    return nil
end

function M.eased(crew, me, draw, mob, scout)
    local harm  = tactics.harm(crew, mob, draw.damage, draw.spell)
    local casts = harm > 0 and math.ceil(mob.hp / harm) or math.huge
    return tactics.menace(crew, mob, me, scout) / casts, casts
end

local function ready(crew, me, spell)
    return (me.ready[spell] or 0) <= crew.now
end

local function besieged(crew, me)
    for _, mob in pairs(crew.mobs) do
        if field.beside(mob, me) then
            return true
        end
    end
    return false
end

local function lax(crew, member, heal)
    local plan = crew.orders[member.name]
    local need = member.owed ~= nil and member.owed.hp or (plan ~= nil and plan.reserve or 0)
    local left = member.peril - math.max(1, math.ceil((need - member.hp) / heal)) * crew.beat
    local due  = member.due
    if due ~= nil and member.hp < due.hp then
        left = math.min(left, due.by - crew.now - math.ceil((due.hp - member.hp) / heal) * crew.beat)
    end
    return left
end

local function short(member)
    return member.due ~= nil and member.hp < member.due.hp
end

local function busy(crew, mob, body)
    for name, member in pairs(crew.members) do
        if member ~= body and member.dead ~= true and field.beside(member, mob) and mob.aims == name then
            return true
        end
    end
    return false
end

local function chased(crew, mob, body, gap)
    local found = nil
    for name, member in pairs(crew.members) do
        if member ~= body and member.dead ~= true then
            local apart = abs(member.x - mob.x) + abs(member.y - mob.y)
            if mob.aims == name then
                return member
            elseif mob.aims == nil and apart < gap then
                found, gap = member, apart
            end
        end
    end
    return found
end

local function strays(crew, mob, body, target, span)
    local kind = hunting.mobs[mob.id]
    if kind ~= nil and kind.attack ~= "AGGRESSIVE" then
        return 0
    end
    local width, map = crew.field.width, crew.field
    local ends       = {}
    local function from(x, y, spent)
        local apart = abs(x - target.x) + abs(y - target.y)
        if apart <= 1 or spent >= span then
            return 0
        end
        local key = y * width + x
        if ends[key] == nil then
            local ways, odds = 0, 0
            for direction = 1, #field.DX do
                local tx, ty, to = field.walk(map, x, y, direction)
                if tx ~= nil and crew.taken[to] == nil and (tx ~= body.x or ty ~= body.y) and abs(tx - target.x) + abs(ty - target.y) < apart then
                    ways, odds = ways + 1, odds + from(tx, ty, spent + mob.period)
                end
            end
            ends[key] = ways > 0 and odds / ways or (abs(x - body.x) + abs(y - body.y) <= 1 and 1 or 0)
        end
        return ends[key]
    end
    return from(mob.x, mob.y, 0)
end

local function arriving(crew, body, span)
    local count = 0
    for _, mob in pairs(crew.mobs) do
        local gap = abs(mob.x - body.x) + abs(mob.y - body.y)
        if gap > 1 and abs(mob.x - body.x) <= combat.sight.x and abs(mob.y - body.y) <= combat.sight.y then
            local target = chased(crew, mob, body, gap)
            if target ~= nil then
                count = count + strays(crew, mob, body, target, span)
            elseif (gap - 1) * mob.period < span then
                count = count + 1
            end
        end
    end
    return count
end

M.raised = {}

function M.refuel(crew, body)
    local me, order            = crew.members[body.name], crew.orders[body.name]
    local raise, steady, charge = order.raise, order.steady, order.charge
    if crew.wiped ~= true or raise == nil or steady == nil or charge == nil or me.mp - raise.mp < 0 then
        return math.huge
    end
    local left, tries = me.mp - raise.mp, 1 / charge.chance
    if left >= tries * charge.mp then
        return tries * crew.beat
    elseif me.buried == nil then
        return math.huge
    end
    return (abs(body.x - me.buried.x) + abs(body.y - me.buried.y)) * crew.pace + tries * 2 * crew.beat
end

function M.dooms(crew, body, mend, raiser)
    local need = crew.orders[body.name].blow - combat.penalty.revive_hp
    if need < 0 then
        return 0
    end
    local now   = crew.now
    local known = M.raised[raiser or body.name] or {}
    local lands = known.lands or crew.beat
    local lull  = 0
    if mend <= 0 and (raiser or body.name) == body.name then
        local fuel = M.refuel(crew, body)
        if fuel < math.huge then
            mend, lull = crew.orders[body.name].steady.hp, fuel
        end
    end
    local span = mend > 0 and math.max(lands + lull + crew.beat + math.ceil(need / mend) * crew.beat + crew.margin, known.stands or 0) or math.huge
    local blows = 0
    for _, mob in pairs(crew.mobs) do
        local gap    = abs(mob.x - body.x) + abs(mob.y - body.y)
        local strike = mob.acted + mob.period
        if gap <= 1 then
            strike = math.max(strike, mob.still or 0, now)
            if strike < now + lands then
                strike = strike + math.ceil((now + lands - strike) / mob.period) * mob.period
            end
            if busy(crew, mob, body) == false and strike < now + span then
                blows = blows + 1
            end
        end
    end
    return blows + arriving(crew, body, span)
end

local function besetting(crew, body)
    local found, cycle, hurt = {}, 0, 0
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - body.x) + abs(mob.y - body.y) <= 1 then
            cycle = math.max(cycle, mob.period)
            if busy(crew, mob, body) == false then
                found[#found + 1] = mob
                hurt              = hurt + crew.orders[body.name].blow / mob.period
            end
        end
    end
    return found, cycle, hurt
end

local function tending(crew, body)
    local found, mend = {}, 0
    for _, name in ipairs(crew.menders) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer ~= body and state.present(healer) and healer.bottled == nil and field.sees(crew.field, healer.x, healer.y, body.x, body.y) then
            found[#found + 1] = healer
            mend              = mend + plan.steady.hp * tactics.share(crew, healer, plan) / crew.beat
        end
    end
    return found, mend
end

local function braced(crew, body, raiser, healers, at)
    local need  = crew.orders[body.name].blow - combat.penalty.revive_hp
    local lands = at + ((M.raised[raiser] or {}).lands or crew.margin)
    local heals = {}
    for _, healer in ipairs(healers) do
        local plan  = crew.orders[healer.name]
        local mp    = healer.mp - (healer.name == raiser and plan.raise.mp or 0)
        local first = math.max(healer.name == raiser and at + crew.beat or healer.casting or 0, lands)
        for turn = 1, math.min(math.ceil(need / plan.steady.hp), mp // plan.steady.mp) do
            heals[#heals + 1] = { at = first + (turn - 1) * crew.beat, hp = plan.steady.hp }
        end
    end
    table.sort(heals, function(a, b)
        return a.at < b.at
    end)
    for _, heal in ipairs(heals) do
        need = need - heal.hp
        if need <= 0 then
            return lands, heal.at + crew.margin
        end
    end
    return lands, math.huge
end

local function risked(crew, body, raiser, healers, mobs, at)
    local lands, stands = braced(crew, body, raiser, healers, at)
    if stands == math.huge then
        return math.huge
    end
    local blows = 0
    for _, mob in ipairs(mobs) do
        local strike = math.max(mob.acted + mob.period, mob.still or 0, crew.now)
        if strike < lands then
            strike = strike + math.ceil((lands - strike) / mob.period) * mob.period
        end
        if strike < stands then
            blows = blows + 1 + (stands - strike) // mob.period
        end
    end
    return blows + arriving(crew, body, stands - at)
end

local function chanced(crew, body, raiser)
    local mobs, cycle, hurt = besetting(crew, body)
    body.shut               = body.shut or crew.now
    local yields = crew.rising ~= nil and crew.rising[body.name] == body.name and raiser ~= body.name
    if crew.now - body.shut < cycle + (yields and crew.beat * 2 or 0) then
        return false
    end
    local healers, mend = tending(crew, body)
    if mend < hurt then
        return false
    end
    local blows = risked(crew, body, raiser, healers, mobs, crew.now)
    if blows == math.huge then
        return false
    end
    local lands = (M.raised[raiser] or {}).lands or crew.margin
    for _, mob in ipairs(mobs) do
        local wait = mob.acted + 1 - lands - crew.now
        wait       = wait + math.ceil(-wait / mob.period) * mob.period
        if risked(crew, body, raiser, healers, mobs, crew.now + wait) < blows then
            return false
        end
    end
    return true
end

function M.doomed(crew, body, mend, raiser)
    local held = M.dooms(crew, body, mend, raiser) > 0
    if held == false or require("crew.legs").rise(crew, body) ~= nil then
        body.shut = nil
        return held
    end
    return chanced(crew, body, raiser or body.name) == false
end

local function timed(crew, me)
    for name, member in pairs(crew.members) do
        if member.dead ~= true then
            member.shut = nil
        end
        local cast = member.raisecast
        if cast ~= nil and cast.by == me.name then
            local known       = M.raised[me.name] or {}
            M.raised[me.name] = known
            if member.dead ~= true and cast.landed == nil then
                cast.landed, known.lands = crew.now, crew.now - cast.at
            end
            if cast.landed ~= nil and (member.dead == true or member.hp > crew.orders[name].blow) then
                known.stands     = member.dead == true and math.max(known.stands or 0, crew.now - cast.at + crew.beat) or crew.now - cast.at
                member.raisecast = nil
            end
        end
    end
end

function M.mending(me, order)
    local steady = order.steady
    return steady ~= nil and me.mp - order.raise.mp >= steady.mp and steady.hp or 0
end

function M.rise(crew, me, order)
    local raise = order.raise
    if raise == nil or crew.rising[me.name] ~= me.name or me.mp < raise.mp or M.doomed(crew, me, M.mending(me, order), me.name) then
        return nil
    end
    return { kind = "cast", spell = raise.spell, target = me.name }
end

local function raising(crew, me, order)
    local raise = order.raise
    local body  = crew.members[crew.raises[me.name]]
    timed(crew, me)
    if raise == nil or body == nil or body.elsewhere ~= nil or me.mp < raise.mp or (body.raising or 0) > crew.now or
        field.sees(crew.field, me.x, me.y, body.x, body.y) == false or M.doomed(crew, body, M.mending(me, order), me.name) then
        return nil
    end
    local window = crew.pace * crew.horizon
    for _, name in ipairs(order.wards or {}) do
        local member = crew.members[name]
        if member ~= nil and member.dead ~= true and member.peril < window and member.max_hp - member.hp >= order.steady.hp and
            field.sees(crew.field, me.x, me.y, member.x, member.y) then
            local plan  = crew.orders[name]
            local flows = tactics.relief(crew, member)
            local after = {}
            for _, flow in ipairs(flows) do
                after[#after + 1] = { at = flow.by == me.name and flow.at + crew.beat or flow.at, every = flow.every, hp = flow.hp, left = flow.left, by = flow.by }
            end
            local risen = crew.orders[body.name]
            if risen.steady ~= nil then
                local charge = risen.charge ~= nil and magic.spells[risen.charge.spell] or nil
                local at     = crew.now + ((M.raised[me.name] or {}).lands or crew.beat) + crew.beat
                if body.mp < risen.steady.mp then
                    at = charge ~= nil and at + crew.beat / charge.chance or math.huge
                end
                if at < math.huge then
                    after[#after + 1] = { at = at, every = crew.beat, hp = risen.steady.hp * combat.duty, left = charge == nil and body.mp // risen.steady.mp or nil, by = body.name }
                end
            end
            local kept   = tactics.lasts(crew, member, plan, member.hp, member.facing, flows)
            local raised = tactics.lasts(crew, member, plan, member.hp, member.facing, after)
            if raised < kept or (raised == kept and kept < math.huge) then
                return nil
            end
        end
    end
    body.raising   = crew.now + crew.beat * 2
    body.raisecast = body.raisecast or { by = me.name, at = crew.now }
    return { kind = "cast", spell = raise.spell, target = body.name }
end

local function blow(crew, mob, mark)
    local best = 0
    for name, member in pairs(crew.members) do
        local plan = crew.orders[name]
        if state.present(member) and plan ~= nil then
            local hits = { member.swing or 0 }
            if plan.strike ~= nil then
                hits[#hits + 1] = tactics.power(crew, member, plan.strike.damage)
            end
            if plan.draw ~= nil and type(plan.draw.damage) == "number" then
                hits[#hits + 1] = tactics.power(crew, member, plan.draw.damage)
            end
            for _, nuke in ipairs(plan.nukes or {}) do
                hits[#hits + 1] = tactics.power(crew, member, nuke.damage)
            end
            for _, hit in ipairs(hits) do
                best = math.max(best, tactics.harm(crew, mob, hit, nil, mark))
            end
        end
    end
    return best
end

function M.stake(crew, me, order)
    local stake = me.stake
    if stake ~= nil and stake.at == crew.now and stake.x == me.x and stake.y == me.y then
        return stake
    end
    stake         = { at = crew.now, x = me.x, y = me.y, delay = 0, fuel = 0, near = 0 }
    me.stake      = stake
    local menders = math.max(1, #crew.menders)
    local blows   = 0
    for name, member in pairs(crew.members) do
        local strike = (crew.orders[name] or {}).strike
        if member ~= me and state.present(member) then
            local close = crew.bents[member.name].near
            if stake.holder == nil or close > stake.near or (close == stake.near and name < stake.holder.name) then
                stake.holder, stake.near = member, close
            end
            stake.fuel = math.max(stake.fuel, #crew.menders > 0 and strike ~= nil and strike.rate or 0)
        end
        if order.steady ~= nil and strike ~= nil and state.present(member) and (member == me or field.sees(crew.field, me.x, me.y, member.x, member.y)) then
            local touched = false
            for _, mob in pairs(crew.mobs) do
                if field.beside(mob, member) then
                    touched = true
                    if math.max(mob.acted + mob.period, crew.now, mob.still or 0) < crew.now + crew.beat then
                        blows = blows + tactics.bear(crew, member, mob.damage or 0) * strike.rate
                    end
                end
            end
            if touched and member ~= me and member.mp >= strike.mp and (member.ready[strike.spell] or 0) < crew.now + crew.beat then
                local spent = member.hp * strike.cost
                local short = (spent - member.hp) * strike.rate
                for _, mob in pairs(crew.mobs) do
                    short = short + (tactics.hunted(crew, mob) and mob.hp or 0)
                end
                stake.delay = stake.delay + math.max(0, math.min(spent / menders * strike.rate, order.steady.hp * strike.rate, short))
            end
        end
    end
    stake.delay = stake.delay + blows / menders
    return stake
end

local function covers(me, nuke, mob, other)
    local dx, dy = abs(other.x - me.x), abs(other.y - me.y)
    if nuke.shape == "one" then
        return other == mob
    elseif nuke.shape == "spot" then
        return mob ~= nil and abs(other.x - mob.x) + abs(other.y - mob.y) <= 1
    elseif nuke.shape == "cross" then
        return dx + dy == 1
    elseif nuke.shape == "box" then
        return dx <= nuke.box.x and dy <= nuke.box.y
    else
        return dx <= combat.sight.x and dy <= combat.sight.y
    end
end

function M.holder(crew, me, mob, stake)
    local top    = crew.members[tactics.aggro(crew, mob.oid) or mob.aims or false]
    local holder = top ~= nil and top ~= me and state.present(top) and top or stake.holder
    return holder ~= nil and crew.bents[holder.name].near > crew.bents[me.name].near and holder or nil
end

function M.risk(crew, me, damage, mob, holder, stake)
    local dealt = mob.dealt or {}
    local rate  = field.beside(mob, me) and combat.switch.melee or combat.switch.ranged
    local spare = (dealt[holder.name] or 0) * rate - (dealt[me.name] or 0)
    if spare >= mob.hp or tactics.aggro(crew, mob.oid) == me.name then
        return 0
    end
    local own   = (crew.orders[me.name] or {}).strike
    local apart = abs(holder.x - me.x) + abs(holder.y - me.y) - abs(holder.x - mob.x) - abs(holder.y - mob.y)
    local loss  = math.max(0, apart) * crew.pace * (crew.bents[holder.name].near - crew.bents[me.name].near) +
        tactics.bear(crew, me, mob.damage or 0) * math.max(0, stake.fuel - (own ~= nil and own.rate or 0))
    return spare > damage and loss * damage / spare or loss
end

function M.finish(crew, me, mob, holder, stake)
    if holder ~= nil then
        return tactics.harm(crew, mob, crew.powers[holder.name].total * crew.beat), mob.hp / tactics.force(crew)
    end
    local order = crew.orders[me.name]
    if order.charge == nil then
        return nil
    end
    if stake.mains == nil then
        local full  = setmetatable({ mp = me.max_mp }, { __index = me })
        stake.mains = {}
        stake.queue = 0
        stake.busy  = crew.beat * (2 + 1 / order.charge.chance + (order.curse ~= nil and 1 or 0) + (order.poisons ~= nil and 1 or 0))
        local held  = 0
        for _, nuke in ipairs(order.casts) do
            stake.mains[#stake.mains + 1] = {
                nuke = nuke,
                damage = tactics.power(crew, full, nuke.damage),
                every = math.max(crew.beat, tactics.amount(nuke.delay, me) * 1000)
            }
        end
        for _, other in pairs(crew.mobs) do
            if tactics.hunted(crew, other) and field.sees(crew.field, me.x, me.y, other.x, other.y) then
                stake.queue = stake.queue + 1
                held        = held + (order.stun ~= nil and tactics.yields(other, order.stun.spell) or 0)
            end
        end
        if order.stun ~= nil then
            stake.busy = stake.busy + crew.beat * (stake.queue > 0 and held / stake.queue or 1)
        end
    end
    stake.ends = stake.ends or {}
    local ends = stake.ends[mob]
    if ends == nil then
        local best = 0
        ends       = {}
        for _, main in ipairs(stake.mains) do
            local blow = (main.nuke.limit == nil or (mob.max_hp or mob.hp) <= main.nuke.limit) and tactics.harm(crew, mob, main.damage, main.nuke.spell) or 0
            local rate = math.min(blow, mob.max_hp or mob.hp) / main.every
            if rate > best then
                best = rate
                ends = main.every > crew.beat and {
                    act = blow,
                    nuke = main.nuke,
                    time = math.max(0, (me.ready[main.nuke.spell] or 0) - crew.now) + math.max(0, stake.queue * math.ceil(mob.hp / blow) - 1) * math.max(0, main.every - stake.busy)
                } or {}
            end
        end
        stake.ends[mob] = ends
    end
    return ends.act, ends.time
end

function M.fills(crew, me, order)
    local ends = next(crew.mobs) ~= nil and #order.casts > 0 and M.stake(crew, me, order).ends or {}
    local idle = false
    for mob, last in pairs(ends) do
        if last.act ~= nil then
            local blow = tactics.harm(crew, mob, tactics.power(crew, me, last.nuke.damage), last.nuke.spell)
            if blow <= 0 or math.ceil(mob.hp / blow) > math.ceil(mob.hp / last.act) then
                return true
            end
            idle = true
        end
    end
    return idle == false
end

function M.saves(mob, hit, speed, act, time)
    local mine = math.max(hit, speed * time)
    return hit >= mob.hp or math.ceil((mob.hp - mine) / act) < math.ceil(mob.hp / act)
end

function M.gain(crew, me, nuke, mob, stake)
    local every      = nuke.every or math.max(crew.beat, tactics.amount(nuke.delay, me) * 1000)
    local gain, loss = 0, 0
    for _, other in pairs(nuke.shape == "one" and { mob } or crew.mobs) do
        if covers(me, nuke, mob, other) and tactics.hunted(crew, other) and (nuke.limit == nil or (other.max_hp or other.hp) <= nuke.limit) then
            local damage    = tactics.power(crew, me, nuke.damage, other)
            local hit       = math.min(tactics.harm(crew, other, damage, nuke.spell), other.hp)
            local holder    = M.holder(crew, me, other, stake)
            local act, time = M.finish(crew, me, other, holder, stake)
            gain            = gain + ((act == nil or M.saves(other, hit, hit / every, act, time)) and hit or 0)
            loss            = loss + (holder ~= nil and hit < other.hp and M.risk(crew, me, damage, other, holder, stake) or 0)
        end
    end
    return gain > 0 and gain - loss or 0
end

local function bolts(crew, me, order)
    local best, rate, late = 0, 0, 0
    if next(crew.mobs) == nil or #order.casts == 0 then
        return best, rate, late
    end
    local stake = M.stake(crew, me, order)
    if stake.mp == me.mp then
        return stake.best, stake.rate, stake.late
    end
    for _, nuke in ipairs(order.casts) do
        local cost   = tactics.amount(nuke.mp, me)
        local damage = tactics.power(crew, me, nuke.damage)
        if (nuke.shape == "one" or nuke.shape == "spot") and damage > stake.delay and (me.ready[nuke.spell] or 0) <= crew.now and cost > 0 and me.mp >= cost then
            local gain = 0
            for _, mob in pairs(crew.mobs) do
                if gain < damage - stake.delay then
                    gain = math.max(gain, math.min(damage, M.gain(crew, me, nuke, mob, stake)) - stake.delay)
                end
            end
            if gain > 0 then
                local every = tactics.amount(nuke.delay, me) * 1000
                best        = math.max(best, damage)
                rate        = math.max(rate, damage / cost)
                late        = math.max(late, every > crew.beat and damage * crew.beat / every or damage)
            end
        end
    end
    stake.mp, stake.best, stake.rate, stake.late = me.mp, best, rate, late
    return best, rate, late
end

local function spared(crew, lead, mob, curse, shot)
    local bare = blow(crew, mob)
    local open = blow(crew, mob, { defense = curse.gain })
    local kept = tactics.outlives(crew, lead, mob, curse.spell)
    return open > 0 and (bare <= 0 or math.ceil(mob.hp / bare) > math.ceil(mob.hp / open)) and kept * (1 - bare / open) >= shot
end

local function hex(crew, me, lead, curse)
    if curse == nil or lead == nil or lead.dead == true or lead.elsewhere ~= nil or tactics.dying(crew, lead) or curse.gain < crew.curse or me.mp < curse.mp then
        return nil
    end
    local casters, mine = hexers(crew), false
    for _, caster in ipairs(casters) do
        mine = mine or caster == me
    end
    if mine == false then
        return nil
    end
    for _, name in ipairs(crew.menders) do
        if crew.members[name].dead ~= true and crew.members[name].elsewhere == nil and tactics.dying(crew, crew.members[name]) then
            return nil
        end
    end
    local shot       = nil
    local rents      = M.rents(crew, crew.blast ~= nil and crew.blast.mana or nil)
    local pick, near = nil, nil
    for _, mob in pairs(crew.mobs) do
        local apart = abs(mob.x - lead.x) + abs(mob.y - lead.y)
        if mob.cursed ~= true and tactics.pending(crew, mob, curse.spell) == false and tactics.hunted(crew, mob) and (pick == nil or apart < near or (apart == near and mob.oid < pick.oid)) then
            local owner = hexer(crew, casters, mob)
            if owner == me and shot == nil then
                local _, _, late = bolts(crew, me, crew.orders[me.name])
                shot             = late + M.stake(crew, me, crew.orders[me.name]).delay
            end
            if owner == me and (spared(crew, lead, mob, curse, shot) or (rents ~= nil and rents.mobs[mob.oid] ~= nil and rents.worth >= shot)) then
                pick, near = mob, apart
            end
        end
    end
    if pick == nil then
        return nil
    end
    tactics.casting(crew, me, pick, curse.spell)
    return { kind = "cast", spell = curse.spell, prey = pick.oid }
end

local function owner(crew, me, mob, kind, spell)
    local casters, names = {}, {}
    for name in pairs(crew.members) do
        names[#names + 1] = name
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local other, plan = crew.members[name], crew.orders[name]
        local known = nil
        for _, entry in ipairs(plan ~= nil and plan[kind] or {}) do
            known = entry.spell == spell and entry or known
        end
        if known ~= nil and state.present(other) and other.mp >= known.mp and
            field.sees(crew.field, other.x, other.y, mob.x, mob.y) then
            casters[#casters + 1] = other
        end
    end
    return #casters > 0 and casters[mob.oid % #casters + 1] == me
end

function M.hits(crew, me, nuke, mob)
    local total = 0
    for _, other in pairs(nuke.shape == "one" and { mob } or crew.mobs) do
        if covers(me, nuke, mob, other) and tactics.hunted(crew, other) and (nuke.limit == nil or (other.max_hp or other.hp) <= nuke.limit) then
            total = total + math.min(tactics.harm(crew, other, tactics.power(crew, me, nuke.damage, other), nuke.spell), other.hp)
        end
    end
    return total
end

local stilled = tactics.stilled

local function caster(crew, kind)
    local names = {}
    for name in pairs(crew.members) do
        names[#names + 1] = name
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local member, own = crew.members[name], (crew.orders[name] or {})[kind]
        if own ~= nil and state.present(member) and member.mp >= own.mp and ready(crew, member, own.spell) then
            return name
        end
    end
    return nil
end

local function count(crew, kind)
    local total = 0
    for name, member in pairs(crew.members) do
        local own = (crew.orders[name] or {})[kind]
        if own ~= nil and state.present(member) and member.mp >= own.mp then
            total = total + 1
        end
    end
    return total
end

function M.hush(crew, me, order)
    local hush = order.hush
    if hush == nil or caster(crew, "hush") ~= me.name then
        return nil
    end
    local open = 0
    for _, mob in pairs(crew.mobs) do
        if mob.cursed ~= true and tactics.hunted(crew, mob) and abs(mob.x - me.x) <= hush.reach.x and abs(mob.y - me.y) <= hush.reach.y then
            open = open + 1
        end
    end
    local hexers = count(crew, "curse")
    local span   = hexers > 0 and math.ceil(open / hexers) * crew.beat or math.huge
    if open < crew.catch or tactics.endures(crew) >= span then
        return nil
    end
    return tactics.sweeping(crew, me, hush.spell)
end

function M.snare(crew, me, order)
    local snare = order.snare
    if snare == nil or caster(crew, "snare") ~= me.name then
        return nil
    end
    local window, beset = crew.pace * crew.horizon, {}
    for _, member in pairs(crew.members) do
        local last = math.min(member.peril or math.huge, member.verge or math.huge)
        if state.present(member) and (last <= window or (member.cornered or 0) > 0) then
            local held, covered = 0, true
            for _, mob in pairs(crew.mobs) do
                if field.beside(mob, member) and tactics.grips(crew, mob, snare.spell) > 0 then
                    held    = held + 1
                    covered = covered and abs(mob.x - me.x) <= snare.reach.x and abs(mob.y - me.y) <= snare.reach.y
                end
            end
            if held > 0 then
                beset[#beset + 1] = { last = last, held = held, covered = covered }
            end
        end
    end
    table.sort(beset, function(a, b)
        return a.last < b.last
    end)
    local stunners, casts = count(crew, "stun"), 0
    for _, one in ipairs(beset) do
        casts = casts + one.held
        if one.covered and (stunners == 0 or math.ceil(casts / stunners) * crew.beat > one.last) then
            return tactics.sweeping(crew, me, snare.spell)
        end
    end
    return nil
end

function M.stun(crew, me, order)
    local now, window = crew.now, crew.pace * crew.horizon
    local stun        = order.stun
    if stun ~= nil and me.mp >= stun.mp then
        local pick, due, whom = nil, nil, nil
        for _, member in pairs(crew.members) do
            if state.present(member) and (tactics.dying(crew, member) or (member.cornered or 0) > 0) then
                for _, mob in pairs(crew.mobs) do
                    local soon = (mob.acted or now) + (mob.period or crew.pace)
                    if field.beside(mob, member) and tactics.grips(crew, mob, stun.spell) > 0 and
                        field.sees(crew.field, me.x, me.y, mob.x, mob.y) and (pick == nil or soon < due) then
                        pick, due, whom = mob, soon, member
                    end
                end
            end
        end
        local steady = order.steady
        local plan   = whom ~= nil and crew.orders[whom.name] or nil
        if plan ~= nil and steady ~= nil and me.mp >= steady.mp and whom.hp < whom.max_hp and (whom == me or field.sees(crew.field, me.x, me.y, whom.x, whom.y)) then
            local after = {}
            for _, flow in ipairs(tactics.relief(crew, whom)) do
                after[#after + 1] = { at = flow.by == me.name and flow.at + crew.beat or flow.at, every = flow.every, hp = flow.hp, left = flow.left, by = flow.by }
            end
            local healed  = tactics.lasts(crew, whom, plan, whom.hp + tactics.amount(steady.hp, me), whom.facing, after)
            local still   = pick.still
            pick.still    = now + stun.time
            local stunned = tactics.lasts(crew, whom, plan, whom.hp, whom.facing, after)
            pick.still    = still
            if healed > stunned then
                pick = nil
            end
        end
        if pick ~= nil then
            tactics.casting(crew, me, pick, stun.spell)
            return { kind = "cast", spell = stun.spell, prey = pick.oid }
        end
    end
    return nil
end

function M.dosed(crew, poison, mob)
    local rate  = (crew.harm or 0) / math.max(crew.fought or 0, crew.pace)
    local life  = rate > 0 and mob.hp / rate or poison.time
    local ticks = math.floor(math.min(life, poison.time) / (magic.buff_tick * 1000))
    local dose  = math.min((mob.max_hp or mob.hp) * poison.dot // 1, poison.cap or math.huge)
    return math.max(0, math.min(ticks * dose, mob.hp - poison.floor))
end

local function repays(crew, me, order)
    if order.charge ~= nil then
        return true
    end
    local steady = order.steady
    local heal   = tactics.amount(steady.hp, me)
    local purse  = me.mp
    for item, count in pairs(me.stock) do
        purse = purse + count * ((supplies[item] or {}).mp or 0)
    end
    return heal / me.max_hp > steady.mp / purse
end

function M.remedy(crew, me, order)
    local steady, tonic = order.steady, order.tonic
    local small         = { kind = "cast", spell = steady.spell, target = me.name, amount = tactics.amount(steady.hp, me) }
    if tonic == nil or me.max_mp < tonic.mp then
        return small
    end
    local lack  = me.max_hp - me.hp
    local worth = tactics.restores(crew, me, order, tonic, lack, math.huge)
    if worth <= tactics.restores(crew, me, order, steady, lack, math.huge) then
        return small
    end
    for _, name in ipairs(crew.menders) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer ~= me and state.present(healer) and field.sees(crew.field, healer.x, healer.y, me.x, me.y) and tactics.restores(crew, healer, plan, plan.steady, lack, math.huge) >= worth then
            return small
        end
    end
    if me.mp >= tonic.mp then
        return { kind = "cast", spell = tonic.spell }
    elseif order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
        return { kind = "drink", item = order.drink }
    end
    return small
end

function M.dread(crew, me, heal)
    if me.hp >= me.max_hp or (tactics.harried(crew, me) == false and #tactics.swings(crew, me, crew.now + crew.pace * crew.horizon) == 0) then
        return 0
    end
    local risk = tactics.succumbs(crew, me, 0, me.hp, crew.now, false)
    if risk <= 0 then
        return 0
    end
    local best = 0
    for heals = 1, math.ceil((me.max_hp - me.hp) / heal) do
        if risk / heals <= best then
            break
        end
        best = math.max(best, (risk - tactics.succumbs(crew, me, 0, math.min(me.max_hp, me.hp + heals * heal), crew.now, false)) / heals)
    end
    return best * M.ruin(crew, me)
end

function M.defer(crew, me, heal)
    local waits = tactics.succumbs(crew, me, heal, me.hp, crew.now, false)
    local risk  = waits > 0 and waits - tactics.succumbs(crew, me, heal, math.min(me.max_hp, me.hp + heal), crew.now, false) or 0
    return math.max(0, risk) * M.ruin(crew, me)
end

function M.salve(crew, me, order)
    local steady = order.steady
    if steady == nil or me.mp < steady.mp then
        return nil, 0
    end
    local heal               = tactics.amount(steady.hp, me)
    local window             = crew.pace * crew.horizon
    local pick, worth, spare = nil, 0, nil
    local owed, tight        = nil, nil
    local names              = {}
    for name in pairs(crew.members) do
        names[#names + 1] = name
    end
    table.sort(names)
    local own = repays(crew, me, order)
    for _, name in ipairs(names) do
        local member = crew.members[name]
        if state.present(member) and member.hp < member.max_hp and (member ~= me or own) and (member == me or field.sees(crew.field, me.x, me.y, member.x, member.y)) then
            local plan = crew.orders[name]
            local left = math.min(member.peril or math.huge, member.verge or math.huge)
            if left <= window and (member ~= me or order.strike == nil or #tactics.relief(crew, me) == 0) then
                local slack = lax(crew, member, heal)
                if worth < math.huge or slack < spare or (slack == spare and member.hp < pick.hp) then
                    pick, worth, spare = member, math.huge, slack
                end
            elseif worth < math.huge then
                local slack = order.strike == nil and short(member) and lax(crew, member, heal) or nil
                if slack ~= nil and (owed == nil or slack < tight) then
                    owed, tight = member, slack
                end
                local strike = plan ~= nil and plan.strike or nil
                local whole  = member.max_hp - member.hp >= heal
                local fuel   = whole and strike ~= nil and heal * strike.rate * (member == me and strike.cost or 1) or 0
                if fuel > worth or (fuel == worth and fuel > 0 and pick ~= nil and member.hp < pick.hp) or (pick == nil and next(crew.mobs) == nil and whole) then
                    pick, worth = member, fuel
                end
            end
        end
    end
    if owed ~= nil and worth < math.huge and (pick == nil or tight < lax(crew, pick, heal)) then
        pick, worth = owed, math.huge
    end
    if own and worth < math.huge then
        local relief = M.dread(crew, me, heal)
        relief       = relief > worth and worth > 0 and M.defer(crew, me, heal) or relief
        if relief > worth then
            pick, worth = me, relief
        end
    end
    if pick == nil then
        return nil, 0
    end
    return pick == me and M.remedy(crew, me, order) or { kind = "cast", spell = steady.spell, target = pick.name, amount = heal }, worth
end

function M.mend(crew, me, order)
    local steady = order.steady
    if steady ~= nil and me.mp >= steady.mp and me.max_hp - me.hp >= steady.hp and repays(crew, me, order) then
        return M.remedy(crew, me, order)
    end
    return nil
end

function M.thrift(crew, me, order)
    local rated, best = order.rated, nil
    if rated == nil then
        return 0
    end
    for _, mob in pairs(crew.mobs) do
        if tactics.hunted(crew, mob) and field.sees(crew.field, me.x, me.y, mob.x, mob.y) then
            best = math.max(best or 0, math.min(tactics.harm(crew, mob, tactics.power(crew, me, rated.damage), rated.spell), mob.hp))
        end
    end
    return (best or tactics.power(crew, me, rated.damage)) / rated.mp
end

function M.subdue(crew, me, order, shots, rest, least)
    local stun = order.stun
    if stun == nil or me.mp < stun.mp then
        return nil, rest
    end
    local prey, most = nil, rest
    for _, shot in ipairs(shots) do
        local held, open = {}, {}
        for _, mob in pairs(crew.mobs) do
            if mob.aims ~= false and shot.felled[mob] == nil and tactics.grips(crew, mob, stun.spell) > 0 and
                field.sees(crew.field, me.x, me.y, mob.x, mob.y) then
                held[mob]       = true
                open[#open + 1] = mob
            end
        end
        table.sort(open, function(a, b)
            return a.oid < b.oid
        end)
        if #open > 0 and shot.gain - shot.toll(held) - math.max(shot.net, rest) > most then
            held = {}
            local lead
            for count = 1, #open do
                local pick, low, slot = nil, nil, nil
                for index, mob in ipairs(open) do
                    held[mob]  = true
                    local toll = shot.toll(held)
                    held[mob]  = nil
                    if low == nil or toll < low then
                        pick, low, slot = mob, toll, index
                    end
                end
                held[pick]  = true
                lead        = lead or pick
                local net   = shot.gain - low
                local value = (net - math.max(shot.net, rest)) / count
                if net >= least and value > most then
                    prey, most = lead, value
                end
                if low <= 0 or (shot.gain - math.max(shot.net, rest)) / (count + 1) <= most then
                    break
                end
                table.remove(open, slot)
            end
        end
    end
    return prey, most
end

function M.conjure(crew, me, order, spare, floor)
    local now    = crew.now
    local lead   = crew.lead ~= nil and crew.members[crew.lead] or me
    local cast   = order.charge ~= nil
    local usable = {}
    local total  = 0
    for _ in pairs((#order.casts > 0 or order.poisons ~= nil) and crew.mobs or {}) do
        total = total + 1
    end
    if total == 0 or spare == math.huge or order.bereft == true then
        return nil, 0, 0
    end
    local stake = M.stake(crew, me, order)
    for _, nuke in ipairs(order.casts) do
        local cost = tactics.amount(nuke.mp, me)
        if (me.ready[nuke.spell] or 0) <= now and cost > 0 and me.mp >= cost and me.mp - cost >= spare then
            local damage = tactics.power(crew, me, nuke.damage)
            local most   = damage * (nuke.shape == "one" and 1 or total) - stake.delay
            if (cast and most or most / cost) > floor then
                usable[#usable + 1] = { nuke = nuke, cost = cost, damage = damage }
            end
        end
    end
    local function sees(target)
        return target == nil or field.sees(crew.field, me.x, me.y, target.x, target.y)
    end
    local dosed, prey, most = nil, nil, 0
    local calm              = true
    for _, member in pairs(order.poisons ~= nil and crew.members or {}) do
        calm = calm and (state.present(member) == false or tactics.dying(crew, member) == false)
    end
    for _, poison in ipairs(calm and order.poisons or {}) do
        if (me.ready[poison.spell] or 0) <= now and me.mp >= poison.mp + spare then
            for _, mob in pairs(crew.mobs) do
                local worth = tactics.hunted(crew, mob) and tactics.hexed(crew, mob, poison.spell) == false and sees(mob) and
                    owner(crew, me, mob, "poisons", poison.spell) and M.dosed(crew, poison, mob) or 0
                local rival = 0
                for _, option in ipairs(usable) do
                    rival = math.max(rival, tactics.harm(crew, mob, option.damage, option.nuke.spell))
                end
                local apart = abs(mob.x - lead.x) + abs(mob.y - lead.y)
                if rival < mob.hp and (worth > most or (worth == most and prey ~= nil and apart < abs(prey.x - lead.x) + abs(prey.y - lead.y))) then
                    dosed, prey, most = poison, mob, worth
                end
            end
        end
    end
    if dosed ~= nil and (cast and most or most / dosed.mp) > floor then
        return function()
            tactics.poisoning(crew, me, prey, dosed.spell)
            return { kind = "cast", spell = dosed.spell, prey = prey.oid }
        end, most, dosed.mp
    end
    local best, aim, at, gain, paid = nil, nil, floor, 0, 0
    local due                       = nil
    local shots                     = {}
    local thrift                    = #usable > 0 and M.thrift(crew, me, order) or 0
    for _, option in ipairs(usable) do
        local nuke      = option.nuke
        local targets   = (nuke.shape == "one" or nuke.shape == "spot") and crew.mobs or { false }
        local top, mark = nil, nil
        local spent     = me.mp - option.cost
        local whole     = tactics.harried(crew, me) and M.wake(crew, me, order, me.hp, spent) or 0
        local function falls(target)
            local felled = {}
            for _, other in pairs(whole > 0 and crew.mobs or {}) do
                if covers(me, nuke, target, other) and tactics.harm(crew, other, tactics.power(crew, me, nuke.damage, other), nuke.spell) >= other.hp then
                    felled[other] = true
                end
            end
            return felled
        end
        local function toll(target, felled, held)
            felled     = felled or falls(target)
            local risk = next(felled) == nil and held == nil and whole or M.wake(crew, me, order, me.hp, spent, function(other)
                return felled[other] == true or (held ~= nil and held[other] == true)
            end)
            return risk > 0 and risk * M.ruin(crew, me) or 0
        end
        local shot = nil
        for _, mob in pairs(targets) do
            local target = mob or nil
            local hits   = sees(target) and M.hits(crew, me, nuke, target) or 0
            if hits > (top or 0) then
                local felled = falls(target)
                local gained = M.gain(crew, me, nuke, target, stake) - stake.delay
                hits         = gained - toll(target, felled)
                if whole > 0 and gained > 0 and (shot == nil or hits > shot.net) then
                    shot = {
                        gain = gained,
                        net = hits,
                        felled = felled,
                        toll = function(held)
                            return toll(target, felled, held)
                        end
                    }
                end
            end
            if sees(target) and (top == nil or hits > top) then
                top, mark = hits, target
            end
        end
        shots[#shots + 1] = shot
        local value       = cast and (top or 0) or (top or 0) / option.cost
        if value >= thrift and (value > at or (value == at and best ~= nil and best.shape == "cross" and nuke.shape ~= "cross")) then
            best, aim, at, gain, paid, due = nuke, mark, value, top, option.cost, toll
        end
    end
    local pinned, relief = M.subdue(crew, me, order, shots, at, thrift)
    if pinned ~= nil then
        return function()
            tactics.casting(crew, me, pinned, order.stun.spell)
            return { kind = "cast", spell = order.stun.spell, prey = pinned.oid }
        end, relief, order.stun.mp
    end
    if best == nil then
        return nil, 0, 0
    end
    if best.shape == "one" then
        local shot                = { damage = tactics.power(crew, me, best.damage), spell = best.spell }
        local eased, least, dealt = nil, nil, nil
        local scout               = {}
        for _, mob in pairs(crew.mobs) do
            if tactics.hunted(crew, mob) and sees(mob) and (best.limit == nil or (mob.max_hp or mob.hp) <= best.limit) then
                local hit = math.min(tactics.harm(crew, mob, shot.damage, shot.spell), mob.hp)
                if mob == aim or M.gain(crew, me, best, mob, stake) - stake.delay - due(mob) > 0 then
                    local ease, casts = M.eased(crew, me, shot, mob, scout)
                    if eased == nil or ease > eased or (ease == eased and (casts < least or (casts == least and (hit > dealt or (hit == dealt and mob.oid < aim.oid))))) then
                        aim, eased, least, dealt = mob, ease, casts, hit
                    end
                end
            end
        end
    end
    return function()
        for _, mob in pairs(best.shape == "one" and { aim } or crew.mobs) do
            if covers(me, best, aim, mob) and (best.limit == nil or (mob.max_hp or mob.hp) <= best.limit) then
                tactics.deal(crew, mob.oid, me, math.min(tactics.harm(crew, mob, tactics.power(crew, me, best.damage, mob), best.spell), mob.hp))
            end
        end
        return { kind = "cast", spell = best.spell, prey = aim ~= nil and aim.oid or nil }
    end, gain, paid
end

local function ripe(crew, me, order)
    return order.charge ~= nil and tactics.parched(me, order.charge, tactics.urge(crew, me, order.charge))
end

function M.shares(crew, me, order, lead, drink, best)
    local charge, steady, strike = order.charge, order.steady, crew.orders[lead.name].strike
    local due                    = ripe(crew, me, order)
    if charge == nil or steady == nil or strike == nil then
        return charge == nil or due
    end
    local heal    = tactics.amount(steady.hp, me)
    local toll    = math.max(0, math.min(charge.cost, me.hp) - charge.floor)
    local casts   = 2 + me.mp / me.max_mp * (1 / charge.chance + toll / heal)
    local given   = math.min(me.mp, lead.max_mp - lead.mp)
    local saved   = due and given / supplies[drink].mp * crew.beat * crew.powers[lead.name].total or 0
    local strikes = tactics.stifled(crew, lead, crew.orders[lead.name]) and given // strike.mp or 0
    local spent   = due and tactics.displaced(crew, me, order, best) * heal * strike.rate or math.max(heal * strike.rate, best or 0)
    local gained  = saved + strikes * lead.max_hp * (strike.cost or 0) * strike.rate
    return gained >= casts * spent
end

local function weathers(crew, me, order)
    local charge, guard = order.charge, order.guard
    if charge == nil then
        return true
    end
    local toll = math.max(0, math.min(charge.cost, me.hp) - charge.floor)
    local till = crew.now + (2 + 1 / charge.chance) * crew.beat + crew.margin
    return (guard ~= nil and (me.buffs[guard.spell] or 0) >= till) or tactics.stands(crew, me, order, me.hp - toll, nil, nil, { ahead = till, till = till })
end

local function raises(crew, me, order)
    local raise = order.raise
    local body  = crew.members[crew.raises[me.name]]
    return raise ~= nil and me.mp >= raise.mp and body ~= nil and body.elsewhere == nil and M.doomed(crew, body, M.mending(me, order), me.name) == false
end

local function gives(crew, me, order, lead, drink, best)
    return field.sees(crew.field, me.x, me.y, lead.x, lead.y) and math.min(me.mp, (lead.max_mp or 0) - lead.mp) >= supplies[drink].mp and
        raises(crew, me, order) == false and M.shares(crew, me, order, lead, drink, best) and weathers(crew, me, order)
end

function M.pours(crew, me, order, best)
    local drink = order.drink
    local lead  = crew.lead ~= nil and crew.members[crew.lead] or nil
    local plan  = lead ~= nil and crew.orders[lead.name] or nil
    if order.pour == nil or drink == nil or (me.stock[drink] or 0) <= 0 or lead == nil or lead == me or plan == nil or plan.charge ~= nil or lead.dead == true or lead.elsewhere ~= nil or
        (plan.strike ~= nil and plan.strike.drain == true) or gives(crew, me, order, lead, drink, best) == false then
        return nil
    end
    for _, member in pairs(crew.members) do
        if state.present(member) and member.hp < member.max_hp and math.min(member.peril or math.huge, member.verge or member.peril or math.huge) <= crew.pace * crew.horizon then
            return nil
        end
    end
    local due = ripe(crew, me, order)
    for name, other in pairs(crew.members) do
        local theirs = crew.orders[name]
        if other ~= me and state.present(other) and theirs ~= nil and theirs.pour ~= nil then
            local riper  = ripe(crew, other, theirs)
            local keener = riper and due == false
            if riper == due then
                keener = other.mp > me.mp or (other.mp == me.mp and name < me.name)
            end
            if other.pouring == true or
                (keener and theirs.charge ~= nil and (theirs.drink ~= nil or other.dry == false) and gives(crew, other, theirs, lead, theirs.drink or drink)) then
                return nil
            end
        end
    end
    local flows = {}
    for _, flow in ipairs(tactics.relief(crew, lead)) do
        if flow.by ~= me.name then
            flows[#flows + 1] = flow
        end
    end
    if tactics.stands(crew, lead, plan, lead.hp, lead.facing, flows, { dire = true }) == false then
        return nil
    end
    return lead.name
end

function M.pour(crew, me, order, best)
    local target = M.pours(crew, me, order, best)
    if target == nil then
        return nil
    end
    me.pouring = true
    return { kind = "cast", spell = order.pour.spell, target = target }
end

local function lifted(crew, me, spell)
    local ends = math.max(me.buffs[spell] or 0, (me.wanes or {})[spell] or 0)
    return ends == 0 or ends + combat.expiry <= crew.now
end

local function waning(crew, me, spell)
    me.wanes = me.wanes or {}
    if me.buffs[spell] ~= nil then
        me.wanes[spell] = me.buffs[spell]
    elseif (me.wanes[spell] or 0) > crew.now + combat.expiry then
        me.wanes[spell] = nil
    end
end

local function retry(crew, member, spell)
    if lifted(crew, member, spell) then
        return crew.now + crew.pace * crew.horizon
    end
    return math.max(member.wanes[spell] + combat.expiry, crew.now + 2 * crew.beat)
end

function M.earning(crew, me, order)
    local kept = me.earning
    if kept ~= nil and kept.at == crew.now then
        return kept.power
    end
    local whole, count = 0, 0
    for _, mob in pairs(crew.mobs) do
        if tactics.hunted(crew, mob) then
            whole, count = whole + (mob.max_hp or mob.hp), count + 1
        end
    end
    local power = tactics.firepower(crew, me, order, 0, true, count > 0 and whole / count or nil)
    me.earning  = { at = crew.now, power = power }
    return power
end

function M.absence(crew, me, order)
    for name, other in pairs(crew.members) do
        if other ~= me and state.present(other) and tactics.raisable(other, crew.orders[name]) then
            local steady = order.steady
            local heal   = steady ~= nil and tactics.amount(steady.hp, me) or 0
            local casts  = heal > 0 and math.ceil(math.max(0, me.hp - combat.penalty.revive_hp) / heal) or crew.pace * crew.horizon / crew.beat
            return crew.beat * (1 + casts), false
        end
    end
    return combat.absence, true
end

function M.cycle(crew, me, order)
    local full = setmetatable({ mp = me.max_mp }, { __index = me })
    local span = math.huge
    for _, nuke in ipairs(order.casts) do
        local cost = tactics.amount(nuke.mp, full)
        if cost > 0 then
            span = math.min(span, math.max(crew.beat, tactics.amount(nuke.delay, full) * 1000) * math.max(1, me.max_mp / cost))
        end
    end
    return span < math.huge and span or crew.pace * crew.horizon
end

function M.ruin(crew, me)
    local kept = me.ruin
    if kept ~= nil and kept.at == crew.now then
        return kept.worth
    end
    local order        = crew.orders[me.name]
    local away, shared = M.absence(crew, me, order)
    local mine, others = M.earning(crew, me, order), 0
    for name, other in pairs(shared and crew.members or {}) do
        if other ~= me and other.elsewhere == nil and crew.orders[name] ~= nil then
            others = others + M.earning(crew, other, crew.orders[name])
        end
    end
    local worth = (mine + others) * away
    local risk  = M.wake(crew, me, order, me.max_hp, 0)
    if risk > 0 then
        worth = math.min(worth, (mine + others) * M.cycle(crew, me, order) / risk)
    end
    me.ruin = { at = crew.now, worth = worth }
    return worth
end

local function refilled(crew, order, hp, mp)
    local charge = order.charge
    return math.max(math.min(charge.floor, hp), hp - charge.cost), crew.now + crew.beat * ((mp < charge.mp and 1 or 0) + 1 / charge.chance)
end

function M.wake(crew, me, order, hp, mp, spared)
    local charge, steady = order.charge, order.steady
    if charge == nil or steady == nil or mp >= steady.mp or tactics.harried(crew, me) == false then
        return 0
    end
    local left, at = refilled(crew, order, hp, mp)
    return tactics.succumbs(crew, me, tactics.amount(steady.hp, me), left, at, false, spared)
end

function M.footing(crew, me, order)
    local power  = M.earning(crew, me, order)
    local full   = setmetatable({ mp = me.max_mp }, { __index = me })
    local yields = {}
    for _, nuke in ipairs(order.casts) do
        local most = 0
        for _, mob in pairs(magic.spells[nuke.spell].drain == true and crew.mobs or {}) do
            most = tactics.hunted(crew, mob) and math.max(most, math.min(mob.hp, tactics.harm(crew, mob, tactics.power(crew, full, nuke.damage), nuke.spell))) or most
        end
        if most > 0 then
            yields[#yields + 1] = { gain = most, share = most / math.max(crew.beat, tactics.amount(nuke.delay, me) * 1000) / power }
        end
    end
    local slope = nil
    return function(x, y)
        local blind = #yields > 0 and field.blind(crew.field, x, y) or 0
        if blind == 0 then
            return 1
        end
        slope = slope or M.wake(crew, setmetatable({ x = x, y = y }, { __index = me }), order, me.hp, 0, function()
            return true
        end) * M.ruin(crew, me) / blind
        local rate = 1
        for _, yield in ipairs(yields) do
            rate = rate - math.min(1, yield.share) * math.min(1, slope * blind / yield.gain)
        end
        return math.max(0, rate)
    end
end

local function trodden(crew, me, steps, passing)
    local map, spent = crew.field, {}
    local here       = me.y * map.width + me.x
    local function along(key)
        if spent[key] == nil then
            local least, level = nil, steps[key] or 0
            for direction = 1, key ~= here and level > 0 and #field.DX or 0 do
                local _, _, near = field.walk(map, key % map.width, key // map.width, direction)
                if near ~= nil and steps[near] == level - 1 then
                    local cost = along(near) + passing(near, level - 1)
                    least      = math.min(least or cost, cost)
                end
            end
            spent[key] = least or 0
        end
        return spent[key]
    end
    return along
end

function M.jeopardy(crew, me, order)
    local charge, steady = order.charge, order.steady
    local power          = M.earning(crew, me, order)
    if charge == nil or steady == nil or power <= 0 then
        return nil
    end
    local lit = me.lit ~= nil and crew.now - me.lit <= crew.beat and me.hp > charge.floor
    if lit or me.mp >= steady.mp then
        local held = lit and math.max(math.min(charge.floor, me.hp), me.hp - charge.cost) or me.hp
        if held >= charge.cost then
            return nil
        end
        local worth = M.ruin(crew, me) / power
        local heal  = tactics.amount(steady.hp, me)
        local width = crew.field.width
        local view  = tactics.shown(crew, me, heal, held, crew.now)
        local views = {}
        local along = trodden(crew, me, field.flow(crew.field, me.x, me.y, crew.horizon, nil, crew.taken), function(key, level)
            if level == 0 then
                return 0
            end
            views[level] = views[level] or tactics.shown(crew, me, heal, held, crew.now + (level - 1) * crew.pace, nil, crew.pace)
            return views[level](key % width, key // width)
        end)
        local costs = {}
        return function(key)
            costs[key] = costs[key] or worth * (along(key) + view(key % width, key // width))
            return costs[key]
        end
    end
    if me.mp < charge.mp and (order.drink == nil or ((me.stock or {})[order.drink] or 0) <= 0) then
        return nil
    end
    local map, steps = crew.field, field.flow(crew.field, me.x, me.y, crew.horizon, nil, crew.taken)
    local ruin       = M.ruin(crew, me) / power
    local chance     = math.min(1, charge.chance * crew.pace / crew.beat)
    local idle       = me.mp < charge.mp and math.ceil(crew.beat / crew.pace) or 0
    local own        = {}
    local left, at   = refilled(crew, order, me.hp, me.mp)
    local shown      = tactics.shown(crew, me, tactics.amount(steady.hp, me), left, me.mp < charge.mp and at or crew.now, 1 / ruin)
    local function lost(key)
        own[key] = own[key] or ruin * shown(key % map.width, key // map.width)
        return own[key]
    end
    local function open(level)
        return (1 - chance) ^ math.max(0, level - idle)
    end
    local along = trodden(crew, me, steps, function(key, level)
        return (open(level) - open(level + 1)) * lost(key)
    end)
    return function(key)
        return along(key) + open(steps[key] or 0) * lost(key)
    end
end

function M.tops(crew, me, order)
    local blast, charge = crew.blast, order.charge
    if tactics.refills(crew, me, order) == false then
        return false
    end
    local full = setmetatable({ mp = me.max_mp }, { __index = me })
    local out  = magic.spells[blast.spell].damage
    local gain = 0
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - me.x) <= blast.reach.x and abs(mob.y - me.y) <= blast.reach.y then
            gain = gain + math.min(mob.hp, tactics.harm(crew, mob, tactics.power(crew, full, out), blast.spell)) -
                math.min(mob.hp, tactics.harm(crew, mob, tactics.power(crew, me, out), blast.spell))
        end
    end
    local left  = math.max(math.min(charge.floor, me.hp), me.hp - charge.cost)
    local risk  = math.max(0, M.wake(crew, me, order, left, 0) - M.wake(crew, me, order, me.hp, 0))
    local power = M.earning(crew, me, order)
    return gain > risk * M.ruin(crew, me) + crew.beat / charge.chance * power
end

local function longing(crew, me, order)
    local steady = order.steady
    if steady == nil then
        return {}
    end
    local heal, list = tactics.amount(steady.hp, me), {}
    for name, member in pairs(crew.members) do
        if member ~= me and state.present(member) and member.hp < member.max_hp and crew.orders[name] ~= nil and field.sees(crew.field, me.x, me.y, member.x, member.y) then
            local left = math.min(member.peril or math.huge, member.verge or math.huge)
            if left <= crew.pace * crew.horizon or (crew.orders[name].strike ~= nil and member.max_hp - member.hp >= heal) then
                list[#list + 1] = { left = left, ruin = M.ruin(crew, member), power = M.earning(crew, member, crew.orders[name]) }
            end
        end
    end
    return list
end

local function awaited(crew, me, order)
    local steady = order.steady
    if steady == nil then
        return false
    end
    local heal = tactics.amount(steady.hp, me)
    for name, member in pairs(crew.members) do
        if member ~= me and state.present(member) and member.hp < member.max_hp and field.sees(crew.field, me.x, me.y, member.x, member.y) then
            local plan = crew.orders[name]
            local left = math.min(member.peril or math.huge, member.verge or math.huge)
            if left <= crew.pace * crew.horizon or (plan ~= nil and plan.strike ~= nil and member.max_hp - member.hp >= heal) then
                return true
            end
        end
    end
    return false
end

function M.forfeit(crew, me, order, left)
    for name, other in pairs(crew.members) do
        if other ~= me and state.present(other) and tactics.raisable(other, crew.orders[name]) then
            local heal = tactics.amount(order.steady.hp, me)
            return crew.beat * (1 + math.ceil(math.max(0, left - combat.penalty.revive_hp) / heal)) * M.earning(crew, me, order)
        end
    end
    return M.ruin(crew, me)
end

function M.volley(crew, me, order)
    local stake       = M.stake(crew, me, order)
    local pick, worth = nil, 0
    for _, nuke in ipairs(order.casts) do
        local cost = tactics.amount(nuke.mp, me)
        if cost > 0 and me.mp >= cost and (me.ready[nuke.spell] or 0) <= crew.now and (nuke.every or tactics.amount(nuke.delay, me) * 1000) <= crew.beat then
            local gain   = 0
            local damage = nuke.shape == "one" and tactics.power(crew, me, nuke.damage) or nil
            for _, mob in pairs(crew.mobs) do
                if damage == nil or math.min(tactics.harm(crew, mob, damage, nuke.spell), mob.hp) > math.max(gain, worth) then
                    gain = math.max(gain, M.gain(crew, me, nuke, mob, stake))
                end
                if nuke.shape == "cross" then
                    break
                end
            end
            if gain > worth then
                pick, worth = nuke, gain
            end
        end
    end
    local fells, queue = {}, {}
    for _, mob in pairs(pick ~= nil and crew.mobs or {}) do
        local harm = tactics.harm(crew, mob, tactics.power(crew, me, pick.damage, mob), pick.spell)
        if harm > 0 and tactics.hunted(crew, mob) and field.sees(crew.field, me.x, me.y, mob.x, mob.y) then
            if pick.shape == "one" or pick.shape == "spot" then
                queue[#queue + 1] = { mob = mob, casts = math.ceil(mob.hp / harm) }
            elseif covers(me, pick, mob, mob) then
                fells[mob] = math.ceil(mob.hp / harm)
            end
        end
    end
    table.sort(queue, function(a, b)
        return a.casts < b.casts or (a.casts == b.casts and a.mob.oid < b.mob.oid)
    end)
    local spent = 0
    for _, entry in ipairs(queue) do
        spent            = spent + entry.casts
        fells[entry.mob] = spent
    end
    return fells, pick ~= nil and tactics.amount(pick.mp, me) or order.steady.mp
end

function M.places(crew, me, order)
    local list   = { { body = me, gain = 0 } }
    local needle = require("crew.legs").needles(crew, me, order)
    if needle == nil then
        return list
    end
    local width      = crew.field.width
    local flow       = field.flow(crew.field, me.x, me.y, crew.horizon)
    local best, pick = 0, nil
    list[1].gain     = needle(me.y * width + me.x)
    for _, mob in pairs(crew.mobs) do
        for _, key in ipairs(field.around(crew.field, mob.x, mob.y)) do
            local steps = flow[key]
            local gain  = steps ~= nil and steps > 0 and (crew.taken or {})[key] == nil and needle(key) * (crew.horizon - steps) / crew.horizon or 0
            if gain > best or (gain == best and pick ~= nil and gain > 0 and key < pick) then
                best, pick = gain, key
            end
        end
    end
    if pick ~= nil and best > list[1].gain then
        list[2] = { body = setmetatable({ x = pick % width, y = pick // width }, { __index = me }), gain = best }
    end
    return list
end

function M.scheme(crew, me, order, final, waits, spared)
    local steady, charge = order.steady, order.charge
    if steady == nil or charge == nil or me.mp < steady.mp or me.hp >= me.max_hp or next(crew.mobs) == nil then
        return nil
    end
    local power = M.earning(crew, me, order)
    if power <= 0 or awaited(crew, me, order) then
        return nil
    end
    local heal, beat = tactics.amount(steady.hp, me), crew.beat
    local window     = crew.pace * crew.horizon
    local span       = math.ceil(window / beat)
    local loss       = M.forfeit(crew, me, order, me.hp) / power
    local most       = math.min(math.ceil((me.max_hp - me.hp) / heal), (me.mp - charge.mp) // steady.mp)
    local casts      = nil
    local function planned(place)
        local body        = place.body
        local threats     = place.threats
        local fells, cost = M.volley(crew, body, order)
        local spots       = place.gain * window
        local price       = nil
        casts             = casts or final and 0 or math.max(0, (me.mp - charge.mp) // cost)
        local function run(lead, heals, bar)
            local left    = final and 0 or math.max(0, (me.mp - charge.mp - heals * steady.mp) // cost)
            local strikes = math.min(left, math.max(0, span - heals))
            local ahead   = math.min(lead, strikes)
            if lead > 0 and heals > 0 and ahead == 0 then
                return math.huge
            end
            local best = math.huge
            for _, wait in ipairs(left == strikes and waits or { false }) do
                local late        = wait and math.max(0, wait - crew.now - (strikes + heals) * beat) or 0
                local toll        = late + heals * beat - spots + (price ~= nil and math.max(0, casts - left) * cost * price or 0)
                local fell, count = tactics.course(crew, body, threats, heal, {
                    lead = ahead,
                    heals = heals,
                    rest = strikes - ahead,
                    charge = left == strikes and charge or nil,
                    wait = wait or nil,
                    fells = fells,
                    limit = price ~= nil and (math.min(bar, best) - toll) / loss or 1
                })
                if fell ~= nil then
                    price = price or (beat / charge.chance + count * beat) / me.max_mp
                    best  = math.min(best, toll + count * beat + count * steady.mp * price + fell * loss)
                end
            end
            return best
        end
        return run
    end
    local runs, best = {}, math.huge
    local places     = M.places(crew, me, order)
    local dearest    = steady.mp
    for _, nuke in ipairs(order.casts) do
        dearest = math.max(dearest, math.min(tactics.amount(nuke.mp, me), me.mp))
    end
    local ample = (me.mp - charge.mp) // dearest > span
    local calm  = true
    for _, place in ipairs(places) do
        place.threats = tactics.threats(crew, place.body, spared)
        if calm and #place.threats > 0 then
            local fell, count = nil, nil
            if final or ample then
                fell, count = tactics.course(crew, place.body, place.threats, heal,
                    { lead = final and 0 or span, heals = 0, rest = 0, charge = final and charge or nil, fells = {}, limit = 0 })
            end
            calm = fell ~= nil and count == 0
        end
    end
    if calm then
        return nil
    end
    for index, place in ipairs(places) do
        runs[index] = { run = planned(place), spots = place.gain * window }
        best        = math.min(best, runs[index].run(math.huge, 0, math.huge))
    end
    local first = math.huge
    for _, entry in ipairs(runs) do
        for heals = 1, most do
            local bar = math.min(best, first)
            if heals * beat - entry.spots >= bar then
                break
            end
            first = math.min(first, entry.run(0, heals, bar))
        end
    end
    if first >= best then
        return nil
    end
    for _, lead in ipairs(final and {} or { math.huge, 1 }) do
        for heals = 1, most do
            if heals * beat - runs[1].spots >= first then
                break
            elseif runs[1].run(lead, heals, first) <= first then
                return nil
            end
        end
    end
    return M.remedy(crew, me, order)
end

function M.brace(crew, me, order, dry, rate, least)
    local casters, charge = tactics.casters(crew, me), order.charge
    local power           = M.earning(crew, me, order)
    local swings          = tactics.swings(crew, me, crew.now + crew.pace * crew.horizon)
    local nearing         = tactics.nearing(crew, me, crew.now + crew.pace * crew.horizon)
    if #casters + #swings + #nearing == 0 or power <= 0 then
        return M.scheme(crew, me, order, true, { crew.now }) or true
    end
    local now, beat = crew.now, crew.beat
    local window    = crew.pace * crew.horizon
    local left      = math.max(math.min(charge.floor, me.hp), me.hp - charge.cost)
    local ruin      = M.ruin(crew, me)
    local heal      = order.steady ~= nil and tactics.amount(order.steady.hp, me) or 0
    local gain      = tactics.refill(crew, me, charge, rate)
    if least ~= nil and gain <= 0 then
        gain = charge.chance * math.max(0, me.max_mp - me.mp) / least * beat * power
    end
    local mates   = longing(crew, me, order)
    local first   = beat / charge.chance + beat
    for _, mate in ipairs(mates) do
        ruin = ruin + (mate.left <= window and mate.ruin or 0)
    end
    local calm    = tactics.succumbs(crew, me, heal, me.hp, now, true)
    local function worth(at, spared, body)
        local hp    = at > now and math.max(1, me.hp - tactics.drain(crew, me, casters, swings, at)) or me.hp
        local rest  = math.max(math.min(charge.floor, hp), hp - charge.cost)
        local fell  = tactics.succumbs(crew, body or me, heal, rest, at, true, spared)
        local stood = tactics.succumbs(crew, body or me, heal, hp, at, true, spared)
        local lost  = (at - now) * power
        for _, mate in ipairs(mates) do
            lost = lost + (mate.left >= first and mate.left < first + at - now and mate.ruin or (at - now) * mate.power)
        end
        return gain - (charge.chance * math.max(0, fell - stood) + stood - calm) * ruin - lost
    end
    local function held(chance, spared)
        if chance == 0 then
            return -math.huge
        end
        local value = chance * worth(now + beat, spared)
        return chance < 1 and value + (1 - chance) * worth(now + beat) or value
    end
    local best, act = worth(now), true
    local turns     = tactics.slots(crew, casters, swings)
    for _, turn in ipairs(tactics.slots(crew, nearing, {})) do
        turns[#turns + 1] = turn
    end
    local bodies = { false }
    for direction = 1, #field.DX do
        local tx, ty, key = field.walk(crew.field, me.x, me.y, direction)
        if tx ~= nil and (crew.taken or {})[key] == nil then
            bodies[#bodies + 1] = setmetatable({ x = tx, y = ty }, { __index = me })
        end
    end
    turns[#turns + 1] = now + crew.pace
    for index, body in ipairs(bodies) do
        for _, after in ipairs(turns) do
            if after > now and after < now + window and (index == 1 or after >= now + crew.pace) then
                local value = worth(after, nil, body or nil)
                if value > best then
                    best, act = value, false
                end
            end
        end
    end
    local stun, snare = order.stun, order.snare
    if stun ~= nil and me.mp >= stun.mp + charge.mp then
        local foes, met = {}, {}
        for _, list in ipairs({ casters, swings }) do
            for _, foe in ipairs(list) do
                foes[#foes + 1] = met[foe.mob] == nil and foe or nil
                met[foe.mob]    = true
            end
        end
        for _, caster in ipairs(foes) do
            local mob    = caster.mob
            local chance = field.sees(crew.field, me.x, me.y, mob.x, mob.y) and tactics.grips(crew, mob, stun.spell) or 0
            local value  = held(chance, function(other)
                return other == mob
            end)
            if value > best then
                best, act = value, { kind = "cast", spell = stun.spell, prey = mob.oid }
            end
        end
    end
    if snare ~= nil and me.mp >= snare.mp + charge.mp and ready(crew, me, snare.spell) then
        local caught, count, sum = {}, 0, 0
        for _, other in pairs(crew.mobs) do
            local chance = abs(other.x - me.x) <= snare.reach.x and abs(other.y - me.y) <= snare.reach.y and tactics.grips(crew, other, snare.spell) or 0
            if chance > 0 then
                caught[other], count, sum = true, count + 1, sum + chance
            end
        end
        local value = held(sum / math.max(1, count), function(other)
            return caught[other] == true
        end)
        if value > best then
            best, act = value, { kind = "cast", spell = snare.spell }
        end
    end
    local filled = (best > 0 or dry) and act == true and M.scheme(crew, me, order, true, { now }) or nil
    if filled ~= nil then
        return filled
    end
    if best <= 0 and dry == false then
        return false
    end
    if type(act) == "table" then
        if act.prey == nil then
            return tactics.sweeping(crew, me, act.spell)
        end
        tactics.casting(crew, me, crew.mobs[act.prey], act.spell)
    end
    return act
end

function M.parry(crew, me, order)
    local steady, stun, snare = order.steady, order.stun, order.snare
    local now                 = crew.now
    local till                = now + crew.beat + crew.margin
    if me.storm == nil or steady == nil or me.mp < steady.mp or me.hp >= me.max_hp or me.hp > tactics.drench(crew, me, now, till) then
        return nil
    end
    local least = tactics.falls(crew, me, math.min(me.max_hp, me.hp + tactics.amount(steady.hp, me)), now, till)
    local pick  = nil
    if snare ~= nil and me.mp >= snare.mp and ready(crew, me, snare.spell) then
        local risk = tactics.falls(crew, me, me.hp, now, till, function(mob)
            return abs(mob.x - me.x) <= snare.reach.x and abs(mob.y - me.y) <= snare.reach.y and tactics.grips(crew, mob, snare.spell) > 0
        end)
        if risk < least then
            least, pick = risk, snare
        end
    end
    local prey = nil
    for _, caster in ipairs(stun ~= nil and me.mp >= stun.mp and me.storm.casters or {}) do
        local mob  = caster.mob
        local risk = field.sees(crew.field, me.x, me.y, mob.x, mob.y) and tactics.grips(crew, mob, stun.spell) > 0 and
            tactics.falls(crew, me, me.hp, now, till, function(other)
                return other == mob
            end) or least
        if risk < least then
            least, pick, prey = risk, stun, mob
        end
    end
    if pick == nil then
        return M.remedy(crew, me, order)
    elseif pick == snare then
        return tactics.sweeping(crew, me, snare.spell)
    end
    tactics.casting(crew, me, prey, stun.spell)
    return { kind = "cast", spell = stun.spell, prey = prey.oid }
end

function M.quench(crew, me, order)
    local now, charge, guard = crew.now, order.charge, order.guard
    if charge == nil then
        return nil
    end
    if me.bottled ~= nil and me.mp > me.bottled then
        me.bottled = nil
    end
    local best, rate = bolts(crew, me, order)
    local urge       = tactics.urge(crew, me, charge)
    local lacking    = tactics.parched(me, charge, urge)
    if me.bottled == nil and lacking == false then
        me.pouring = nil
    end
    local least = order.steady ~= nil and order.steady.mp or nil
    for _, nuke in ipairs(order.steady == nil and order.nukes or {}) do
        if type(nuke.mp) == "number" and (least == nil or nuke.mp < least) then
            least = nuke.mp
        end
    end
    local dry   = least ~= nil and me.mp < least
    local holds = lacking and (tactics.refill(crew, me, charge, rate) < best or M.fills(crew, me, order) == false)
    if dry == false and me.bottled == nil and
        (holds or ((lacking == false or tactics.parched(me, charge, urge, tactics.displaced(crew, me, order, best)) == false) and M.pours(crew, me, order, best) == nil)) then
        return nil
    end
    local toll  = math.max(0, math.min(charge.cost, me.hp) - charge.floor)
    local till  = now + crew.beat / charge.chance + crew.margin
    local frail = tactics.stands(crew, me, order, me.hp - toll, nil, nil, { ahead = till, till = till }) == false
    if frail and guard ~= nil and me.mp >= guard.mp and (me.buffs[guard.spell] or 0) < now + crew.pace * crew.horizon then
        if lifted(crew, me, guard.spell) and ready(crew, me, guard.spell) then
            return { kind = "cast", spell = guard.spell }
        end
        return nil
    end
    local stun = frail and guard == nil and order.stun or nil
    if stun ~= nil and me.mp >= stun.mp + charge.mp then
        local pick, due = nil, nil
        for _, mob in pairs(crew.mobs) do
            local gap  = abs(mob.x - me.x) + abs(mob.y - me.y)
            local acts = math.max((mob.acted or now) + (mob.period or crew.pace), mob.still or 0, now)
            local soon = acts + (gap - 1) * (mob.period or crew.pace)
            local aims = gap == 1 or mob.aims == nil or mob.aims == me.name
            local more = 1 / tactics.grips(crew, mob, stun.spell) - 1
            if aims and soon < till and now + more * crew.beat <= soon and me.mp >= (1 + more) * stun.mp + charge.mp and field.sees(crew.field, me.x, me.y, mob.x, mob.y) and (pick == nil or soon < due) then
                pick, due = mob, soon
            end
        end
        if pick ~= nil then
            tactics.casting(crew, me, pick, stun.spell)
            return { kind = "cast", spell = stun.spell, prey = pick.oid }
        end
    end
    local poured = me.bottled == nil and M.pour(crew, me, order, best) or nil
    local braced = poured == nil and me.mp >= charge.mp and M.brace(crew, me, order, dry, rate, least)
    if poured ~= nil then
        return poured
    elseif type(braced) == "table" then
        return braced
    elseif braced == false and me.mp >= charge.mp then
        return nil
    elseif me.mp >= charge.mp then
        me.lit = now
        return { kind = "cast", spell = charge.spell }
    elseif order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
        me.bottled = me.mp + supplies[order.drink].mp
        return { kind = "drink", item = order.drink }
    end
    me.bottled, me.pouring = nil, nil
    return nil
end

function M.seal(crew, me, order)
    local guard, charge, steady = order.guard, order.charge, order.steady
    if guard == nil or charge == nil or steady == nil or me.mp < charge.mp or next(crew.mobs) == nil then
        return nil
    end
    local now, beat = crew.now, crew.beat
    local left      = math.max(math.min(charge.floor, me.hp), me.hp - charge.cost)
    local heal      = math.max(1, tactics.amount(steady.hp, me))
    local reach     = math.ceil(math.max(0, tactics.brunt(crew, me) - left) / heal) * beat + beat / charge.chance + crew.margin
    local shielded  = (me.buffs[guard.spell] or 0) >= now + reach
    local function odds(mp)
        local tries = math.max(0, mp - charge.mp) // guard.mp
        return 1 - (1 - guard.chance) ^ tries
    end
    local keeps = shielded and 1 or odds(me.mp)
    local slips = keeps - odds(me.mp - steady.mp)
    if slips <= 0 then
        return nil
    end
    local till = now + crew.pace * crew.horizon
    local risk = tactics.succumbs(crew, me, heal, left, now, true)
    for _, swing in ipairs(risk > 0 and tactics.swings(crew, me, till) or {}) do
        local after = swing.due + crew.margin + 1
        if after < till then
            risk = math.min(risk, tactics.succumbs(crew, me, heal, left, after, true))
        end
    end
    if risk <= 0 then
        return nil
    end
    local span  = reach + (shielded and 0 or beat / guard.chance)
    local power = 0
    local dues  = 0
    for name, member in pairs(crew.members) do
        local plan = crew.orders[name]
        if member.elsewhere == nil and plan ~= nil then
            local earns = M.earning(crew, member, plan)
            power       = power + earns
            if member ~= me and member.dead ~= true and member.hp < member.max_hp and math.min(member.peril or math.huge, member.verge or math.huge) <= span then
                dues = dues + earns * M.absence(crew, member, plan)
            end
        end
    end
    local waste = math.min(steady.mp, me.mp) / me.max_mp * span * power
    if risk * slips * M.ruin(crew, me) <= waste + dues then
        return nil
    elseif shielded then
        return { kind = "cast", spell = charge.spell }
    elseif lifted(crew, me, guard.spell) and ready(crew, me, guard.spell) and me.mp >= guard.mp + charge.mp then
        return { kind = "cast", spell = guard.spell }
    elseif me.mp >= guard.mp + charge.mp then
        return ail.cure(crew, me, order) or false
    end
    return nil
end

function M.duty(crew, me, order)
    local now    = crew.now
    local lead   = crew.members[order.lead]
    local guard  = order.guard
    local charge = order.charge
    local steady = order.steady
    local owing  = false
    if guard ~= nil then
        waning(crew, me, guard.spell)
    end
    for _, boon in ipairs(order.boons or {}) do
        for _, name in ipairs(order.wards) do
            waning(crew, crew.members[name], boon.spell)
        end
    end
    for _, member in pairs(steady ~= nil and me.mp >= steady.mp and tactics.dying(crew, me) == false and crew.members or {}) do
        owing = owing or (member ~= me and state.present(member) and member.hp < member.max_hp and tactics.dying(crew, member) and
            field.sees(crew.field, me.x, me.y, member.x, member.y))
    end
    if me.bottled ~= nil and me.mp > me.bottled then
        me.bottled, me.pouring = nil, nil
    end
    if me.bottled ~= nil and (me.storm == nil or charge == nil or me.mp < charge.mp) then
        local filled = charge ~= nil and me.mp >= charge.mp and M.quench(crew, me, order) or nil
        if filled ~= nil then
            return filled, true
        elseif charge ~= nil and me.mp >= charge.mp then
            return nil, true
        elseif order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
            me.bottled = me.mp + supplies[order.drink].mp
            return { kind = "drink", item = order.drink }, true
        end
        me.bottled, me.pouring = nil, nil
    end
    local sealed = M.seal(crew, me, order)
    if sealed ~= nil then
        return sealed or nil, true
    end
    if owing == false and besieged(crew, me) and guard ~= nil and lifted(crew, me, guard.spell) and me.mp >= guard.mp and ready(crew, me, guard.spell) then
        return { kind = "cast", spell = guard.spell }, true
    end
    local raised = raising(crew, me, order)
    if raised ~= nil then
        return raised, true
    end
    local fend  = me.fend
    local loose = fend == nil or fend.act == nil or fend.slack >= crew.beat
    local parry = loose and M.parry(crew, me, order) or nil
    if parry ~= nil then
        return parry, true
    end
    local cured = loose and ail.cure(crew, me, order) or nil
    if cured ~= nil then
        return cured, true
    end
    local act  = fend ~= nil and fend.act or nil
    local mob  = act ~= nil and crew.mobs[act.oid] or nil
    local shot = act ~= nil and act.kind == "blast" and crew.blast ~= nil and crew.blaster == me.name and M.burst(crew, me, order, true) or nil
    if shot ~= nil then
        return shot, true
    elseif mob ~= nil and act.kind == "kill" and (me.ready[act.spell] or 0) <= now then
        tactics.deal(crew, mob.oid, me, mob.hp)
        return { kind = "cast", spell = act.spell, prey = mob.oid }, true
    elseif mob ~= nil and act.kind == "stun" and tactics.grips(crew, mob, act.spell) > 0 then
        tactics.casting(crew, me, mob, act.spell)
        return { kind = "cast", spell = act.spell, prey = mob.oid }, true
    elseif act ~= nil and act.kind == "snare" and ready(crew, me, act.spell) then
        return tactics.sweeping(crew, me, act.spell), true
    elseif act ~= nil and act.kind == "guard" and fend.slack <= crew.beat and ready(crew, me, act.spell) and lifted(crew, me, act.spell) then
        return { kind = "cast", spell = act.spell }, true
    end
    local stunned = M.snare(crew, me, order) or M.stun(crew, me, order)
    if stunned ~= nil then
        return stunned, true
    end
    cured = ail.cure(crew, me, order)
    if cured ~= nil then
        return cured, true
    end
    local hold = steady ~= nil and tactics.hold(crew, me, order) or nil
    if hold ~= nil and me.hp < math.min(hold, me.max_hp) and me.mp >= steady.mp and repays(crew, me, order) and (tactics.cornered(crew, me) or (crew.blast ~= nil and crew.blaster == me.name)) then
        return M.remedy(crew, me, order), true
    end
    if crew.blast ~= nil and crew.blaster == me.name then
        local burst = M.burst(crew, me, order)
        if burst ~= nil then
            return burst, true
        end
    end
    for _, boon in ipairs(order.boons or {}) do
        if me.mp >= boon.mp then
            for _, name in ipairs(order.wards) do
                local member = crew.members[name]
                member.booning = member.booning or {}
                if state.present(member) and (member.buffs[boon.spell] or 0) <= now and (member.booning[boon.spell] or 0) <= now and
                    M.warden(crew, boon, name) == me.name and field.sees(crew.field, me.x, me.y, member.x, member.y) and
                    (owing == false or M.renews(crew, me, boon, name)) then
                    member.booning[boon.spell] = retry(crew, member, boon.spell)
                    return { kind = "cast", spell = boon.spell, target = name }, true
                end
            end
        end
    end
    local aura = order.aura
    local owner = crew.members[crew.blaster or ""] or lead
    if aura ~= nil and lead ~= nil and lead.dead ~= true and me.mp >= aura.mp and
        ((crew.firing == true and next(crew.mobs) ~= nil and crew.firer == me.name and crew.aided == 0 and M.swelled(crew, owner) == false) or
            (crew.firing ~= true and crew.aura == nil and (lead.pressed or 0) > 0 and crew.auror == me.name)) then
        return { kind = "cast", spell = aura.spell }, true
    end
    local urgent = false
    for _, member in pairs(charge ~= nil and crew.members or {}) do
        urgent = urgent or (state.present(member) and member.hp < member.max_hp and
            math.min(member.peril, member.verge or member.peril) <= crew.pace * crew.horizon and (member == me or field.sees(crew.field, me.x, me.y, member.x, member.y)))
    end
    local quenched = charge ~= nil and (urgent == false or steady == nil or me.mp < steady.mp) and M.quench(crew, me, order) or nil
    local filled = quenched == nil and charge ~= nil and M.scheme(crew, me, order, false, { false }) or nil
    if filled ~= nil then
        return filled, true
    elseif quenched ~= nil then
        return quenched, true
    elseif steady ~= nil and me.mp < steady.mp then
        if sober(me, order) == false and order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
            return { kind = "drink", item = order.drink }, true
        end
        return nil, true
    end
    local curse = order.curse
    local hexed = M.hush(crew, me, order) or (owing == false and hex(crew, me, lead, curse) or nil)
    if hexed ~= nil then
        return hexed, true
    end
    return nil, false
end

function M.relieve(crew, me, order, target)
    if target == nil or target == me.name then
        return nil
    end
    local wave  = crew.wave == me.name and tactics.floods(crew, me, order, order.wave) or -1
    local burst = crew.burst == me.name and target == order.lead and tactics.floods(crew, me, order, order.burst) or -1
    if wave >= 0 and wave >= burst then
        return { kind = "cast", spell = order.wave.spell }
    elseif burst >= 0 then
        return { kind = "cast", spell = order.burst.spell, target = order.lead, amount = me.mp * 3 // 2 }
    end
    return nil
end

function M.spare(crew, me, order)
    local steady = order.steady
    local lead   = crew.members[order.lead]
    local spare  = order.charge == nil and order.strike ~= nil and order.strike.mp or 0
    if steady == nil or order.charge ~= nil then
        return spare
    elseif lead == nil or lead.dead == true then
        return math.huge
    end
    local plan         = crew.orders[lead.name]
    local beset, press = 0, 0
    for _, mob in pairs(crew.mobs) do
        if stilled(crew, mob) == false then
            beset = beset + (field.beside(mob, me) and 1 or 0)
            press = press + (field.beside(mob, lead) and 1 or 0)
        end
    end
    local window = crew.pace * crew.horizon
    local blows  = crew.tempo ~= nil and (press * plan.blow + beset * order.blow) * window / crew.tempo or 0
    return spare + steady.mp * math.min(math.ceil(blows / steady.hp), window // crew.beat)
end

function M.fill(crew, me, order)
    local steady, idle = order.steady, nil
    for _, name in ipairs(steady ~= nil and me.mp >= steady.mp and order.wards or {}) do
        local member = crew.members[name]
        if state.present(member) and member.max_hp - member.hp >= steady.hp and (member ~= me or repays(crew, me, order)) and
            field.sees(crew.field, me.x, me.y, member.x, member.y) and (idle == nil or member.peril < idle.peril) then
            idle = member
        end
    end
    if idle == me then
        return M.remedy(crew, me, order)
    end
    return idle ~= nil and { kind = "cast", spell = steady.spell, target = idle.name, amount = steady.hp } or nil
end

function M.thirst(crew, me, order)
    local now = crew.now
    if order.charge ~= nil or order.drink == nil or (me.stock[order.drink] or 0) <= 0 then
        return nil
    end
    local spare = M.spare(crew, me, order)
    local kept  = spare < math.huge and spare or 0
    local short = false
    for _, nuke in ipairs(order.casts) do
        if (me.ready[nuke.spell] or 0) <= now then
            if me.mp >= math.min(me.max_mp, tactics.amount(nuke.mp, me) + kept) then
                return nil
            end
            short = true
        end
    end
    for _, mob in pairs(short and crew.mobs or {}) do
        if tactics.hunted(crew, mob) and field.sees(crew.field, me.x, me.y, mob.x, mob.y) then
            return { kind = "drink", item = order.drink }
        end
    end
    return nil
end

function M.run(crew, me, order)
    tactics.steep(crew, me)
    if me.dead ~= true and order.recall ~= nil then
        return order.recall
    end
    local escape = M.escape(crew, me, order)
    if escape ~= nil then
        return escape
    end
    local bite = me.dead ~= true and order.bite or nil
    if bite ~= nil and (me.max_hp - me.hp >= bite.hp or me.hp <= 2 * (order.blow or 0)) then
        local left = (me.larder or {})[bite.item]
        if me.bitten == nil or me.bitten.hp ~= me.hp or me.bitten.left ~= left then
            me.bitten = { hp = me.hp, left = left }
            return { kind = "drink", item = bite.item }
        end
    end
    local balm   = me.dead ~= true and order.balm or nil
    local salved = balm ~= nil and tactics.amount(balm.hp, me) or 0
    local cured  = (order.cure or 0) * crew.beat
    if salved <= tactics.regained(me.max_hp, crew.beat) or (cured > 0 and salved / cured * me.max_hp <= (me.struck or 0)) then
        balm = nil
    end
    if balm ~= nil and me.hp < me.max_hp and (me.casting or 0) <= crew.now then
        local left = math.min(me.peril or math.huge, me.verge or math.huge)
        if left <= crew.pace * crew.horizon or (next(crew.mobs) == nil and salved > cured and me.max_hp - me.hp >= salved) then
            if me.mp >= balm.mp then
                return { kind = "cast", spell = balm.spell }
            elseif order.charge == nil and order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
                return { kind = "drink", item = order.drink }
            end
        end
    end
    local action = M[me.dead and "rise" or "act"](crew, me, order)
    pcall(function()
        local now, gauge, strike = crew.now, me.gauge, order.strike
        if gauge ~= nil then
            gauge.got = gauge.got + math.max(0, me.hp - gauge.hp)
            gauge.hp  = me.hp
            if now >= gauge.ends or me.dead == true then
                me.gauge = nil
                log("debug",
                    string.format("[crew:relief] bot=%s spell=%s hp=%.0f cost=%.0f trusted=%.0f got=%.0f healers=%.0f", me.name, gauge.spell, gauge.before, gauge.cost,
                        gauge.trusted, gauge.got, gauge.healers))
            end
        end
        if me.gauge == nil and me.dead ~= true and action ~= nil and action.kind == "cast" and strike ~= nil and action.spell == strike.spell then
            local window, trusted, healers = crew.pace * crew.horizon, 0, 0
            for _, flow in ipairs(tactics.relief(crew, me)) do
                if flow.at <= now + window then
                    healers = healers + 1
                    trusted = trusted + math.min((now + window - flow.at) // flow.every + 1, flow.left or math.huge) * flow.hp
                end
            end
            local cost = math.floor(me.hp * (strike.cost or 0))
            me.gauge   = { spell = strike.spell, before = me.hp, cost = cost, trusted = trusted, got = 0, hp = me.hp - cost, ends = now + window, healers = healers }
        end
    end)
    if me.dead ~= true and action ~= nil and action.kind == "swing" and order.strike ~= nil then
        pcall(function()
            local strike, now                       = order.strike, crew.now
            local best, facing, open, beside, front = M.foe(crew, me, order)
            local cost                              = math.floor(me.hp * (strike.cost or 0))
            local stock                             = order.drink ~= nil and (me.stock[order.drink] or 0) or 0
            local affords                           = best ~= nil and M.affords(crew, me, order, cost, facing)
            local pays                              = best ~= nil and M.pays(crew, me, order, strike, best, best, action.face or facing)
            log("debug",
                string.format(
                    "[crew:swing] bot=%s at=%.0f,%.0f hp=%.0f/%.0f mp=%.0f facing=%s front=%s aim=%s target=%s beside=%.0f strike=%s cool=%.0f need=%.0f drinks=%.0f casting=%.0f cost=%.0f affords=%s pays=%s brawl=%s",
                    me.name, me.x, me.y, me.hp, me.max_hp, me.mp, tostring(me.facing), tostring(front), tostring(action.face), tostring(facing), beside, strike.spell,
                    math.max(0, (me.ready[strike.spell] or 0) - now), strike.mp, stock, math.max(0, (me.casting or 0) - now), cost, tostring(affords), tostring(pays),
                    tostring(order.brawl)))
        end)
    end
    if me.dead ~= true and me.wear ~= nil then
        local beset, dire = false, false
        for _, mob in pairs(crew.mobs) do
            beset = beset or math.abs(mob.x - me.x) + math.abs(mob.y - me.y) == 1
        end
        for _, member in pairs(crew.members) do
            dire = dire or
                (state.present(member) and tactics.dying(crew, member))
        end
        if action == nil or (beset == false and (action.kind ~= "cast" or dire == false)) then
            return { kind = "wear", item = me.wear }
        end
    end
    local grab, seize = order.grab, order.seize
    if me.dead ~= true and grab ~= nil and seize ~= nil and (action == nil or action.kind ~= "cast") and (me.casting or 0) <= crew.now and me.mp >= seize.mp and
        (me.ready[seize.spell] or 0) <= crew.now and (me.seized or {})[grab.oid] == nil then
        me.seized           = me.seized or {}
        me.seized[grab.oid] = true
        return { kind = "cast", spell = seize.spell, face = field.toward(me.x, me.y, grab.x, grab.y) }
    end
    if me.dead ~= true and action == nil and (me.casting or 0) <= crew.now and crew.now >= (me.muted or 0) and next(crew.mobs) ~= nil then
        pcall(function()
            local stake, lines = M.stake(crew, me, order), {}
            for _, nuke in ipairs(order.casts) do
                local cost = tactics.amount(nuke.mp, me)
                if me.mp >= cost then
                    local most, seen = 0, 0
                    for _, mob in pairs(crew.mobs) do
                        if field.sees(crew.field, me.x, me.y, mob.x, mob.y) then
                            seen = seen + 1
                            most = math.max(most, M.gain(crew, me, nuke, mob, stake))
                        end
                    end
                    lines[#lines + 1] = string.format("%s/cost%.0f/cool%.0f/gain%.0f/seen%d", nuke.spell, cost, math.max(0, (me.ready[nuke.spell] or 0) - crew.now), most, seen)
                end
            end
            if #lines > 0 then
                me.muted = crew.now + crew.pace * crew.horizon
                log("debug",
                    string.format("[crew:mute] bot=%s at=%.0f,%.0f hp=%.0f/%.0f mp=%.0f spare=%.0f delay=%.0f thrift=%.2f steady=%s bereft=%s casts=%s", me.name, me.x, me.y, me.hp,
                        me.max_hp, me.mp, M.spare(crew, me, order), stake.delay, M.thrift(crew, me, order), tostring(order.steady ~= nil and order.steady.spell),
                        tostring(order.bereft),
                        table.concat(lines, " ")))
            end
        end)
    end
    local turn = me.dead ~= true and (action == nil or action.face == nil) and M.facing(crew, me) or nil
    if turn ~= nil and action == nil then
        action = { kind = "turn", face = turn }
    elseif turn ~= nil then
        action.face = turn
    end
    return action
end

return M
