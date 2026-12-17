local balance = require("crew.data.balance")
local buyers  = require("crew.data.market").buyers
local combat  = require("crew.data.combat")
local hunting = require("crew.data.hunting")
local magic   = require("crew.data.spells")
local state   = require("crew.state")
local items   = require("crew.data.items")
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
    found.melee = found.swing > 0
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

local function pace(crew, mob, crowd, harm, once)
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
            local hit = math.min(dealt(made.swing, mob, crew.curse), mob.hp)
            if hit > 0 then
                lines[#lines + 1] = { body = made, hit = hit, cost = 0, period = crew.swing, busy = crew.swing, count = 1 }
            end
            local cloak = made.cloak
            local veil  = cloak ~= nil and math.min(dealt(made.swing * cloak.rate, mob, crew.curse), mob.hp) or 0
            if veil > hit then
                lines[#lines + 1] = { body = made, hit = veil, cost = cloak.cost, period = crew.swing + crew.beat, busy = crew.swing + crew.beat, count = 1 }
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
        local left, kills, cost = {}, 0, 0
        for _, line in ipairs(list) do
            local time = left[line.body] or 1
            local rate = math.min(1 / line.period, time / line.busy)
            if rate > 0 then
                left[line.body] = time - rate * line.busy
                kills           = kills + rate * line.count * line.hit / mob.hp
                cost            = cost + rate * line.cost
                local life      = 1 / kills
                local taken     = harm * life
                local spent     = cost * life + taken
                local fed       = crew.mend <= 0 and crew.feed ~= nil and cost <= 0 and spent <= crew.feed.kill
                if taken < room and (once == true or spent <= 0 or crew.mend > 0 or fed) then
                    local span = life
                    if once ~= true and fed then
                        span = life + spent / crew.feed.bite * crew.beat
                    elseif once ~= true then
                        span = math.max(life, spent > 0 and spent / crew.mend or 0)
                    end
                    if best == nil or span < best then
                        best, toll = span, spent
                    end
                end
            end
        end
    end
    return best, toll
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
                    found.rank   = math.max(found.rank or 0, mob.damage)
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
    local found, rank = whole, whole.rank or 0
    if #dared < #whole.mobs then
        found, rank = { hits = 0, crowd = 0, mobs = dared }, 0
        for _, entry in ipairs(dared) do
            found.crowd = found.crowd + entry.count
            if (combat.attacks[entry.mob.attack] or {}).seeks == true and (entry.mob.damage or 0) > 0 then
                found.hits   = found.hits + entry.count
                found.period = math.min(found.period or entry.mob.speed, entry.mob.speed)
                rank         = math.max(rank, entry.mob.damage or 0)
            end
        end
    end
    local meal, bites = 0, 0
    for _, entry in ipairs(found.mobs) do
        for _, drop in ipairs(entry.mob.drops or {}) do
            local food = items[drop.name]
            if type(food) == "table" and (food.hp or 0) > 0 and (food.mp or 0) <= 0 then
                meal  = meal + entry.count * drop.chance * drop.count * math.min(food.hp, lead.member.max_hp)
                bites = bites + entry.count * drop.chance * drop.count
            end
        end
    end
    crew.feed  = bites > 0 and { kill = meal / found.crowd, bite = meal / bites } or nil
    local harm = 0
    crew.blow  = 0
    if rank > 0 and found.period ~= nil then
        local blow = tactics.soak(rank, lead.member.defense or 0)
        for _, made in ipairs(crew.bodies) do
            if 2 * tactics.soak(rank, made.member.defense or 0) >= made.member.max_hp then
                return nil
            end
        end
        local rush = 1
        if lead.melee then
            rush = math.max(1, math.min(combat.adjacent, found.hits / found.crowd * (floor.density or 0) * VIEW))
        end
        crew.blow = blow
        harm      = blow * 1000 / found.period * (rush + 1) / 2
    end
    crew.density = (floor.density or 0) * found.crowd / whole.crowd
    local step   = crew.density > 0 and combat.walk / 1000 / math.sqrt(crew.density) or math.huge
    local time   = 0
    local mobs   = {}
    local bonus  = 0
    local toll   = 0
    for _, made in ipairs(crew.bodies) do
        bonus = math.max(bonus, #crew.bodies > 1 and combat.group.bonus[made.member.class] or 0)
    end
    local base = crew.blow
    for index, entry in ipairs(found.mobs) do
        local mob         = entry.mob
        local strike      = (combat.attacks[mob.attack] or combat.attacks.NONE).seeks == false and (combat.attacks[mob.attack] or combat.attacks.NONE).hits == true and
            (mob.damage or 0) > 0 and (mob.speed or 0) > 0
        local blow        = strike and tactics.soak(mob.damage, lead.member.defense or 0) or 0
        crew.blow         = math.max(base, blow)
        local kill, spent = nil, nil
        if 2 * blow < lead.member.max_hp then
            kill, spent = pace(crew, mob, found.crowd, harm + (strike and blow * 1000 / mob.speed or 0))
        end
        crew.blow = base
        if kill == nil then
            return nil, (combat.attacks[entry.mob.attack] or combat.attacks.NONE).seeks == false and index or nil
        end
        toll        = toll + entry.count * spent
        local share = entry.mob.exp * (1 + bonus) // #crew.bodies
        local exp   = 0
        for _, made in ipairs(crew.bodies) do
            exp = exp + math.min(share, made.member.cap or share)
        end
        time              = time + entry.count * (kill + step)
        local farm, money = 0, 0
        for _, drop in ipairs(entry.mob.drops or {}) do
            if (crew.wants or {})[drop.name] ~= nil then
                farm = farm + entry.count * drop.chance * drop.count
            end
            money = money + entry.count * drop.chance * drop.count * (buyers[drop.name] or { price = 0 }).price
        end
        mobs[#mobs + 1] = { id = entry.mob.id, gain = entry.count * exp / #crew.bodies, farm = farm, money = money / #crew.bodies, rezen = entry.rezen / 1000 }
    end
    return { time = time, mobs = mobs, toll = toll }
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
        local found, shunned = rated(crew, floor, whole, dared)
        if found ~= nil or shunned == nil then
            return found
        end
        table.remove(dared, shunned)
    end
    return nil
end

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
                frail = frail or 2 * tactics.soak(mob.damage, made.member.defense or 0) >= made.member.max_hp
            end
            crew.blow = tactics.soak(mob.damage, crew.lead.member.defense or 0)
            harm      = crew.blow * 1000 / mob.speed
        end
        crew.density     = 0
        crew.feed        = nil
        found            = frail == false and pace(crew, mob, 1, harm, true) ~= nil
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
        local blow = tactics.soak(mob.damage, crew.lead.member.defense or 0)
        local harm = blow
        if M.beats(crew, mob) then
            crew.density = 0
            crew.feed    = nil
            local kill   = pace(crew, mob, 1, blow * 1000 / mob.speed, true)
            harm         = math.max(blow, blow * 1000 / mob.speed * (kill or 0))
        end
        found           = harm / crew.mend / step * (2 * combat.sight.y + 1)
        crew.tolls[mob] = found
    end
    return found
end

function M.kept(crew, map)
    if M.maps == nil then
        M.maps = {}
        for _, bundle in ipairs(hunting.bundles) do
            for _, floor in ipairs(bundle.floors) do
                M.maps[floor.map] = M.maps[floor.map] or floor
            end
        end
    end
    local floor = M.maps[map]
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
