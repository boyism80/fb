local combat   = require("crew.data.combat")
local magic    = require("crew.data.spells")
local supplies = require("crew.data.items")
local danger   = require("crew.danger")
local field    = require("crew.field")
local tactics  = require("crew.tactics")

local M = {}

local abs = math.abs

function M.affords(crew, me, order, cost, face)
    if tactics.stands(crew, me, order, me.hp - cost, face, tactics.relief(crew, me)) then
        return true
    elseif (order.cure or 0) <= 0 then
        return false
    end
    local now  = crew.now
    local view = danger.view(crew, me.name)
    if danger.at(view, me.x, me.y) < now + crew.pace + crew.margin then
        return false
    end
    local width = crew.field.width
    for step = 1, #field.DX do
        local x, y = me.x + field.DX[step], me.y + field.DY[step]
        if field.joins(crew.field, me.x, me.y, step) ~= nil and crew.taken[y * width + x] == nil and danger.holds(crew, view, me, x, y, now + crew.pace) then
            return true
        end
    end
    return false
end

function M.doom(crew, me, order, prey)
    local doom = order.doom
    if doom == nil or order.bereft == true or order.cure <= 0 or (me.ready[doom.spell] or 0) > crew.now or me.mp < doom.mp or
        prey.hp <= me.hp or prey.hp > me.hp * doom.rate then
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
    local healer = crew.aura ~= nil and crew.members[crew.aura] or nil
    local aura   = healer ~= nil and crew.orders[crew.aura].aura or nil
    return aura ~= nil and abs(healer.x - me.x) <= aura.reach.x and abs(healer.y - me.y) <= aura.reach.y
end

function M.warden(crew, boon, ward)
    local wardens = {}
    for _, name in ipairs(crew.healers) do
        local healer = crew.members[name]
        if healer.dead ~= true and healer.elsewhere == nil and healer.spells[boon.spell] ~= nil then
            wardens[#wardens + 1] = name
        end
    end
    local rank = 1
    for name, member in pairs(crew.members) do
        if member.dead ~= true and member.elsewhere == nil and name < ward then
            rank = rank + 1
        end
    end
    return wardens[(rank - 1) % math.max(#wardens, 1) + 1]
end

function M.sweeps(crew, me, order)
    local found, now = {}, crew.now
    me.idle          = me.idle or {}
    for _, sweep in ipairs(order.bereft ~= true and #crew.healers > 0 and order.sweeps or {}) do
        if (me.ready[sweep.spell] or 0) <= now and me.mp >= sweep.mp then
            me.idle[sweep.spell] = me.idle[sweep.spell] or now
            local waited         = now - me.idle[sweep.spell]
            local share          = crew.sweep.most - (crew.sweep.most - crew.sweep.least) * (waited < sweep.delay and waited / sweep.delay or 1)
            sweep.need           = math.ceil(#sweep.cone * share)
            found[#found + 1]    = sweep
        else
            me.idle[sweep.spell] = nil
        end
    end
    return found
end

function M.leap(crew, me, order)
    local period = nil
    for _, mob in pairs(crew.mobs) do
        period = (period == nil or mob.period < period) and mob.period or period
    end
    for _, leap in ipairs(period ~= nil and #crew.healers > 0 and order.leaps or {}) do
        if order.bereft ~= true and (me.ready[leap.spell] or 0) <= crew.now and me.mp >= leap.mp and
            M.affords(crew, me, order, math.floor(me.hp * leap.cost)) then
            return leap
        end
    end
    return nil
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
        beset = beset or abs(mob.x - me.x) + abs(mob.y - me.y) == 1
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

function M.strike(crew, me, order)
    local best, facing, open = nil, nil, nil
    local now                = crew.now
    for _, mob in pairs(crew.mobs) do
        local gap = abs(mob.x - me.x) + abs(mob.y - me.y)
        if gap == 1 then
            local direction = field.toward(me.x, me.y, mob.x, mob.y)
            local exposure  = M.exposure(crew, me, direction)
            if best == nil or exposure < open or (exposure == open and (mob.hp < best.hp or (mob.hp == best.hp and direction == me.facing))) then
                best, facing, open = mob, direction, exposure
            end
        end
    end
    if best == nil and crew.blast == nil and (me.casting or 0) <= now then
        local spare = order.strike ~= nil and order.strike.mp or 0
        for _, keep in ipairs(order.keeps or {}) do
            if (me.buffs[keep.spell] or 0) <= now + crew.beat and me.mp >= keep.mp + spare then
                return { kind = "cast", spell = keep.spell }
            end
        end
    end
    local wide, aim, most, bare = best, facing, nil, open
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - me.x) + abs(mob.y - me.y) == 1 then
            local direction = field.toward(me.x, me.y, mob.x, mob.y)
            local exposure  = M.exposure(crew, me, direction)
            local score     = 0
            for name, splash in pairs(magic.splashes or {}) do
                if (me.buffs[name] or 0) > now then
                    for _, other in pairs(crew.mobs) do
                        local side = field.toward(me.x, me.y, other.x, other.y)
                        if other ~= mob and abs(other.x - me.x) + abs(other.y - me.y) == 1 then
                            if splash.sides == 1 and side == field.BACK[direction] then
                                score = score + splash.rate * magic.back_attack
                            elseif splash.sides == 2 and side ~= direction and side ~= field.BACK[direction] then
                                score = score + splash.rate
                            end
                        end
                    end
                end
            end
            local better = most == nil
            if better == false and order.brawl == true and score ~= most then
                better = score > most
            elseif better == false and exposure ~= bare then
                better = exposure < bare
            elseif better == false and score ~= most then
                better = score > most
            elseif better == false then
                better = mob.hp < wide.hp or (mob.hp == wide.hp and direction == me.facing)
            end
            if better then
                wide, aim, most, bare = mob, direction, score, exposure
            end
        end
    end
    if (me.casting or 0) > now then
        if best == nil or (me.swung or 0) > now then
            return nil
        end
        tactics.deal(crew, wide.oid, me, me.swing)
        return { kind = "swing", face = aim, oid = wide.oid }
    end
    local blast = crew.blast
    if blast ~= nil and crew.lead == me.name then
        local surge, draw = order.surge, order.draw
        local primed      = (me.buffs[surge.spell] or 0) > now
        local need        = blast.mp + (primed and 0 or surge.mp)
        if me.mp < need then
            if order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
                return { kind = "drink", item = order.drink }
            end
        elseif blast.fire == true then
            local swelled = M.swelled(crew, me)
            if swelled and primed == false and blast.ripe == true and blast.heal ~= true then
                return { kind = "cast", spell = surge.spell }
            elseif swelled and primed and blast.held > 0 and blast.ripe == true and blast.heal ~= true then
                local usual  = crew.blasted or { sum = 0, count = 0 }
                crew.blasted = { sum = usual.sum + blast.held, count = usual.count + 1 }
                return { kind = "cast", spell = blast.spell, count = blast.held }
            end
        elseif draw ~= nil and (me.ready[draw.spell] or 0) <= now and me.mp >= need + draw.mp then
            local pick, near = nil, nil
            for _, mob in pairs(crew.mobs) do
                local gap = abs(mob.x - me.x) + abs(mob.y - me.y)
                if tactics.aggro(crew, mob.oid) == nil and abs(mob.x - me.x) <= combat.sight.x and abs(mob.y - me.y) <= combat.sight.y and
                    field.sees(crew.field, me.x, me.y, mob.x, mob.y) and (pick == nil or gap < near or (gap == near and mob.oid < pick.oid)) then
                    pick, near = mob, gap
                end
            end
            if pick ~= nil then
                tactics.deal(crew, pick.oid, me, draw.damage)
                return { kind = "cast", spell = draw.spell, prey = pick.oid }
            end
        end
        if best == nil or (me.swung or 0) > now then
            return nil
        end
        tactics.deal(crew, best.oid, me, me.swing)
        return { kind = "swing", face = facing, oid = best.oid }
    end
    local here = me.y * crew.field.width + me.x
    for _, sweep in ipairs(M.sweeps(crew, me, order)) do
        local angle = tactics.angles(crew, sweep)[here]
        if angle ~= nil and angle.hits >= sweep.need then
            if M.affords(crew, me, order, math.floor(me.hp * sweep.cost)) then
                local surge = order.surge
                if surge ~= nil and (crew.saving == nil or crew.saving > surge.delay) and (me.ready[surge.spell] or 0) <= now and (me.buffs[surge.spell] or 0) <= now and
                    me.mp >= surge.mp + sweep.mp then
                    return { kind = "cast", spell = surge.spell }
                end
                return { kind = "cast", spell = sweep.spell, face = angle.face, count = angle.hits }
            end
        end
    end
    local leap = M.leap(crew, me, order)
    if leap ~= nil then
        local pick = nil
        for _, spot in ipairs(tactics.lanes(crew, me, leap)) do
            if spot.x == me.x and spot.y == me.y and (pick == nil or spot.mob.hp > pick.mob.hp or (spot.mob.hp == pick.mob.hp and spot.mob.oid < pick.mob.oid)) then
                pick = spot
            end
        end
        if pick ~= nil then
            tactics.deal(crew, pick.mob.oid, me, leap.damage)
            return { kind = "cast", spell = leap.spell, face = pick.face, oid = pick.mob.oid, lane = { spell = leap.spell, x = me.x, y = me.y, oid = pick.mob.oid, mx = pick.mob.x, my = pick.mob.y } }
        end
    end
    local strike = order.strike
    local draw   = order.draw
    if draw ~= nil and order.bereft ~= true and (me.ready[draw.spell] or 0) <= now and me.mp >= draw.mp + (strike ~= nil and strike.mp or 0) then
        local pick, near = nil, nil
        for _, mob in pairs(crew.mobs) do
            local gap = abs(mob.x - me.x) + abs(mob.y - me.y)
            if gap > 1 and tactics.aggro(crew, mob.oid) == nil and abs(mob.x - me.x) <= combat.sight.x and abs(mob.y - me.y) <= combat.sight.y and
                field.sees(crew.field, me.x, me.y, mob.x, mob.y) and (pick == nil or gap < near or (gap == near and mob.oid < pick.oid)) then
                pick, near = mob, gap
            end
        end
        if pick ~= nil then
            tactics.deal(crew, pick.oid, me, draw.damage)
            return { kind = "cast", spell = draw.spell, prey = pick.oid }
        end
    end
    if best == nil then
        return M.shoot(crew, me, order, nil)
    end
    local action, damage = { kind = "swing", face = aim, oid = wide.oid }, me.swing
    if M.doom(crew, me, order, best) then
        action, damage = { kind = "cast", spell = order.doom.spell, face = facing, oid = best.oid }, me.hp * order.doom.rate
    elseif strike ~= nil and order.bereft ~= true and (me.ready[strike.spell] or 0) <= now and M.affords(crew, me, order, math.floor(me.hp * strike.cost), facing) then
        local surge = order.surge
        if surge ~= nil and (crew.saving == nil or crew.saving > surge.delay) and (me.ready[surge.spell] or 0) <= now and (me.buffs[surge.spell] or 0) <= now and
            me.mp >= surge.mp + strike.mp then
            action, damage = { kind = "cast", spell = surge.spell }, 0
        elseif me.mp >= strike.mp then
            action, damage = { kind = "cast", spell = strike.spell, face = facing, oid = best.oid }, strike.damage
        elseif order.drink ~= nil then
            action, damage = { kind = "drink", item = order.drink }, 0
        end
    end
    if action.kind == "swing" and (me.swung or 0) > now then
        return M.shoot(crew, me, order, best)
    end
    tactics.deal(crew, action.oid or best.oid, me, damage)
    return action
end

function M.shoot(crew, me, order, best)
    local draw, strike = order.draw, order.strike
    if draw == nil or order.bereft == true or type(draw.damage) ~= "number" or (me.ready[draw.spell] or 0) > crew.now then
        return nil
    end
    local rival = strike == nil and 0 or type(strike.damage) == "number" and strike.damage or me.hp * strike.rate * strike.cost
    if strike ~= nil and draw.damage * strike.mp <= rival * draw.mp then
        return nil
    end
    local pick, near = best, nil
    if pick == nil then
        for _, mob in pairs(crew.mobs) do
            local gap = abs(mob.x - me.x) + abs(mob.y - me.y)
            if tactics.hunted(crew, mob) and abs(mob.x - me.x) <= combat.sight.x and abs(mob.y - me.y) <= combat.sight.y and field.sees(crew.field, me.x, me.y, mob.x, mob.y) and
                (pick == nil or gap < near or (gap == near and mob.oid < pick.oid)) then
                pick, near = mob, gap
            end
        end
    end
    if pick == nil then
        return nil
    elseif me.mp >= draw.mp then
        tactics.deal(crew, pick.oid, me, draw.damage)
        return { kind = "cast", spell = draw.spell, prey = pick.oid }
    elseif order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
        return { kind = "drink", item = order.drink }
    else
        return nil
    end
end

local function ready(crew, me, spell)
    return (me.ready[spell] or 0) <= crew.now
end

local function besieged(crew, me)
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - me.x) + abs(mob.y - me.y) == 1 then
            return true
        end
    end
    return false
end

local function busy(crew, mob, body)
    for name, member in pairs(crew.members) do
        if member ~= body and member.dead ~= true and abs(member.x - mob.x) + abs(member.y - mob.y) == 1 and mob.aims == name then
            return true
        end
    end
    return false
end

local function coming(crew, mob, body, gap)
    if abs(mob.x - body.x) > combat.sight.x or abs(mob.y - body.y) > combat.sight.y then
        return false
    end
    for name, member in pairs(crew.members) do
        if member ~= body and member.dead ~= true and (mob.aims == name or (mob.aims == nil and abs(member.x - mob.x) + abs(member.y - mob.y) < gap)) then
            return false
        end
    end
    return true
end

function M.doomed(crew, body, mend)
    local need = crew.orders[body.name].blow - combat.penalty.revive_hp
    if need < 0 then
        return false
    end
    local now  = crew.now
    local span = mend > 0 and math.ceil(need / mend) * crew.beat + crew.margin or math.huge
    for _, mob in pairs(crew.mobs) do
        local gap    = abs(mob.x - body.x) + abs(mob.y - body.y)
        local strike = mob.acted + mob.period
        if now - strike > mob.period then
            strike = nil
        elseif gap <= 1 then
            if busy(crew, mob, body) == false and (strike > now and strike or now) < now + span then
                return true
            end
        elseif (gap - 1) * mob.period < span and coming(crew, mob, body, gap) then
            return true
        end
    end
    return false
end

function M.mending(me, order)
    local steady = order.steady
    return steady ~= nil and me.mp - order.raise.mp >= steady.mp and steady.hp or 0
end

function M.rise(crew, me, order)
    local raise = order.raise
    if raise == nil or crew.rising[me.name] ~= me.name or me.mp < raise.mp or M.doomed(crew, me, M.mending(me, order)) then
        return nil
    end
    return { kind = "cast", spell = raise.spell, target = me.name }
end

local function raising(crew, me, order)
    local raise = order.raise
    local body  = crew.members[crew.raises[me.name]]
    if raise == nil or body == nil or me.mp < raise.mp or (body.raising or 0) > crew.now or
        field.sees(crew.field, me.x, me.y, body.x, body.y) == false or M.doomed(crew, body, M.mending(me, order)) then
        return nil
    end
    local window = crew.pace * crew.horizon
    for _, name in ipairs(order.wards or {}) do
        local member = crew.members[name]
        if member ~= nil and member.dead ~= true and member.peril < window and member.max_hp - member.hp >= order.steady.hp and
            field.sees(crew.field, me.x, me.y, member.x, member.y) then
            return nil
        end
    end
    body.raising = crew.now + crew.beat * 2
    return { kind = "cast", spell = raise.spell, target = body.name }
end

local function hex(crew, me, lead, curse)
    if curse == nil or lead == nil or lead.dead == true or lead.slack ~= true or curse.gain < crew.curse or me.mp < curse.mp then
        return nil
    end
    local casters, mine = {}, false
    for _, name in ipairs(crew.healers) do
        local other, plan = crew.members[name], crew.orders[name]
        if plan.curse ~= nil and plan.curse.gain >= crew.curse and other.dead ~= true and other.elsewhere == nil and other.mp >= plan.curse.mp then
            casters[#casters + 1] = other
            mine                  = mine or other == me
        end
    end
    if mine == false then
        return nil
    end
    for _, name in ipairs(crew.healers) do
        if crew.members[name].dead ~= true and crew.members[name].elsewhere == nil and crew.members[name].slack ~= true then
            return nil
        end
    end
    local pick, near = nil, nil
    for _, mob in pairs(crew.mobs) do
        local apart = abs(mob.x - lead.x) + abs(mob.y - lead.y)
        if mob.cursed ~= true and (mob.cursing or 0) <= crew.now and (pick == nil or apart < near or (apart == near and mob.oid < pick.oid)) then
            local owner = nil
            for turn = 0, #casters - 1 do
                local caster = casters[(mob.oid + turn) % #casters + 1]
                if owner == nil and field.sees(crew.field, caster.x, caster.y, mob.x, mob.y) then
                    owner = caster
                end
            end
            if owner == me then
                pick, near = mob, apart
            end
        end
    end
    if pick == nil then
        return nil
    end
    pick.cursing = crew.now + crew.beat * 2
    return { kind = "cast", spell = curse.spell, prey = pick.oid }
end

function M.assail(crew, me, draw, steady, lead)
    local plan = crew.orders[lead.name]
    local fuel = plan.strike ~= nil and steady.hp * plan.strike.rate / steady.mp or 0
    if type(draw.damage) ~= "number" or draw.damage / draw.mp <= fuel then
        return nil
    end
    local pick, rank, near = nil, nil, nil
    for _, mob in pairs(crew.mobs) do
        local gap    = abs(mob.x - me.x) + abs(mob.y - me.y)
        local holder = tactics.aggro(crew, mob.oid)
        local held   = holder ~= nil and crew.orders[holder] ~= nil and crew.orders[holder].role == "engage"
        local record = crew.dealt[mob.oid] or {}
        local tier   = held and 2 or 1
        if tactics.hunted(crew, mob) and (held == false or (record[me.name] or 0) + draw.damage < (record[holder] or 0)) and abs(mob.x - me.x) <= combat.sight.x and
            abs(mob.y - me.y) <= combat.sight.y and field.sees(crew.field, me.x, me.y, mob.x, mob.y) and
            (pick == nil or tier < rank or (tier == rank and (gap < near or (gap == near and mob.oid < pick.oid)))) then
            pick, rank, near = mob, tier, gap
        end
    end
    return pick
end

function M.tend(crew, me, order)
    local now    = crew.now
    local lead   = crew.members[order.lead]
    local guard  = order.guard
    local charge = order.charge
    local close  = besieged(crew, me)
    if me.bottled ~= nil and me.mp > me.bottled then
        me.bottled = nil
    end
    if me.bottled ~= nil then
        if charge ~= nil and me.mp >= charge.mp then
            return { kind = "cast", spell = charge.spell }
        elseif order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
            me.bottled = me.mp + supplies[order.drink].mp
            return { kind = "drink", item = order.drink }
        end
        me.bottled = nil
    end
    if close and guard ~= nil and (me.buffs[guard.spell] or 0) <= now and me.mp >= guard.mp and ready(crew, me, guard.spell) then
        return { kind = "cast", spell = guard.spell }
    end
    local raised = raising(crew, me, order)
    if raised ~= nil then
        return raised
    end
    for _, boon in ipairs(order.boons or {}) do
        if me.mp >= boon.mp then
            for _, name in ipairs(order.wards) do
                local member = crew.members[name]
                member.booning = member.booning or {}
                if member.dead ~= true and member.elsewhere == nil and (member.buffs[boon.spell] or 0) <= now and (member.booning[boon.spell] or 0) <= now and
                    M.warden(crew, boon, name) == me.name and field.sees(crew.field, me.x, me.y, member.x, member.y) then
                    member.booning[boon.spell] = now + crew.pace * crew.horizon
                    return { kind = "cast", spell = boon.spell, target = name }
                end
            end
        end
    end
    local aura = order.aura
    if aura ~= nil and crew.auror == me.name and lead ~= nil and lead.dead ~= true and me.mp >= aura.mp and
        ((crew.firing == true and next(crew.mobs) ~= nil) or ((lead.pressed or 0) > 0 and (crew.saving == nil or crew.saving > aura.delay or crew.spare == true))) and
        abs(lead.x - me.x) <= aura.reach.x and abs(lead.y - me.y) <= aura.reach.y then
        return { kind = "cast", spell = aura.spell }
    end
    local steady = order.steady
    local pour   = order.pour
    if pour ~= nil and crew.pourer == me.name and me.mp > 0 and field.sees(crew.field, me.x, me.y, lead.x, lead.y) then
        return { kind = "cast", spell = pour.spell, target = lead.name }
    end
    if me.mp < steady.mp or (charge ~= nil and me.mp < charge.low) then
        if charge ~= nil and
            (close == false or guard == nil or me.mp < guard.mp or (me.buffs[guard.spell] or 0) >= now + crew.pace * crew.horizon) then
            if me.mp >= charge.mp then
                return { kind = "cast", spell = charge.spell }
            elseif order.drink ~= nil and (me.stock[order.drink] or 0) > 0 then
                me.bottled = me.mp + supplies[order.drink].mp
                return { kind = "drink", item = order.drink }
            end
        end
        if me.mp < steady.mp then
            return nil
        end
    end
    local curse = order.curse
    local hexed = hex(crew, me, lead, curse)
    if hexed ~= nil then
        return hexed
    end
    local wave = order.wave
    if wave ~= nil and ready(crew, me, wave.spell) and lead ~= nil and lead.dead ~= true and lead.max_hp - lead.hp >= 2 * steady.hp and lead.max_hp - lead.hp >= me.mp * 3 // 2 and
        field.sees(crew.field, me.x, me.y, lead.x, lead.y) then
        local first = nil
        for _, name in ipairs(crew.healers) do
            local healer, plan = crew.members[name], crew.orders[name]
            if first == nil and healer.dead ~= true and healer.elsewhere == nil and plan.wave ~= nil and ready(crew, healer, plan.wave.spell) then
                first = name
            end
        end
        local hurt = 0
        for name, member in pairs(crew.members) do
            if name ~= me.name and member.dead ~= true and member.elsewhere == nil and member.max_hp - member.hp >= steady.hp and
                field.sees(crew.field, me.x, me.y, member.x, member.y) then
                hurt = hurt + 1
            end
        end
        if first == me.name and hurt > 1 then
            return { kind = "cast", spell = wave.spell }
        end
    end
    local burst = order.burst
    if burst ~= nil and crew.burst == me.name and lead ~= nil and lead.dead ~= true and ready(crew, me, burst.spell) and
        lead.max_hp - lead.hp >= 2 * steady.hp and lead.max_hp - lead.hp >= me.mp * 3 // 2 and field.sees(crew.field, me.x, me.y, lead.x, lead.y) then
        return { kind = "cast", spell = burst.spell, target = lead.name, amount = me.mp * 3 // 2 }
    end
    local target = (me.hp < me.max_hp and math.min(me.peril, me.verge or me.peril) <= crew.pace * crew.horizon) and me or nil
    for _, name in ipairs(order.wards) do
        local member = crew.members[name]
        local plan   = crew.orders[name]
        local hurt   = member.max_hp - member.hp >= steady.hp
        if plan ~= nil and (plan.role == "tend" or (plan.role == "engage" and plan.strike == nil)) then
            hurt = member.hp < member.max_hp and math.min(member.peril, member.verge or member.peril) <= crew.pace * crew.horizon
        end
        if member.dead ~= true and member.elsewhere == nil and hurt and
            field.sees(crew.field, me.x, me.y, member.x, member.y) and (target == nil or member.peril < target.peril) then
            target = member
        end
    end
    if target == nil then
        for _, name in ipairs(crew.healers) do
            local healer = crew.members[name]
            if healer.dead ~= true and healer.elsewhere == nil and healer.max_hp - healer.hp >= steady.hp and
                (healer == me or field.sees(crew.field, me.x, me.y, healer.x, healer.y)) and
                (target == nil or healer.hp * target.max_hp < target.hp * healer.max_hp) then
                target = healer
            end
        end
    end
    if target ~= nil then
        return { kind = "cast", spell = steady.spell, target = target.name, amount = steady.hp }
    end
    local draw = order.draw
    if draw ~= nil and lead ~= nil and lead.dead ~= true and ready(crew, me, draw.spell) then
        local plan  = crew.orders[lead.name]
        local beset = 0
        for _, mob in pairs(crew.mobs) do
            beset = beset + (abs(mob.x - me.x) + abs(mob.y - me.y) == 1 and 1 or 0)
        end
        local blows = crew.tempo ~= nil and ((lead.pressed or 0) * plan.blow + beset * order.blow) * crew.pace * crew.horizon / crew.tempo or 0
        local spare = steady.mp * math.ceil(blows / steady.hp)
        local pick  = M.assail(crew, me, draw, steady, lead)
        if pick ~= nil and me.mp >= draw.mp + spare then
            tactics.deal(crew, pick.oid, me, draw.damage)
            return { kind = "cast", spell = draw.spell, prey = pick.oid }
        elseif pick ~= nil and charge ~= nil and me.mp >= charge.mp and me.hp - charge.cost > order.reserve and ready(crew, me, charge.spell) then
            return { kind = "cast", spell = charge.spell }
        end
    end
    local idle = nil
    for _, name in ipairs(order.wards) do
        local member = crew.members[name]
        if member.dead ~= true and member.elsewhere == nil and member.max_hp - member.hp >= steady.hp and field.sees(crew.field, me.x, me.y, member.x, member.y) and
            (idle == nil or member.peril < idle.peril) then
            idle = member
        end
    end
    if idle ~= nil then
        return { kind = "cast", spell = steady.spell, target = idle.name, amount = steady.hp }
    end
    return nil
end

function M.run(crew, me, order)
    if me.dead ~= true and order.recall ~= nil then
        return order.recall
    end
    local action = M[me.dead and "rise" or order.hands](crew, me, order)
    if me.dead ~= true and me.wear ~= nil and (action == nil or action.kind ~= "cast") then
        local beset = false
        for _, mob in pairs(crew.mobs) do
            beset = beset or math.abs(mob.x - me.x) + math.abs(mob.y - me.y) == 1
        end
        if action == nil or beset == false then
            return { kind = "wear", item = me.wear }
        end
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
