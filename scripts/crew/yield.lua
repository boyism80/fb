local balance = require("crew.data.balance")
local buyers  = require("crew.data.market").buyers
local combat  = require("crew.data.combat")
local hunting = require("crew.data.hunting")
local magic   = require("crew.data.spells")
local rain    = require("crew.rain")
local state   = require("crew.state")
local tactics = require("crew.tactics")

local M = {}

M.teams = {}

local VIEW = (2 * combat.sight.x + 1) * (2 * combat.sight.y + 1)

local function value(field, me)
    if type(field) == "function" then
        return field(me)
    end
    return type(field) == "number" and field or 0
end

local function known(member)
    local old, names = {}, {}
    for name in pairs(member.spells) do
        local spell = magic.spells[name]
        if spell ~= nil then
            names[#names + 1] = name
            for _, replaced in ipairs(spell.replaces or {}) do
                old[replaced] = true
            end
        end
    end
    table.sort(names)
    local list = {}
    for _, name in ipairs(names) do
        if old[name] == nil then
            list[#list + 1] = { name = name, spell = magic.spells[name] }
        end
    end
    return list
end

local function refill(body, beat)
    local sip   = body.sip
    local regen = body.member.max_mp * balance.recovery.mp.rate * 1000 / balance.recovery.mp.every
    if body.charge == nil then
        local flow = (sip > 0 and sip / beat or 0) + regen
        return flow > 0 and 1 / flow or math.huge, 0
    end
    local charge = body.charge
    local pool   = math.max(body.member.max_mp, 1)
    local prime  = sip > 0 and math.ceil(charge.mp / sip) or 0
    return (prime + 1 / charge.chance) * beat / pool, charge.cost / pool
end

local function body(member, beat)
    local full  = { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp }
    local found = {
        member = member,
        full = full,
        sip = member.sip or 0,
        casts = {},
        curse = 0,
        swing = member.swing or 0,
        mend = 0,
        self = 0,
        cures = {},
        bite = (member.bite or 0) / beat
    }
    local list  = known(member)
    for _, entry in ipairs(list) do
        local spell = entry.spell
        if spell.role == "CHARGE" then
            found.charge = {
                mp = value(spell.mp, full),
                cost = math.floor(member.max_mp * spell.hp_cost) + spell.hp_floor,
                chance = math.min(1, spell.chance + (spell.chance_int or 0) * (member.int or 0))
            }
        end
    end
    local slow, toll = refill(found, beat)
    for _, entry in ipairs(list) do
        local spell = entry.spell
        if spell.role == "HEAL" and type(spell.hp) == "number" then
            local spent = value(spell.mp, full)
            local pace  = math.max(0, spell.hp - spent * toll) / (beat + (spent > 0 and spent * slow or 0))
            if spell.type == "TARGET" then
                found.mend = math.max(found.mend, pace)
            end
            found.self = math.max(found.self, pace)
        elseif spell.role == "HEAL" and type(spell.hp) == "function" and value(spell.delay, full) > 0 then
            found.burst = value(spell.hp, full) / value(spell.delay, full)
        elseif spell.role == "CURE" then
            for _, ill in ipairs(spell.cures or {}) do
                found.cures[ill] = true
            end
        elseif spell.role == "DEBUFF" and spell.type == "TARGET" and spell.stats ~= nil and (spell.stats.buff_defense or 0) > 0 then
            found.curse = math.max(found.curse, spell.stats.buff_defense)
        elseif spell.damage ~= nil and (spell.role == "STRIKE" or spell.role == "ATTACK" or spell.role == "AREA") then
            local spent  = spell.drain == true and member.max_mp or value(spell.mp, full)
            local wait   = spent > 0 and spent * slow or 0
            local charge = spent * toll
            local reach  = 1
            if spell.sight == true then
                reach = VIEW
            elseif spell.cone ~= nil then
                reach = #spell.cone
            end
            found.casts[#found.casts + 1] = {
                name   = entry.name,
                damage = value(spell.damage, full),
                cost   = value(spell.hp, full) + value(spell.hp_spend, full) + charge,
                scaled = spell.damage_hp ~= nil,
                period = math.max(value(spell.delay, full), beat + wait),
                busy   = beat + wait,
                reach  = reach,
                front  = spell.role == "STRIKE" and spell.reach == nil,
            }
        end
    end
    for name, rate in pairs(magic.multipliers) do
        if member.spells[name] ~= nil and (found.cloak == nil or rate > found.cloak.rate) then
            found.cloak = { rate = rate, cost = value(magic.spells[name].mp, full) * toll }
        end
    end
    found.flanks = {}
    for name, splash in pairs(magic.splashes or {}) do
        if member.spells[name] ~= nil then
            for _ = 1, splash.sides do
                found.flanks[#found.flanks + 1] = splash.rate * tactics.flank(member, splash.sides)
            end
        end
    end
    table.sort(found.flanks, function(a, b)
        return a > b
    end)
    found.melee = (member.swing or 0) > 0
    for _, cast in ipairs(found.casts) do
        found.melee = found.melee or cast.front
    end
    return found
end

function M.crew(members)
    local beat = state.new().beat / 1000
    local crew = { beat = beat, swing = state.new().swing / 1000, bodies = {}, curse = 0 }
    for _, member in ipairs(members) do
        local made = body(member, beat)
        crew.bodies[#crew.bodies + 1] = made
        crew.curse = math.max(crew.curse, made.curse)
        if made.melee and (crew.lead == nil or member.max_hp > crew.lead.member.max_hp) then
            crew.lead = made
        end
    end
    if crew.lead == nil then
        for _, made in ipairs(crew.bodies) do
            if #made.casts > 0 and (crew.lead == nil or made.member.max_hp > crew.lead.member.max_hp) then
                crew.lead = made
            end
        end
    end
    crew.wants = {}
    for _, made in ipairs(crew.bodies) do
        for name, count in pairs(made.member.wants or {}) do
            crew.wants[name] = (crew.wants[name] or 0) + count
        end
    end
    crew.mend = 0
    for _, made in ipairs(crew.bodies) do
        if made == crew.lead then
            crew.mend = crew.mend + made.self
        else
            crew.mend = crew.mend + made.mend + (made.burst or 0)
        end
        for _, other in ipairs(crew.bodies) do
            made.backed = made.backed or other ~= made and other.mend + (other.burst or 0) > 0
        end
    end
    if crew.lead ~= nil and crew.mend <= 0 then
        crew.mend = crew.lead.bite
    end
    return crew
end

local function dealt(damage, mob, curse)
    return tactics.soak(damage, (mob.defense or 0) + curse)
end

local function quick(a, b)
    return a.hit * a.count / a.busy > b.hit * b.count / b.busy
end

local function pace(crew, mob, crowd, harm)
    local lines = {}
    for _, made in ipairs(crew.bodies) do
        for _, cast in ipairs(made.casts) do
            local full = dealt(cast.damage, mob, crew.curse)
            if full > 0 then
                local part = cast.scaled and math.min(1, mob.hp / full) or 1
                lines[#lines + 1] = {
                    body = made,
                    hit = math.min(full, mob.hp),
                    cost = cast.cost * part,
                    period = cast.period,
                    busy = cast.busy,
                    count = math.max(1, math.min(crowd, cast.reach * (crew.density or 0)))
                }
            end
        end
        if made.swing > 0 then
            local hit   = math.min(dealt(made.swing, mob, crew.curse), mob.hp)
            local spill = (crew.bonus or {})[made] or 0
            if hit > 0 then
                lines[#lines + 1] = { body = made, hit = hit, cost = 0, period = crew.swing, busy = crew.swing, count = 1, spill = spill }
            end
            local cloak = made.cloak
            local veil  = cloak ~= nil and math.min(dealt(made.swing * cloak.rate, mob, crew.curse), mob.hp) or 0
            if veil > hit then
                lines[#lines + 1] = { body = made, hit = veil, cost = cloak.cost, period = crew.swing + crew.beat, busy = crew.swing + crew.beat, count = 1, spill = spill }
            end
        end
    end
    local best, toll
    local room = crew.lead.member.max_hp - crew.blow
    for _, free in ipairs({ false, true }) do
        local list = {}
        for _, line in ipairs(lines) do
            if free == false or line.cost <= 0 then
                list[#list + 1] = line
            end
        end
        table.sort(list, quick)
        local left, kills, ahead, cost = {}, 0, 0, 0
        for _, line in ipairs(list) do
            local time = left[line.body] or 1
            local rate = math.min(1 / line.period, time / line.busy)
            if rate > 0 then
                left[line.body] = time - rate * line.busy
                kills           = kills + rate * line.count * line.hit / mob.hp
                ahead           = ahead + rate * line.count * line.hit / mob.hp * (line.spill or 0)
                cost            = cost + rate * line.cost
                local life      = 1 / kills
                if harm * life < room then
                    local span = 1 / (kills + ahead)
                    if best == nil or span < best then
                        best, toll = span, cost * life + harm * life
                    end
                end
            end
        end
    end
    return best, toll
end

local function gives(crew, made)
    if made == crew.lead then
        return 0
    end
    return (made.mend + (made.burst or 0)) * (1 - ((crew.nursing or {})[made] or 0))
end

local function struck(crew, mob, heal)
    local best, used, left = 0, 0, {}
    for _, made in ipairs(crew.bodies) do
        left[#left + 1] = made
    end
    while heal > 0 and #left > 0 do
        local pick, rate, at = nil, 0, nil
        for index, made in ipairs(left) do
            for _, line in ipairs(made.strikes) do
                local dps = math.min(line.cap, heal * line.ratio)
                if dps > rate then
                    pick, rate, at = line, dps, index
                end
            end
        end
        if pick == nil then
            break
        end
        best = best + rate
        used = used + rate / pick.ratio
        heal = heal - rate / pick.ratio
        table.remove(left, at)
    end
    return best, used
end

local function rates(crew, mob, crowd)
    for _, made in ipairs(crew.bodies) do
        made.strikes, made.attack = {}, 0
        for _, cast in ipairs(made.casts) do
            local hit = dealt(cast.damage, mob, crew.curse)
            if hit > 0 then
                local count = math.max(1, math.min(crowd, cast.reach * (crew.density or 0)))
                if cast.cost > 0 then
                    made.strikes[#made.strikes + 1] = { ratio = hit / cast.cost, cap = hit / cast.period, front = cast.front }
                else
                    made.attack = math.max(made.attack, hit * count / cast.period)
                end
            end
        end
        made.attack = made.attack * (1 - ((crew.nursing or {})[made] or 0))
        made.hits = dealt(made.swing, mob, crew.curse) / crew.swing * (1 + ((crew.bonus or {})[made] or 0))
        local cloak = made.cloak
        if cloak ~= nil then
            made.hits = math.max(made.hits, dealt(made.swing * cloak.rate, mob, crew.curse) / (crew.swing + crew.beat))
        end
    end
end

local function speed(crew, mob, crowd, burden)
    rates(crew, mob, crowd)
    local base, near, heal = 0, 0, crew.mend - (crew.nursed or 0)
    for _, made in ipairs(crew.bodies) do
        if gives(crew, made) <= 0 then
            base = base + made.attack
        end
    end
    for _, made in ipairs(crew.bodies) do
        local mends = gives(crew, made)
        if mends > 0 then
            local others = heal - mends
            local with   = struck(crew, mob, others + mends)
            local bare   = struck(crew, mob, others)
            if with - bare < made.attack then
                heal = others
                base = base + made.attack
            end
        end
        near = near + made.hits
    end
    local stay          = #crew.bodies > 1 and burden > heal and heal / burden or 1
    local strikes, used = struck(crew, mob, heal)
    return base + near * stay + strikes, used, heal
end

local function mending(crew, taken, supply)
    local lead = crew.lead
    if #crew.bodies > 1 or supply <= 0 then
        return 0
    end
    local near, far = lead.hits, lead.attack
    for _, line in ipairs(lead.strikes) do
        local rate = math.min(line.cap, supply * line.ratio)
        near       = line.front and near + rate or near
        far        = line.front and far or far + rate
    end
    return near > 0 and taken / supply * near / (near + far) or 0
end

local function pelted(mob, defense, shape)
    if mob.skills == nil or (combat.attacks[mob.attack] or {}).seeks ~= true then
        return 0
    end
    return tactics.soak(rain.flow(mob, shape) * 1000000, defense) / 1000
end

local function burst(mob, defense)
    return mob.skills ~= nil and tactics.soak(rain.worst(rain.shots(mob, true)), defense) or 0
end

local function grind(mob, defense)
    return tactics.soak((mob.damage or 0) + rain.extra(mob), defense)
end

local function showers(entries, seen, density)
    local flow, shots, tempo = 0, {}, nil
    local wide               = { flow = 0, shots = {} }
    for _, entry in ipairs(entries) do
        local mob = entry.mob
        if mob.skills ~= nil and (combat.attacks[mob.attack] or {}).seeks == true then
            for _, skill in ipairs(mob.skills) do
                local one   = { speed = mob.speed, skills = { skill } }
                local made  = rain.shots(one, true)
                local count = entry.count * (skill.range ~= nil and math.min(1, density * (2 * skill.range + 1) ^ 2) or seen)
                local pour  = #made > 0 and count * rain.pour(skill, mob.speed) or 0
                tempo       = #made > 0 and math.min(tempo or mob.speed, mob.speed) or tempo
                flow        = flow + pour
                if skill.shape == "around" then
                    wide.flow = wide.flow + pour
                end
                for _ = 1, math.max(1, math.floor(count + 0.5)) do
                    table.move(made, 1, #made, #shots + 1, shots)
                    if skill.shape == "around" then
                        table.move(made, 1, #made, #wide.shots + 1, wide.shots)
                    end
                end
            end
        end
    end
    return flow, shots, tempo, wide
end

local function tend(crew, spray)
    local spare = crew.mend - crew.nursed
    local part  = spare > 0 and math.min(1, spray / spare) or 0
    for _, made in ipairs(crew.bodies) do
        if (made == crew.lead and made.self or made.mend + (made.burst or 0)) > 0 then
            crew.nursing[made] = (crew.nursing[made] or 0) + (1 - (crew.nursing[made] or 0)) * part
        end
    end
    crew.nursed = crew.nursed + math.max(0, spare) * part
    return spray <= spare
end

local function ailments(crew, entries, seen)
    local laid = {}
    for _, entry in ipairs(entries) do
        local mob = entry.mob
        if mob.hexes ~= nil and (combat.attacks[mob.attack] or {}).seeks == true then
            for _, hex in ipairs(mob.hexes) do
                local known     = laid[hex.spell] or { rate = 0, time = 0 }
                known.rate      = known.rate + entry.count * seen * 1000 / rain.interval(hex, mob.speed)
                known.time      = math.max(known.time, hex.time / 1000)
                laid[hex.spell] = known
            end
        end
    end
    local lead           = crew.lead
    local worst, worse   = 0, 0
    local dose           = 0
    local nursing, spent = {}, 0
    for name, ill in pairs(laid) do
        local spell   = magic.spells[name]
        local nurses  = {}
        local harmful = spell.dot ~= nil or (spell.stats ~= nil and (spell.stats.buff_defense or 0) > 0)
        for _, made in ipairs(harmful and crew.bodies or {}) do
            nurses[#nurses + 1] = made.cures[name] and made or nil
        end
        local held = #nurses > 0 and math.min(crew.beat, ill.time) or ill.time
        local worn = held * ill.rate / (1 + held * ill.rate)
        for _, made in ipairs(nurses) do
            nursing[made] = math.min(1, (nursing[made] or 0) + worn / #nurses)
        end
        if spell.stats ~= nil then
            worse = worse + (spell.stats.buff_defense or 0) * worn
            worst = math.max(worst, spell.stats.buff_defense or 0)
        end
        if spell.dot ~= nil then
            local tick = math.min(lead.member.max_hp * spell.dot, spell.dot_cap or math.huge)
            dose       = dose + tactics.soak(tick, lead.member.defense or 0) * worn * 1000 / combat.buff_tick
        end
    end
    for made, share in pairs(nursing) do
        spent = spent + share * (made == lead and made.self or made.mend + (made.burst or 0))
    end
    crew.nursing, crew.nursed = nursing, math.min(spent, crew.mend)
    return worst, worst > 0 and math.min(1, worse / worst) or 0, dose
end

local floors = setmetatable({}, { __mode = "k" })

local function facts(floor)
    local found = floors[floor]
    if found == nil then
        found = { hits = 0, crowd = 0, mobs = {} }
        local key = { floor.rank or 0, floor.density or 0 }
        for _, entry in ipairs(floor.mobs) do
            key[#key + 1] = entry.id
            key[#key + 1] = entry.count
            local mob = hunting.mobs[entry.id]
            if mob ~= nil and (mob.exp or 0) > 0 and (mob.hp or 0) > 0 then
                found.mobs[#found.mobs + 1] = { mob = mob, count = entry.count, rezen = entry.rezen or 0 }
                found.crowd                 = found.crowd + entry.count
                if (combat.attacks[mob.attack] or {}).seeks == true and (mob.damage or 0) > 0 then
                    found.hits   = found.hits + entry.count
                    found.period = math.min(found.period or mob.speed, mob.speed)
                    found.rank   = math.max(found.rank or 0, rain.blow(mob))
                    found.pair   = math.max(found.pair or 0, rain.blow(mob, 2))
                    found.steady = math.max(found.steady or 0, mob.damage + rain.extra(mob))
                end
            end
        end
        found.key     = table.concat(key, ",")
        floors[floor] = found
    end
    return found
end

local function rated(crew, floor, whole, dared)
    local lead        = crew.lead
    local found       = whole
    if #dared < #whole.mobs then
        found = { hits = 0, crowd = 0, mobs = dared }
        for _, entry in ipairs(dared) do
            found.crowd = found.crowd + entry.count
            if (combat.attacks[entry.mob.attack] or {}).seeks == true and (entry.mob.damage or 0) > 0 then
                found.hits   = found.hits + entry.count
                found.period = math.min(found.period or entry.mob.speed, entry.mob.speed)
                found.rank   = math.max(found.rank or 0, rain.blow(entry.mob))
                found.pair   = math.max(found.pair or 0, rain.blow(entry.mob, 2))
                found.steady = math.max(found.steady or 0, entry.mob.damage + rain.extra(entry.mob))
            end
        end
    end
    local rank              = found.rank or 0
    local harm, pair        = 0, 0
    crew.blow               = 0
    crew.bonus              = {}
    local sight             = (floor.density or 0) * VIEW / whole.crowd
    local worst, worn, dose = ailments(crew, found.mobs, sight)
    local function soaked(damage, made)
        local defense = (made or lead).member.defense or 0
        return tactics.soak(damage, defense) * (1 - worn) + (worn > 0 and tactics.soak(damage, defense + worst) * worn or 0)
    end
    if rank > 0 and found.period ~= nil then
        local blow = soaked(rank)
        for _, made in ipairs(crew.bodies) do
            if tactics.soak(found.pair, (made.member.defense or 0) + worst) >= made.member.max_hp then
                return nil
            end
        end
        local rush = 1
        if lead.melee then
            rush = math.max(1, math.min(combat.adjacent, found.hits / found.crowd * (floor.density or 0) * VIEW))
        end
        crew.blow    = blow
        pair         = soaked(found.pair)
        harm         = soaked(found.steady) * 1000 / found.period * (rush + 1) / 2
        local screen = found.hits / found.crowd * (floor.density or 0) * VIEW
        local melee  = 0
        for _, made in ipairs(crew.bodies) do
            melee = made.melee and melee + 1 or melee
        end
        for _, made in ipairs(crew.bodies) do
            if made.melee and made.backed then
                local near   = math.max(1, math.min(combat.adjacent, screen / melee))
                local others = near - 1
                local bonus  = 0
                for index, gain in ipairs(made.flanks) do
                    bonus = bonus + gain * math.max(0, math.min(1, others - index + 1))
                end
                crew.bonus[made] = bonus * others / near
            end
        end
    end
    local flow, shots, tempo, wide = showers(found.mobs, sight, (floor.density or 0) / whole.crowd)
    harm                           = harm + dose + (flow > 0 and soaked(flow * 1000000) / 1000 or 0)
    local spray, thin              = 0, math.huge
    for _, made in ipairs(wide.flow > 0 and crew.bodies or {}) do
        if made ~= lead then
            local pour = soaked(wide.flow * 1000000, made) / 1000
            spray      = spray + pour
            thin       = math.min(thin, pour > 0 and made.member.max_hp / pour or math.huge)
        end
    end
    local covered            = spray <= 0 or tend(crew, spray)
    crew.density             = (floor.density or 0) * found.crowd / whole.crowd
    local spacing            = crew.density > 0 and 1 / math.sqrt(crew.density) or math.huge
    local time               = 0
    local mobs               = {}
    local toll               = 0
    local rate               = #crew.bodies > 1 and 1 + combat.group.bonus or 1
    local seen               = {}
    local top                = 0
    for _, made in ipairs(crew.bodies) do
        local class = made.member.class or "NONE"
        if #crew.bodies > 1 and seen[class] == nil then
            seen[class] = true
            rate        = rate + (combat.group.classes[class] or 0)
        end
        top = math.max(top, made.member.rank or 0)
    end
    local weights, sum = {}, 0
    for index, made in ipairs(crew.bodies) do
        weights[index] = combat.group.decay ^ (top - (made.member.rank or 0))
        sum            = sum + weights[index]
    end
    local base = crew.blow
    for index, entry in ipairs(found.mobs) do
        local mob         = entry.mob
        local strike      = (combat.attacks[mob.attack] or combat.attacks.NONE).seeks == false and (combat.attacks[mob.attack] or combat.attacks.NONE).hits == true and
            (mob.damage or 0) > 0 and (mob.speed or 0) > 0
        local blow        = strike and tactics.soak(rain.blow(mob), lead.member.defense or 0) or 0
        crew.blow         = math.max(base, blow)
        local kill, spent = nil, nil
        if strike == false or tactics.soak(rain.blow(mob, 2), lead.member.defense or 0) < lead.member.max_hp then
            local burden            = harm + (strike and grind(mob, lead.member.defense or 0) * 1000 / mob.speed or 0)
            local dps, used, supply = speed(crew, mob, found.crowd, burden)
            local quick             = dps > 0 and mob.hp / dps or math.huge
            local taken             = burden * quick
            if quick < math.huge and (taken < lead.member.max_hp - crew.blow or burden < supply) and (covered or quick < thin) then
                spent = taken + (used + spray) * quick
                kill  = quick + mending(crew, taken, supply)
            end
        end
        crew.blow = base
        if kill == nil then
            return nil, (combat.attacks[entry.mob.attack] or combat.attacks.NONE).seeks == false and index or nil
        end
        toll      = toll + entry.count * spent
        local exp = 0
        for index, made in ipairs(crew.bodies) do
            local share = math.min(entry.mob.exp * rate * weights[index] / sum, entry.mob.exp) // 1
            exp         = exp + math.min(share, made.member.cap or share)
        end
        local seen        = (combat.attacks[mob.attack] or combat.attacks.NONE).seeks == true and combat.sight.x or 0
        time              = time + entry.count * (kill + math.max(0, spacing - seen) * combat.walk / 1000)
        local farm, money = 0, 0
        for _, drop in ipairs(entry.mob.drops or {}) do
            if (crew.wants or {})[drop.name] ~= nil then
                farm = farm + entry.count * drop.chance * drop.count
            end
            money = money + entry.count * drop.chance * drop.count * (buyers[drop.name] or { price = 0 }).price
        end
        mobs[#mobs + 1] = { id = entry.mob.id, gain = entry.count * exp / #crew.bodies, farm = farm, money = money / #crew.bodies, rezen = entry.rezen / 1000 }
    end
    if tempo ~= nil and pair + tactics.soak(rain.worst(shots, time * 1000 / tempo), lead.member.defense or 0) >= lead.member.max_hp then
        return nil
    end
    for _, made in ipairs(#wide.shots > 0 and crew.bodies or {}) do
        if made ~= lead and tactics.soak(rain.worst(wide.shots, time * 1000 / tempo), made.member.defense or 0) >= made.member.max_hp then
            return nil
        end
    end
    return { time = time, mobs = mobs, toll = toll, spacing = spacing }
end

local function weigh(crew, floor)
    local whole = facts(floor)
    if crew.lead == nil or #whole.mobs == 0 then
        return nil
    end
    local dared = {}
    for _, entry in ipairs(whole.mobs) do
        if (combat.attacks[entry.mob.attack] or combat.attacks.NONE).seeks or M.beats(crew, entry.mob) then
            dared[#dared + 1] = entry
        end
    end
    while #dared > 0 do
        local found, shunned      = rated(crew, floor, whole, dared)
        crew.nursing, crew.nursed = nil, nil
        if found ~= nil or shunned == nil then
            return found
        end
        table.remove(dared, shunned)
    end
    return nil
end

M.burst = burst

function M.beats(crew, mob)
    if crew.lead == nil or (mob.hp or 0) <= 0 then
        return false
    end
    crew.beaten = crew.beaten or {}
    local found = crew.beaten[mob]
    if found == nil then
        local harm  = 0
        local frail = false
        crew.blow   = 0
        if (combat.attacks[mob.attack] or {}).hits == true and (mob.damage or 0) > 0 and (mob.speed or 0) > 0 then
            for _, made in ipairs(crew.bodies) do
                frail = frail or tactics.soak(rain.blow(mob, 2), made.member.defense or 0) + burst(mob, made.member.defense or 0) >= made.member.max_hp
            end
            crew.blow = tactics.soak(rain.blow(mob), crew.lead.member.defense or 0)
            harm      = grind(mob, crew.lead.member.defense or 0) * 1000 / mob.speed + pelted(mob, crew.lead.member.defense or 0)
        end
        crew.density     = 0
        crew.bonus       = {}
        found            = frail == false and pace(crew, mob, 1, harm) ~= nil
        crew.beaten[mob] = found
    end
    return found
end

function M.toll(crew, mob, step)
    if crew.lead == nil or crew.mend <= 0 or (combat.attacks[mob.attack] or combat.attacks.NONE).seeks ~= true or (mob.damage or 0) <= 0 or (mob.speed or 0) <= 0 then
        return nil
    end
    crew.tolls = crew.tolls or {}
    local found = crew.tolls[mob]
    if found == nil then
        local blow  = tactics.soak(rain.blow(mob), crew.lead.member.defense or 0)
        local rate  = grind(mob, crew.lead.member.defense or 0) * 1000 / mob.speed + pelted(mob, crew.lead.member.defense or 0)
        local spray = 0
        for _, made in ipairs(crew.bodies) do
            spray = spray + (made ~= crew.lead and pelted(mob, made.member.defense or 0, "around") or 0)
        end
        local harm = blow
        if M.beats(crew, mob) then
            crew.density = 0
            crew.bonus   = {}
            local kill   = pace(crew, mob, 1, rate)
            harm         = math.max(blow, (rate + spray) * (kill or 0))
        end
        found           = harm / crew.mend / step * (2 * combat.sight.y + 1)
        crew.tolls[mob] = found
    end
    return found
end

function M.site(map)
    if M.maps == nil then
        M.maps = {}
        for _, bundle in ipairs(hunting.bundles) do
            for _, floor in ipairs(bundle.floors) do
                M.maps[floor.map] = M.maps[floor.map] or floor
            end
        end
    end
    return M.maps[map]
end

function M.kind(floor)
    M.kinds    = M.kinds or setmetatable({}, { __mode = "k" })
    local kind = M.kinds[floor]
    if kind == nil then
        local parts = { tostring(floor.density) }
        for _, entry in ipairs(floor.mobs or {}) do
            parts[#parts + 1] = entry.id .. "x" .. entry.count
        end
        kind           = table.concat(parts, " ")
        M.kinds[floor] = kind
    end
    return kind
end

function M.ground(map)
    if M.grounds == nil then
        M.grounds = {}
        for _, bundle in ipairs(hunting.bundles) do
            for _, floor in ipairs(bundle.floors) do
                M.grounds[floor.map] = M.grounds[floor.map] or bundle.floors
            end
        end
    end
    return M.grounds[map]
end

function M.kept(crew, map)
    local floor = M.site(map)
    local found = floor ~= nil and M.floor(crew, floor) or nil
    if found == nil then
        return nil
    end
    if found.kept == nil then
        found.kept = {}
        for _, entry in ipairs(facts(floor).mobs) do
            found.kept[entry.mob.id] = false
        end
        for _, entry in ipairs(found.mobs) do
            found.kept[entry.id] = true
        end
    end
    return found.kept
end

function M.spacing(crew, map)
    local found = M.kept(crew, map) ~= nil and M.floor(crew, M.maps[map]) or nil
    return found ~= nil and found.spacing or nil
end

function M.floor(crew, floor)
    crew.floors = crew.floors or {}
    local key   = facts(floor).key
    local found = crew.floors[key]
    if found == nil then
        found            = weigh(crew, floor) or false
        crew.floors[key] = found
    end
    return found or nil
end

return M
