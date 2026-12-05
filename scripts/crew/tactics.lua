local combat   = require("crew.data.combat")
local magic    = require("crew.data.spells")
local supplies = require("crew.data.items")
local field    = require("crew.field")
local loot     = require("crew.loot")

local M = {}

local function number(value)
    return type(value) == "number" and value or 0
end

local function kit(member)
    local found, old, names = {}, {}, {}
    for name in pairs(member.spells) do
        table.insert(names, name)
        for _, replaced in ipairs((magic.spells[name] or {}).replaces or {}) do
            old[replaced] = true
        end
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local spell = magic.spells[name]
        if spell ~= nil and old[name] == nil then
            if spell.role == "STRIKE" and spell.reach ~= nil and spell.clear ~= nil then
                found.leaps = found.leaps or {}
                table.insert(found.leaps,
                    { spell = name, mp = number(spell.mp), reach = spell.reach, clear = spell.clear, dash = spell.dash, cost = spell.hp_cost, damage = spell.damage })
            elseif spell.role == "STRIKE" and spell.cone ~= nil and spell.delay ~= nil then
                found.sweeps = found.sweeps or {}
                table.insert(found.sweeps, { spell = name, mp = number(spell.mp), cone = spell.cone, cost = spell.hp_cost, delay = spell.delay * 1000 })
            elseif spell.role == "AREA" and spell.hp_spend ~= nil and spell.delay ~= nil then
                found.blasts = found.blasts or {}
                table.insert(found.blasts,
                    { spell = name, mp = number(spell.mp), delay = spell.delay * 1000, reach = spell.sight == true and combat.sight or spell.box, damage = spell.damage })
            elseif spell.role == "STRIKE" and spell.cone == nil and spell.delay == nil and spell.hp_cost == 1 then
                found.doom = { spell = name, mp = number(spell.mp), rate = spell.damage_hp, spend = spell.hp }
            elseif spell.role == "STRIKE" and spell.front == true and spell.delay == nil and spell.drain ~= true then
                if found.strike == nil or spell.hp_cost < found.strike.cost then
                    found.strike = { spell = name, mp = number(spell.mp), floor = 0, cost = spell.hp_cost, rate = (spell.damage_hp or 0) / spell.hp_cost, damage = spell.damage }
                end
            elseif spell.role == "HEAL" and spell.type == "TARGET" and type(spell.hp) == "function" and spell.delay ~= nil then
                found.burst = { spell = name }
            elseif spell.role == "HEAL" and spell.group == true and type(spell.hp) == "function" and spell.delay ~= nil then
                found.wave = { spell = name }
            elseif spell.role == "HEAL" and spell.type == "TARGET" and type(spell.hp) == "number" and
                (found.steady == nil or spell.hp > found.steady.hp) then
                found.steady = { spell = name, mp = number(spell.mp), hp = spell.hp }
            elseif spell.role == "ATTACK" and spell.type == "TARGET" then
                if found.draw == nil or number(spell.mp) < found.draw.mp then
                    found.draw = { spell = name, mp = number(spell.mp), damage = spell.damage }
                end
            elseif spell.role == "CHARGE" then
                found.charge = { spell = name, mp = number(spell.mp), cost = math.floor(member.max_mp * spell.hp_cost) + spell.hp_floor }
            elseif spell.role == "TRANSFER" then
                found.pour = { spell = name }
            elseif spell.role == "REVIVE" then
                found.raise = { spell = name, mp = number(spell.mp) }
            elseif spell.role == "DEBUFF" and spell.stats ~= nil and (spell.stats.buff_phydef or 0) > 0 and
                (found.curse == nil or spell.stats.buff_phydef > found.curse.gain) then
                found.curse = { spell = name, mp = number(spell.mp), gain = spell.stats.buff_phydef }
            elseif spell.role == "BUFF" and spell.type == "TARGET" and spell.others == true and spell.stats ~= nil and
                ((spell.stats.damage_derate or 0) > 0 or (spell.stats.buff_phydef or 0) < 0) then
                found.boons = found.boons or {}
                table.insert(found.boons, { spell = name, mp = number(spell.mp), phydef = spell.stats.buff_phydef or 0, derate = spell.stats.damage_derate or 0 })
            elseif spell.role == "BUFF" and spell.aura ~= nil then
                local rate = ((magic.spells[spell.aura] or {}).boost or {}).damage_rate or 0
                if rate > 0 then
                    found.aura = { spell = name, mp = number(spell.mp), rate = rate, reach = { x = spell.radius, y = spell.radius }, delay = spell.delay * 1000 }
                end
            elseif spell.role == "BUFF" and spell.self == true and spell.delay ~= nil and ((spell.boost or {}).skill_damage_rate or 0) > 0 then
                if found.surge == nil or spell.boost.skill_damage_rate > found.surge.rate then
                    found.surge = { spell = name, mp = number(spell.mp), rate = spell.boost.skill_damage_rate, delay = spell.delay * 1000 }
                end
            elseif spell.role == "BUFF" and spell.trigger == "EMERGENCY" then
                found.guard = { spell = name, mp = number(spell.mp), time = spell.buff_time * 1000, chance = spell.chance }
            end
        end
    end
    table.sort(found.leaps or {}, function(a, b)
        if (a.dash == nil) ~= (b.dash == nil) then
            return a.dash == nil
        end
        return a.spell < b.spell
    end)
    table.sort(found.blasts or {}, function(a, b)
        if a.delay ~= b.delay then
            return a.delay < b.delay
        end
        return a.spell < b.spell
    end)
    table.sort(found.sweeps or {}, function(a, b)
        if a.delay ~= b.delay then
            return a.delay < b.delay
        end
        return a.spell < b.spell
    end)
    return found
end

M.kit = kit

function M.angles(crew, sweep)
    local map, hits = crew.field, {}
    for _, mob in pairs(crew.mobs) do
        for face = 1, 4 do
            local dx, dy = field.DX[face], field.DY[face]
            for _, tile in ipairs(sweep.cone) do
                local x, y = mob.x - dx * tile[1] + dy * tile[2], mob.y - dy * tile[1] - dx * tile[2]
                if x >= 0 and y >= 0 and x < map.width and y < map.height then
                    local key = (y * map.width + x) * 4 + face - 1
                    hits[key] = (hits[key] or 0) + 1
                end
            end
        end
    end
    local best = {}
    for key, count in pairs(hits) do
        local tile = key // 4
        local kept = best[tile]
        if kept == nil or count > kept.hits or (count == kept.hits and key % 4 + 1 < kept.face) then
            best[tile] = { hits = count, face = key % 4 + 1 }
        end
    end
    return best
end

function M.lanes(crew, me, leap)
    local map, spots = crew.field, {}
    for _, mob in pairs(crew.mobs) do
        for direction = 1, 4 do
            local back   = field.BACK[direction]
            local x, y   = mob.x, mob.y
            local open   = true
            local landed = nil
            for step = 1, leap.reach do
                local tx, ty, key = field.walk(map, x, y, back)
                local holder      = tx ~= nil and crew.taken[key] or nil
                if tx == nil or (holder ~= nil and holder ~= me) then
                    open = false
                    break
                end
                x, y = tx, ty
                if step == 1 then
                    landed = { x = tx, y = ty }
                end
            end
            if open and leap.dash ~= nil then
                for _, name in ipairs(crew.healers) do
                    local healer = crew.members[name]
                    if healer.dead ~= true and healer.elsewhere == nil and field.sees(map, healer.x, healer.y, landed.x, landed.y) == false then
                        open = false
                    end
                end
            end
            if open then
                spots[#spots + 1] = { x = x, y = y, face = direction, mob = mob }
            end
        end
    end
    return spots
end

function M.soak(damage, phydef)
    local steps   = (100 - phydef) // 10
    local percent = -125 + (steps * (2 * 14.75 - (steps - 1) / 2)) / 2
    local left    = damage - math.floor(percent * damage / 100)
    return left > 0 and left or 0
end

function M.sought(crew, oid)
    for _, member in pairs(crew.members) do
        if member.dead ~= true and member.chase ~= nil and member.chase.oid == oid then
            return true
        end
    end
    return false
end

function M.reached(crew, x, y)
    local map  = crew.field
    local land = map.land[y * map.width + x]
    local any  = false
    for _, member in pairs(crew.members) do
        local own = member.dead ~= true and member.elsewhere == nil and member.away ~= true and map.land[member.y * map.width + member.x] or nil
        if own ~= nil then
            if own == land then
                return true
            end
            any = true
        end
    end
    return land == nil or any == false
end

function M.assign(crew)
    local names = {}
    for name in pairs(crew.members) do
        table.insert(names, name)
    end
    table.sort(names)
    local kits, lead = {}, nil
    for _, name in ipairs(names) do
        kits[name] = kit(crew.members[name])
        if kits[name].strike ~= nil and (lead == nil or crew.members[name].max_hp > crew.members[lead].max_hp) then
            lead = name
        end
    end
    crew.lead    = lead
    crew.healers = {}
    crew.boons   = {}
    crew.curse   = 0
    for _, name in ipairs(names) do
        for _, boon in ipairs(kits[name].boons or {}) do
            crew.boons[boon.spell] = boon
        end
        if kits[name].curse ~= nil and kits[name].curse.gain > crew.curse then
            crew.curse = kits[name].curse.gain
        end
    end
    for _, name in ipairs(names) do
        local own, member = kits[name], crew.members[name]
        local drink, most = nil, -1
        for item in pairs(member.stock or {}) do
            local each = (supplies[item] or {}).mp or 0
            if each > most or (each == most and item < drink) then
                drink, most = item, each
            end
        end
        if own.strike ~= nil then
            crew.orders[name] = {
                role = "engage",
                legs = "engage",
                hands = "strike",
                strike = own.strike,
                draw = own.draw,
                surge = own.surge,
                leaps = own.leaps,
                sweeps = own.sweeps,
                blasts = own.blasts,
                doom = own.doom,
                drink = drink,
                wary = combat.adjacent,
                raise = own.raise
            }
        elseif own.steady ~= nil then
            local wards = { lead }
            for _, other in ipairs(names) do
                if other ~= lead and other ~= name then
                    table.insert(wards, other)
                end
            end
            table.insert(crew.healers, name)
            if own.charge ~= nil then
                own.charge.low = own.charge.cost * own.steady.mp // own.steady.hp
            end
            crew.orders[name] = {
                role = "tend",
                legs = "follow",
                hands = "tend",
                lead = lead,
                wards = wards,
                steady = own.steady,
                burst = own.burst,
                wave = own.wave,
                charge = own.charge,
                pour = own.pour,
                guard = own.guard,
                raise = own.raise,
                drink = drink,
                curse = own.curse,
                boons = own.boons,
                aura = own.aura,
                reach = { x = combat.sight.x - combat.adjacent, y = combat.sight.y - combat.adjacent },
                exposed = own.guard ~= nil and 1 - own.guard.time / (own.guard.time + crew.beat / own.guard.chance) or 1
            }
        end
    end
end

function M.pocket(crew)
    crew.pocket = nil
    local lead  = crew.lead ~= nil and crew.members[crew.lead] or nil
    if lead == nil or lead.dead == true or next(crew.mobs) == nil then
        return
    end
    local map, taken = crew.field, crew.taken
    local near       = {}
    for _, mob in pairs(crew.mobs) do
        for direction = 1, 4 do
            local tx, _, key = field.walk(map, mob.x, mob.y, direction)
            if tx ~= nil then
                near[key] = true
            end
        end
    end
    local start = lead.y * map.width + lead.x
    if near[start] then
        return
    end
    local inside       = { [start] = true }
    local queue, depth = { start }, { 0 }
    local head         = 1
    while head <= #queue do
        local key, level = queue[head], depth[head]
        head             = head + 1
        if level >= crew.horizon then
            return
        end
        for direction = 1, 4 do
            local tx, _, to = field.walk(map, key % map.width, key // map.width, direction)
            if tx ~= nil and inside[to] == nil and taken[to] == nil then
                if near[to] then
                    return
                end
                inside[to]                           = true
                queue[#queue + 1], depth[#depth + 1] = to, level + 1
            end
        end
    end
    crew.pocket = inside
end

function M.scout(crew)
    local lead = crew.lead ~= nil and crew.members[crew.lead] or nil
    crew.goal  = nil
    if lead == nil or lead.dead == true or next(crew.mobs) ~= nil then
        return
    end
    crew.scouted         = crew.scouted or {}
    local best, age, gap = nil, nil, nil
    for index, post in ipairs(field.posts(crew.field)) do
        local apart = math.abs(post.x - lead.x) + math.abs(post.y - lead.y)
        if apart <= 1 then
            crew.scouted[index] = crew.now
        end
        local seen = crew.scouted[index] or 0
        if best == nil or seen < age or (seen == age and apart < gap) then
            best, age, gap = post, seen, apart
        end
    end
    crew.goal = best
end

function M.revival(crew)
    local fallen = {}
    for name, member in pairs(crew.members) do
        if member.dead == true and member.away ~= true and crew.orders[name] ~= nil then
            table.insert(fallen, name)
        end
    end
    table.sort(fallen, function(a, b)
        if (a == crew.lead) ~= (b == crew.lead) then
            return a == crew.lead
        end
        return a < b
    end)
    local rising, raises = {}, {}
    for _, name in ipairs(fallen) do
        local body, own = crew.members[name], crew.orders[name].raise
        if own ~= nil and body.mp >= own.mp then
            rising[name] = name
        else
            local best, near = nil, nil
            for other, order in pairs(crew.orders) do
                local raiser = crew.members[other]
                if raiser.dead ~= true and raises[other] == nil and order.raise ~= nil and raiser.mp >= order.raise.mp then
                    local gap = math.abs(raiser.x - body.x) + math.abs(raiser.y - body.y)
                    if best == nil or gap < near or (gap == near and other < best) then
                        best, near = other, gap
                    end
                end
            end
            if best ~= nil then
                rising[name], raises[best] = best, name
            end
        end
    end
    crew.rising, crew.raises = rising, raises
end

function M.march(crew)
    local settled  = crew.settled
    local mustered = crew.mustered
    crew.mustered  = nil
    crew.advance   = false
    crew.settled   = nil
    crew.bound     = nil
    crew.strayed   = nil
    local lead     = crew.lead ~= nil and crew.members[crew.lead] or nil
    if lead == nil or (lead.elsewhere == nil and next(crew.mobs) ~= nil) then
        return
    end
    local onward = crew.onward
    if lead.elsewhere ~= nil and crew.route ~= nil then
        local hop = crew.route(lead.elsewhere)
        onward    = hop ~= nil and { map = hop } or nil
    end
    local way = onward ~= nil and field.onto(crew.field, onward.map) or nil
    if way == nil then
        return
    end
    local count = 0
    for _, member in pairs(crew.members) do
        if member.dead == true or (member.elsewhere ~= nil and member.elsewhere ~= onward.map) then
            return
        end
        if member.elsewhere == nil and lead.elsewhere == nil and field.sees(crew.field, lead.x, lead.y, member.x, member.y) == false then
            crew.strayed = true
            return
        end
        count = member.elsewhere == nil and count + 1 or count
    end
    local fill = nil
    for _, name in ipairs(crew.healers) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer.elsewhere == nil and (fill == nil or plan.steady.hp < fill) then
            fill = plan.steady.hp
        end
    end
    local ready = true
    for name, member in pairs(crew.members) do
        if member.elsewhere == nil then
            local order = crew.orders[name]
            local steps = way.steps[member.y * crew.field.width + member.x]
            local alone = crew.tempo ~= nil and (member.struck or 0) * #field.DX * (crew.pace * count // crew.tempo + 1) or 0
            local whole = order.role == "tend" or member.hp > math.min(alone, member.max_hp - (fill or 0))
            if name == crew.lead then
                crew.brace = alone
            end
            ready = ready and steps ~= nil and steps <= 2 * count and whole and (order.charge == nil or member.mp >= order.charge.low)
        end
    end
    crew.bound    = onward
    crew.advance  = true
    crew.mustered = mustered or crew.now
    if ready then
        crew.settled = settled or crew.now
    end
end

function M.deal(crew, oid, me, damage)
    local record    = crew.dealt[oid] or {}
    record[me.name] = (record[me.name] or 0) + (type(damage) == "function" and damage(me) or damage or 0)
    crew.dealt[oid] = record
end

function M.aggro(crew, oid)
    local top, most = nil, nil
    for name, amount in pairs(crew.dealt[oid] or {}) do
        if most == nil or amount > most or (amount == most and name < top) then
            top, most = name, amount
        end
    end
    return top
end

function M.blast(crew)
    local now   = crew.now
    local lead  = crew.lead ~= nil and crew.members[crew.lead] or nil
    local order = lead ~= nil and crew.orders[crew.lead] or nil
    local plan  = nil
    crew.saving = nil
    local swell = false
    for _, name in ipairs(crew.healers) do
        local healer = crew.members[name]
        swell        = swell or (crew.orders[name].aura ~= nil and healer.dead ~= true and healer.elsewhere == nil)
    end
    if swell and lead ~= nil and lead.dead ~= true and lead.elsewhere == nil and order.surge ~= nil then
        local surge  = order.surge
        local primed = (lead.buffs[surge.spell] or 0) > now or (lead.ready[surge.spell] or 0) <= now
        for _, blast in ipairs(order.blasts or {}) do
            local wait  = (lead.ready[blast.spell] or 0) - now
            crew.saving = (crew.saving == nil or wait < crew.saving) and wait or crew.saving
            local begun = crew.blast ~= nil and crew.blast.spell == blast.spell
            if plan == nil and wait <= 0 and primed and (crew.aura ~= nil or crew.auror ~= nil) and (begun or lead.mp >= blast.mp + surge.mp) and
                order.bereft ~= true and order.cure > 0 and next(crew.mobs) ~= nil and crew.advance ~= true and crew.leaving == nil and next(crew.rising) == nil then
                plan = blast
            end
        end
    end
    if plan == nil then
        crew.blast, crew.firing = nil, crew.signal == true
        return
    end
    local kept = crew.blast
    if kept == nil or kept.spell ~= plan.spell then
        kept = { spell = plan.spell, mp = plan.mp, reach = plan.reach, since = now }
    end
    local held, loose, coming = 0, 0, {}
    local seen                = 0
    for _, mob in pairs(crew.mobs) do
        local dx, dy = math.abs(mob.x - lead.x), math.abs(mob.y - lead.y)
        if dx <= combat.sight.x and dy <= combat.sight.y then
            seen = seen + 1
        end
        if dx <= plan.reach.x and dy <= plan.reach.y then
            held = held + 1
        elseif M.aggro(crew, mob.oid) == crew.lead and (mob.aims == nil or mob.aims == crew.lead) then
            coming[#coming + 1] = math.max(dx - plan.reach.x, dy - plan.reach.y) * mob.period
        end
        if M.aggro(crew, mob.oid) == nil and dx <= combat.sight.x and dy <= combat.sight.y and field.sees(crew.field, lead.x, lead.y, mob.x, mob.y) then
            loose = loose + 1
        end
    end
    crew.scouted         = crew.scouted or {}
    local goal, age, gap = nil, nil, nil
    for index, post in ipairs(field.posts(crew.field)) do
        local apart = math.abs(post.x - lead.x) + math.abs(post.y - lead.y)
        if apart <= 1 then
            crew.scouted[index] = now
        end
        local seen = crew.scouted[index] or 0
        if seen < kept.since and (goal == nil or seen < age or (seen == age and apart < gap)) then
            goal, age, gap = post, seen, apart
        end
    end
    table.sort(coming)
    local way     = crew.onward ~= nil and field.onto(crew.field, crew.onward.map) or nil
    local arrived = way == nil and goal == nil and loose == 0
    for door in pairs(way ~= nil and way.doors or {}) do
        arrived = arrived or field.sees(crew.field, lead.x, lead.y, door % crew.field.width, door // crew.field.width)
    end
    local patience = math.max(crew.beat, (lead.max_hp // 2) / order.cure)
    local shut     = true
    for direction = 1, 4 do
        local tx, _, key = field.walk(crew.field, lead.x, lead.y, direction)
        shut             = shut and (tx == nil or crew.taken[key] ~= nil)
    end
    local usual   = crew.blasted
    local least   = math.max(crew.catch, usual ~= nil and usual.sum / usual.count / 2 or 0)
    local trapped = shut or (lead.cornered or 0) > 0
    local ripe    = held > 0
    for more, wait in ipairs(coming) do
        if wait <= more * patience then
            ripe = false
        end
    end
    if kept.peak == nil or held > kept.peak then
        kept.peak, kept.grown = held, now
    end
    local stalled = ripe and loose == 0 and (held < kept.peak or now - kept.grown >= patience)
    local fire    = kept.fire == true or arrived or trapped or stalled or now - kept.since >= plan.delay
    if (fire and held + (trapped and 0 or #coming) < least) or (fire == false and seen < least) then
        crew.blast, crew.firing = nil, crew.signal == true
        return
    end
    kept.held = held
    kept.way  = way
    kept.fire = fire
    kept.spot = nil
    if kept.fire == true then
        kept.fired = kept.fired or now
    end
    if kept.fire == true and shut == false and now - kept.fired < crew.brave * crew.pace then
        local keeper        = crew.members[crew.aura or crew.auror]
        local aura          = keeper ~= nil and crew.orders[keeper.name].aura or nil
        local width         = crew.field.width
        local most, far, at = held, nil, nil
        for dy = -crew.brave, crew.brave do
            local span = crew.brave - math.abs(dy)
            for dx = -span, span do
                local x, y = lead.x + dx, lead.y + dy
                local key  = y * width + x
                if x >= 0 and x < width and y >= 0 and y < crew.field.height and crew.field.open[key] == true and crew.taken[key] == nil and
                    (aura == nil or (math.abs(keeper.x - x) <= aura.reach.x and math.abs(keeper.y - y) <= aura.reach.y)) then
                    local count = 0
                    for _, mob in pairs(crew.mobs) do
                        if math.abs(mob.x - x) <= plan.reach.x and math.abs(mob.y - y) <= plan.reach.y then
                            count = count + 1
                        end
                    end
                    local apart = math.abs(dx) + math.abs(dy)
                    if count > most or (at ~= nil and count == most and (apart < far or (apart == far and key < at))) then
                        most, far, at = count, apart, key
                    end
                end
            end
        end
        if at ~= nil then
            kept.spot = { x = at % width, y = at // width }
        end
    end
    kept.heal  = nil
    local lack = lead.max_hp - lead.hp
    if kept.fire == true and held > 0 and lack > order.cure * crew.beat then
        local harm = 0
        for _, mob in pairs(crew.mobs) do
            if math.abs(mob.x - lead.x) + math.abs(mob.y - lead.y) == 1 then
                harm = harm + order.blow / mob.period
            end
        end
        local net = order.cure - harm
        if net > 0 then
            local strike = order.strike
            local gain   = net * (plan.damage({ hp = lead.max_hp }) - plan.damage(lead)) / lack * held
            local loss   = order.cure * (strike ~= nil and strike.rate or 0) + plan.damage(lead) * held / plan.delay
            kept.due     = kept.due or now + lack / net
            kept.heal    = gain > loss and now < kept.due
        end
    end
    kept.ripe   = ripe
    crew.blast  = kept
    crew.firing = kept.fire
    if crew.signal ~= nil then
        crew.firing = crew.signal
    end
    if kept.fire ~= true then
        crew.goal = goal
    end
end

function M.swept(crew)
    local scouted, entered = crew.scouted or {}, crew.entered or 0
    for index in ipairs(field.posts(crew.field)) do
        if scouted[index] == nil or scouted[index] < entered then
            return false
        end
    end
    return true
end

function M.service(crew)
    crew.leaving = nil
    if crew.lead == nil or crew.advance == true or crew.passing == true or field.leave(crew.field) == nil then
        return
    end
    local why = nil
    if crew.last == true and next(crew.mobs) == nil and M.swept(crew) then
        why = "lap"
    end
    for _, member in pairs(crew.members) do
        if member.out ~= true and (member.dead == true or member.elsewhere ~= nil or (member.pressed or 0) > 0) then
            return
        end
        if member.short == true then
            why = "supply"
        end
        if member.told ~= nil and member.told.at >= (crew.entered or 0) then
            why = why or member.told.why
        end
    end
    crew.leaving = why
end

function M.measure(crew)
    for _, member in pairs(crew.members) do
        member.held = 0
        for spell, expires in pairs(member.buffs) do
            local known = magic.spells[spell] or {}
            if expires > member.held and (known.paralysis == true or known.trigger == "COVER") then
                member.held = expires
            end
        end
    end
    local blow = 0
    for _, mob in pairs(crew.mobs) do
        if (mob.damage or 0) > blow then
            blow = mob.damage
        end
        crew.tempo = (crew.tempo == nil or mob.period < crew.tempo) and mob.period or crew.tempo
    end
    local swell = 0
    for _, name in ipairs(crew.healers) do
        local healer, aura = crew.members[name], crew.orders[name].aura
        if aura ~= nil and healer.dead ~= true and (healer.buffs[aura.spell] or 0) > crew.now and aura.rate > swell then
            swell = aura.rate
        end
    end
    blow = blow * (1000 + swell) // 1000
    for name, member in pairs(crew.members) do
        local order  = crew.orders[name] or {}
        local phydef = member.phydef or 0
        local derate = 1000
        for spell, boon in pairs(crew.boons) do
            if (member.buffs[spell] or 0) > crew.now then
                phydef = phydef + boon.phydef
                derate = derate + boon.derate
            end
        end
        local reserve = 2 * M.soak(blow, phydef) * 1000 // derate
        order.reserve = reserve
        order.blow    = reserve // 2
        member.struck = math.max(member.struck or 0, order.blow)
        local mend    = 0
        local most    = 0
        local living  = 0
        for _, other in ipairs(crew.healers) do
            local healer, plan = crew.members[other], crew.orders[other]
            if other ~= name and healer.elsewhere == nil and healer.dead ~= true then
                living = living + 1
            end
            if other ~= name and healer.dead ~= true and healer.elsewhere == nil and healer.mp >= plan.steady.mp and field.sees(crew.field, healer.x, healer.y, member.x, member.y) then
                local rate = plan.steady.hp / crew.beat
                mend       = mend + rate
                most       = rate > most and rate or most
            end
        end
        order.mend    = mend - most
        order.cure    = mend
        order.sustain = -1
        order.bereft  = living == 0 and #crew.healers > 0
        local pressed = 0
        local period  = nil
        for _, mob in pairs(crew.mobs) do
            if math.abs(mob.x - member.x) + math.abs(mob.y - member.y) == 1 then
                pressed = pressed + 1
                period  = (period == nil or mob.period < period) and mob.period or period
            end
        end
        if pressed == 0 then
            for _, mob in pairs(crew.mobs) do
                period = (period == nil or mob.period < period) and mob.period or period
            end
        end
        if period ~= nil and order.blow > 0 then
            order.sustain = math.floor(mend * period / order.blow) - 1
        end
        local window   = crew.pace * crew.horizon
        local last     = window
        member.pressed = pressed
        member.slack   = member.hp > reserve
        if pressed > 0 then
            last         = member.hp * period / (pressed * order.blow)
            member.slack = member.hp - pressed * order.blow * crew.beat / period > reserve
        end
        if member.hp <= order.blow and (pressed > 0 or order.role ~= "tend") then
            member.peril = 0
        elseif last < window then
            member.peril = last
        elseif order.role == "tend" and member.hp <= reserve then
            member.peril = window
        elseif name == crew.lead then
            member.peril = window + 1
        else
            member.peril = window + 2 + member.hp / member.max_hp
        end
        if order.strike ~= nil then
            order.strike.floor = 2 * reserve
        end
    end
end

function M.command(crew)
    M.revival(crew)
    M.scout(crew)
    M.pocket(crew)
    M.march(crew)
    M.service(crew)
    local lead  = crew.lead ~= nil and crew.members[crew.lead] or nil
    crew.pourer = nil
    if lead ~= nil and lead.dead ~= true and lead.mp < crew.orders[crew.lead].strike.mp then
        local least = nil
        for _, name in ipairs(crew.healers) do
            local healer = crew.members[name]
            local guard = crew.orders[name].guard
            local charge = crew.orders[name].charge
            if healer.dead ~= true and crew.orders[name].pour ~= nil and healer.mp > 0 and (least == nil or healer.mp < least) and
                charge ~= nil and
                (healer.pressed == 0 or (guard ~= nil and (healer.buffs[guard.spell] or 0) >= crew.now + crew.pace * crew.horizon)) then
                crew.pourer, least = name, healer.mp
            end
        end
    end
    crew.aura, crew.auror, crew.spare = nil, nil, false
    for _, name in ipairs(crew.healers) do
        local healer, aura = crew.members[name], crew.orders[name].aura
        if aura ~= nil and healer.dead ~= true and healer.elsewhere == nil then
            if (healer.buffs[aura.spell] or 0) > crew.now then
                crew.aura = name
            elseif (healer.ready[aura.spell] or 0) <= crew.now and healer.mp >= aura.mp then
                crew.spare = crew.auror ~= nil
                crew.auror = crew.auror or name
            end
        end
    end
    if crew.aura ~= nil then
        crew.auror = nil
    end
    M.blast(crew)
    local holder = crew.burst ~= nil and crew.members[crew.burst] or nil
    local order  = holder ~= nil and crew.orders[crew.burst] or nil
    if holder == nil or holder.dead == true or order.burst == nil or (holder.ready[order.burst.spell] or 0) > crew.now then
        crew.burst = nil
        for _, name in ipairs(crew.healers) do
            local healer, plan = crew.members[name], crew.orders[name]
            if healer.dead ~= true and plan.burst ~= nil and (healer.ready[plan.burst.spell] or 0) <= crew.now then
                crew.burst = name
                break
            end
        end
    end
    crew.command = next(crew.rising) ~= nil and "raise" or crew.leaving ~= nil and "service" or
        crew.advance == true and (crew.gate == true and "enter" or "cross") or "hunt"
end

function M.orders(crew)
    for name, order in pairs(crew.orders) do
        local member = crew.members[name]
        local coming = 0
        for _, other in ipairs(crew.healers) do
            local healer = crew.members[other]
            if other ~= name and (healer.elsewhere ~= nil or (healer.dead == true and crew.rising[other] ~= nil)) then
                coming = coming + 1
            end
        end
        local head              = order.lead ~= nil and crew.members[order.lead] or nil
        order.retreat           = (order.role == "engage" and order.bereft and coming == 0) or
            (head ~= nil and head.dead == true and crew.rising[order.lead] == nil)
        order.modes             = {}
        order.pile, order.piled = nil, nil
        if member.dead ~= true and member.elsewhere == nil then
            order.pile, order.piled = loot.pick(crew, member)
        end
        if order.retreat == true then
            order.modes[#order.modes + 1] = "retreat"
        end
        if (order.pile ~= nil or order.piled ~= nil) and next(crew.mobs) == nil then
            order.modes[#order.modes + 1] = "gather"
        end
        if order.retreat ~= true and crew.leaving ~= nil then
            order.modes[#order.modes + 1] = "retreat"
        end
        if crew.advance == true then
            order.modes[#order.modes + 1] = "advance"
        else
            order.modes[#order.modes + 1] = order.legs
        end
        order.kind = member.dead == true and "rise" or order.modes[1]
    end
end

function M.review(crew)
    if crew.assigned ~= true then
        M.assign(crew)
        crew.assigned = true
    end
    M.measure(crew)
    M.command(crew)
    M.orders(crew)
end

return M
