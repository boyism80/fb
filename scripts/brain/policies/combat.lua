local growth  = require("brain.data.growth")
local balance = require("brain.data.balance")
local combat  = require("brain.data.combat")
local hunting = require("brain.data.hunting")
local magic   = require("brain.data.spells")

local M = {}

local OFFENSE = { ATTACK = true, AREA = true }

local function truncate(value)
    return value < 0 and math.ceil(value) or math.floor(value)
end

local function resist(mob, kind)
    return (mob.resists or {})[kind] or 0
end

local function amount(value, me)
    if type(value) == "function" then
        return value(me)
    end
    return value or 0
end

function M.mitigate(value, defense, rate)
    local n       = truncate((100 - defense) / 10)
    local percent = -125 + (n * (2 * 14.75 - (n - 1) / 2.0)) / 2.0
    local damage  = value - truncate(percent * (value / 100.0))
    return math.max(0, damage * (1.0 - (rate or 0)))
end

function M.resistance(ward)
    return -math.max(-combat.defense_limit, math.min(combat.defense_limit, ward or 0))
end

function M.accuracy(hit)
    local rate = nil
    if hit >= combat.hit.front then
        rate = combat.hit.max
    elseif hit <= combat.hit.floor then
        rate = combat.hit.min
    else
        rate = combat.hit.min + math.floor((hit - combat.hit.floor) * (combat.hit.max - combat.hit.min) /
            (combat.hit.front - combat.hit.floor))
    end
    return rate / 100.0
end

local function weapon(snap, query)
    for _, slot in ipairs(snap.gear) do
        if slot.type == "WEAPON" and slot.names[1] ~= nil then
            return query.item(slot.names[1])
        end
    end
    return nil
end

local boosts = setmetatable({}, { __mode = "k" })

function M.warding(name)
    local data  = magic.spells[name]
    local boost = data ~= nil and data.boost or {}
    return data ~= nil and data.role == "BUFF" and data.self == false and data.others == true and
        ((boost.damage_derate or 0) > 0 or (boost.buff_phydef or 0) > 0)
end

-- The wards kept up on me, by me or a crewmate: a ward cast on others with no reuse delay (무장, 보호) is counted on
-- me whether it is on this moment or not, as my own kept buffs are. Counted only while it was on, every cast and every
-- end of one changed the build the crew planned for, and the whole crew worked its plan out anew and held its walks
-- 1-3s each time (online 20261115-151147; user 11-16). A member's view carries the set its crew posted.
local kepts = setmetatable({}, { __mode = "k" })

function M.kept(snap)
    if snap.kept ~= nil then
        return snap.kept
    end
    local found = kepts[snap]
    if found ~= nil then
        return found
    end
    found = {}
    local function add(spells)
        for _, learned in ipairs(spells or {}) do
            local data = magic.spells[learned.name]
            if M.warding(learned.name) and data.delay == nil then
                found[learned.name] = true
            end
        end
    end
    add(snap.spells)
    for _, profile in ipairs(snap.party or {}) do
        if profile.self == nil or profile.self.ghost ~= true then
            add(profile.spells)
        end
    end
    kepts[snap] = found
    return found
end

local MODELED = {
    damage_rate = true,
    skill_damage_rate = true,
    buff_hit = true,
    buff_dam = true,
    buff_phydef = true,
    damage_derate = true
}

-- A buff the fight model counts: a boost it reads, a strike multiplier, a splash or an echo.
function M.valued(name)
    local data = magic.spells[name]
    if data == nil then
        return false
    end
    for key in pairs(data.boost or {}) do
        if MODELED[key] then
            return true
        end
    end
    if (magic.multipliers or {})[name] ~= nil or (magic.splashes or {})[name] ~= nil then
        return true
    end
    for _, echo in ipairs(magic.echoes or {}) do
        if echo == name then
            return true
        end
    end
    return false
end

local NONE = {}

function M.ready(snap, name)
    local data = magic.spells[name]
    return data == nil or data.delay == nil or ((snap.buff_left or NONE)[name] or 0) <= 0
end

function M.cooled(cooled, name, now)
    local result = {}
    for key, ends in pairs(type(cooled) == "table" and cooled or NONE) do
        if ends > now then
            result[key] = ends
        end
    end
    local data = magic.spells[name]
    if data ~= nil and type(data.delay) == "number" then
        result[name] = now + data.delay * 1000
    end
    return next(result) ~= nil and result or nil
end

-- A spell that comes off a die roll (금강불체: 30% on the live server, every cast on a debug build) is counted at the
-- odds this bot has seen, from the data's odds as one first try: held to the data's 0.3, a poet on a debug server
-- would weigh as a gamble the guard it always gets.
function M.tallied(rolls, name, hit)
    local result = {}
    for key, entry in pairs(type(rolls) == "table" and rolls or NONE) do
        result[key] = entry
    end
    local seen   = result[name] or { tries = 0, hits = 0 }
    result[name] = { tries = seen.tries + 1, hits = seen.hits + (hit and 1 or 0) }
    return result
end

function M.rolled(snap, name, prior)
    local roll = ((snap.record or {}).memory or {}).rolls
    local seen = type(roll) == "table" and roll[name] or nil
    return ((seen ~= nil and seen.hits or 0) + prior) / ((seen ~= nil and seen.tries or 0) + 1)
end

-- While a guard is on me (금강불체) no blow takes hp: what the mobs beside me deal is counted from the time it ends,
-- as the time a held mob cannot strike is (debuffs.disable), so the danger rises as the guard runs out instead of
-- coming back all at once.
function M.invincible(snap)
    local left = 0
    for name, ms in pairs(snap.buff_left or NONE) do
        local data = magic.spells[name]
        if data ~= nil and data.trigger == "EMERGENCY" then
            left = math.max(left, ms)
        end
    end
    return left
end

function M.covered(snap)
    local left = 0
    for name, ms in pairs(snap.buff_left or NONE) do
        local data = magic.spells[name]
        if data ~= nil and data.trigger == "COVER" then
            left = math.max(left, ms)
        end
    end
    return left
end

function M.cover(snap)
    local emitters = {}
    local function add(buffs, world)
        for _, name in ipairs(buffs or NONE) do
            local data = magic.spells[name]
            if data ~= nil and data.aura ~= nil and world ~= nil and world.map == snap.world.map and world.x ~= nil then
                table.insert(emitters, { aura = data.aura, radius = data.radius or 0, x = world.x, y = world.y })
            end
        end
    end
    add(snap.buffs, snap.world)
    for _, profile in ipairs(snap.party or NONE) do
        add(profile.buffs, profile.world)
    end
    for _, mob in ipairs(#emitters > 0 and snap.world.mobs or NONE) do
        local covered = {}
        for _, emitter in ipairs(emitters) do
            if mob.x ~= nil and math.abs(mob.x - emitter.x) <= emitter.radius and
                math.abs(mob.y - emitter.y) <= emitter.radius then
                covered[emitter.aura] = true
            end
        end
        for name in pairs(covered) do
            local boost = magic.spells[name].boost or NONE
            mob.rate    = (mob.rate or 1) + (boost.damage_rate or 0) / 1000
            mob.derate  = (mob.derate or 1) + (boost.damage_derate or 0) / 1000
        end
    end
    return snap
end

function M.pressure(snap, member, window)
    local total = 0
    if member.world.map ~= snap.world.map or member.world.x == nil then
        return total
    end
    local open = math.max(0, window - M.invincible(member))
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.x ~= nil and M.hits(mob) and (mob.speed or 0) > 0 and
            math.abs(mob.x - member.world.x) + math.abs(mob.y - member.world.y) == 1 then
            local _, high = M.spread(member, mob)
            total = total + high * open / mob.speed
        end
    end
    return total
end

local function compute_buffs(snap)
    local result = { rate = 0, hit = 0, dam = 0, phydef = 0, derate = 1, opener = 1, echo = 1, splash = 0, enchant = 0, skill = 1 }
    local ambush = false
    local echoes = {}
    local active = {}
    for _, name in ipairs(magic.echoes or {}) do
        echoes[name] = true
    end
    for _, name in ipairs(snap.buffs or {}) do
        active[name] = true
    end
    for _, learned in ipairs(snap.spells or {}) do
        local data  = magic.spells[learned.name]
        local boost = data ~= nil and data.boost or {}
        local stats = active[learned.name] and {} or boost
        if data ~= nil and data.role == "BUFF" and data.self ~= false then
            result.rate   = math.max(result.rate, (boost.damage_rate or 0) / 1000)
            result.skill  = result.skill + (boost.skill_damage_rate or 0) / 1000
            result.hit    = result.hit + (stats.buff_hit or 0)
            result.dam    = result.dam + (stats.buff_dam or 0)
            result.phydef = result.phydef + (stats.buff_phydef or 0)
            result.derate = result.derate + (boost.damage_derate or 0) / 1000
            result.opener = math.max(result.opener, magic.multipliers[learned.name] or 1)
            if echoes[learned.name] then
                result.echo = result.echo + 1
            end
            local splash = (magic.splashes or {})[learned.name]
            if splash ~= nil then
                result.splash = result.splash + splash.rate * splash.sides
            end
            if data.trigger == "MANA" and data.surge ~= nil then
                result.surge = { rate = data.surge / (magic.buff_tick or 1), mp = data.mp or 0 }
            elseif data.trigger == "EMERGENCY" then
                result.emergency = {
                    chance = M.rolled(snap, learned.name, data.chance or 1),
                    time   = (data.buff_time or 0) * 1000,
                    mp     = data.mp or 0,
                }
            end
        elseif data ~= nil and data.role == "AMBUSH" then
            ambush = true
        elseif data ~= nil and data.role == "ENCHANT" then
            result.enchant = math.max(result.enchant, data.damage or 0)
        elseif data ~= nil and data.role == "CHARGE" then
            result.charge = {
                chance = math.min(1, (data.chance or 0) + (data.chance_int or 0) * (snap.self.int or 0)),
                cost   = (data.hp_cost or 0) * (snap.self.max_mp or 0),
                floor  = data.hp_floor or 0,
                mp     = data.mp or 0,
            }
        end
    end
    if ambush then
        result.opener = result.opener * magic.back_attack
    end
    for name in pairs(active) do
        local data = magic.spells[name]
        if data ~= nil and data.role == "AURA" then
            local boost   = data.boost or {}
            result.rate   = result.rate + (boost.damage_rate or 0) / 1000
            result.skill  = result.skill + (boost.skill_damage_rate or 0) / 1000
            result.derate = result.derate + (boost.damage_derate or 0) / 1000
        end
    end
    local wards = {}
    for _, name in ipairs(snap.aided or {}) do
        wards[name] = active[name] and "ACTIVE" or "PLANNED"
    end
    for name in pairs(active) do
        local data = magic.spells[name]
        if data ~= nil and data.role == "BUFF" and data.self == false then
            wards[name] = "ACTIVE"
        end
    end
    for _, learned in ipairs(snap.spells or {}) do
        if M.warding(learned.name) then
            wards[learned.name] = wards[learned.name] or "PLANNED"
        end
    end
    for name in pairs(M.kept(snap)) do
        wards[name] = wards[name] or "PLANNED"
    end
    for name, state in pairs(wards) do
        local boost = (magic.spells[name] or {}).boost or {}
        result.derate = result.derate + (boost.damage_derate or 0) / 1000
        if state == "PLANNED" then
            result.phydef = result.phydef + (boost.buff_phydef or 0)
        end
    end
    result.worn = 1
    for name in pairs(active) do
        local boost = (magic.spells[name] or {}).boost or {}
        result.worn = result.worn + (boost.damage_derate or 0) / 1000
    end
    return result
end

function M.warded(buffs, name)
    for _, active in ipairs(buffs or {}) do
        if active:sub(- #name) == name then
            return true
        end
    end
    return false
end

function M.buffs(snap)
    local spells = snap.spells or NONE
    local bybuff = boosts[spells]
    if bybuff == nil then
        bybuff = setmetatable({}, { __mode = "k" })
        boosts[spells] = bybuff
    end
    local buffs = snap.buffs or NONE
    local byaid = bybuff[buffs]
    if byaid == nil then
        byaid = setmetatable({}, { __mode = "k" })
        bybuff[buffs] = byaid
    end
    local aided = snap.aided or NONE
    local found = byaid[aided]
    if found == nil or found.owner_int ~= snap.self.int or found.owner_max ~= snap.self.max_mp then
        found = compute_buffs(snap)
        found.owner_int = snap.self.int
        found.owner_max = snap.self.max_mp
        found.spreads = {}
        byaid[aided] = found
    end
    return found
end

-- The hp a poison's ticks leave a mob (dot_floor) as its bar shows it: the bar counts whole percents, so a mob with
-- more than a hundred times that hp shows its last percent when the ticks stop. Counted at the floor alone, a 흑해골
-- ticked down to 100 of 20,000 showed 1%, looked to hold 100 more for the ticks, and was poisoned again 14 times on
-- one floor (online 20261115-185734, 흑해골굴).
function M.floor(mob, spell)
    return math.max(spell.dot_floor or 0, (mob.hp or 0) / 100)
end

function M.debuffs(snap, mob)
    local result = { defense = 0, dot = 0, dot_time = 0, disable = 0, mp = 0, casts = 0 }
    local function apply(name, cost)
        local data = magic.spells[name]
        if data == nil or data.role ~= "DEBUFF" then
            return
        end
        local chance = 1
        for _, kind in ipairs(data.resists or {}) do
            chance = chance * (1 - resist(mob, kind))
        end
        local time = (data.buff_time or 0) * 1000 * chance
        local used = false
        if (data.stats or {}).buff_phydef ~= nil and data.stats.buff_phydef * chance > result.defense then
            result.defense = data.stats.buff_phydef * chance
            used           = true
        end
        if data.dot ~= nil and data.dot * chance > result.dot then
            result.dot      = data.dot * chance
            result.dot_time = (data.buff_time or 0) * 1000
            used            = true
        end
        if (data.paralysis or data.blind) and time > result.disable then
            result.disable = time
            used           = true
        end
        if used and cost then
            result.mp    = result.mp + (data.mp or 0)
            result.casts = result.casts + 1
        end
    end
    for name in pairs(mob.applied or {}) do
        apply(name, false)
    end
    for name in pairs(mob.assist or {}) do
        apply(name, false)
    end
    if mob.applied == nil then
        for _, learned in ipairs(snap.spells or {}) do
            if (mob.assist or {})[learned.name] == nil then
                apply(learned.name, true)
            end
        end
    end
    return result
end

function M.lasting(name, at, now)
    local spell = magic.spells[name]
    return type(at) ~= "number" or spell == nil or now - at < (spell.buff_time or 0) * 1000
end

function M.marks(snap, oid)
    local names = {}
    local add   = function(marks)
        for name, at in pairs((marks or {})[tostring(oid)] or {}) do
            if M.lasting(name, at, snap.now) then
                names[name] = true
                for _, group in ipairs(combat.debuffs) do
                    local inside = false
                    for _, member in ipairs(group) do
                        inside = inside or member == name
                    end
                    for _, member in ipairs(inside and group or {}) do
                        names[member] = true
                    end
                end
            end
        end
    end
    add(snap.record.memory.marks)
    for _, profile in ipairs(snap.party or {}) do
        add(profile.marks)
    end
    return names
end

function M.exposed(mob, weak)
    if weak.defense == 0 then
        return mob
    end
    local result = {}
    for key, entry in pairs(mob) do
        result[key] = entry
    end
    result.defense = (mob.defense or 0) + weak.defense
    return result
end

function M.strike(snap, query, mob, density, weaken, extra)
    local buffs = M.buffs(snap)
    local model = weapon(snap, query)
    local range = combat.bare
    local bonus = 0
    if model ~= nil and model.small ~= nil then
        range = mob.size == "LARGE" and model.large or model.small
        bonus = buffs.enchant
    end
    local base     = (math.max(1, range.min) + math.max(range.min, range.max)) / 2.0 + bonus
    local rate     = 1.0 + buffs.rate + ((snap.self.dam or 0) + buffs.dam) * combat.dam
    local critical = 1.0 + combat.critical.chance * (combat.critical.factor - 1)
    local defense  = (mob.defense or 0) + (weaken or 0)
    local occupied = extra ~= nil and math.min(1, extra / math.max(combat.adjacent - 1, 1)) or (density or 0)
    local spread   = 1 + buffs.splash * occupied
    return M.accuracy((snap.self.hit or 0) + buffs.hit) * M.mitigate(base, defense, resist(mob, "PHYSICAL")) * rate *
        critical * buffs.echo * spread / (mob.derate or 1)
end

function M.attack(mob)
    return combat.attacks[mob.attack] or combat.attacks.NONE
end

function M.hits(mob)
    return M.attack(mob).hits
end

function M.seeks(mob)
    return M.attack(mob).seeks
end

function M.striking(mob)
    local ratio = mob.ratio or 1
    return ratio > 0 and math.max(0, ratio - M.attack(mob).flee) / ratio or 0
end

-- The tiles a spell strikes at a cast, the one its mob stands on among them (caught, battle swept).
function M.span(spell)
    if spell.cone ~= nil then
        return #spell.cone
    elseif spell.role ~= "AREA" then
        return 1
    elseif spell.sight == true then
        return (2 * combat.sight.x + 1) * (2 * combat.sight.y + 1)
    elseif spell.box ~= nil then
        return (2 * spell.box.x + 1) * (2 * spell.box.y + 1)
    end
    return spell.type == "TARGET" and combat.adjacent + 1 or combat.adjacent
end

function M.caught(snap, mob, spell)
    local found = {}
    for _, other in ipairs(snap.world.mobs or {}) do
        local hit = false
        if other.x == nil or other.oid == mob.oid then
            hit = false
        elseif spell.sight == true then
            hit = math.abs(other.x - snap.world.x) <= combat.sight.x and
                math.abs(other.y - snap.world.y) <= combat.sight.y
        elseif spell.box ~= nil then
            hit = math.abs(other.x - snap.world.x) <= spell.box.x and math.abs(other.y - snap.world.y) <= spell.box.y
        elseif spell.type == "TARGET" then
            hit = mob.x ~= nil and math.abs(other.x - mob.x) + math.abs(other.y - mob.y) == 1
        else
            hit = math.abs(other.x - snap.world.x) + math.abs(other.y - snap.world.y) == 1
        end
        if hit then
            table.insert(found, other)
        end
    end
    return found
end

function M.spread(snap, mob)
    if M.hits(mob) == false or mob.damage == nil then
        return 0, 0
    end
    local buffs   = M.buffs(snap)
    local defense = (snap.self.phydef or 0) - buffs.phydef
    local least   = (mob.least or mob.damage) * (mob.rate or 1)
    local most    = mob.damage * (mob.rate or 1)
    local table_  = buffs.spreads[defense]
    if table_ == nil then
        table_ = {}
        buffs.spreads[defense] = table_
    end
    local key   = least * 1000003 + most
    local found = table_[key]
    if found == nil then
        found = { M.mitigate(least, defense, 0) / buffs.derate, M.mitigate(most, defense, 0) / buffs.derate }
        table_[key] = found
    end
    return found[1], found[2]
end

local function worn_spread(snap, mob)
    if M.hits(mob) == false or mob.damage == nil then
        return 0, 0
    end
    local worn = M.buffs(snap).worn
    local rate = mob.rate or 1
    return M.mitigate((mob.least or mob.damage) * rate, snap.self.phydef or 0, 0) / worn,
        M.mitigate(mob.damage * rate, snap.self.phydef or 0, 0) / worn
end

local function typical(low, high)
    return (low + high) / 2.0 * (1 + combat.critical.chance * (combat.critical.factor - 1))
end

function M.imminent(snap, attackers)
    local open = math.max(0, M.cast(snap) - M.invincible(snap))
    if open <= 0 then
        return 0
    end
    local behind = ((magic.back_attack or 1) - 1) / math.max(combat.adjacent - 1, 1)
    local worst  = 0
    local flow   = 0
    local count  = 0
    for _, attacker in ipairs(attackers) do
        count = count + attacker.count
    end
    local back = count > 1 and (magic.back_attack or 1) or 1
    for _, attacker in ipairs(attackers) do
        local low, high = worn_spread(snap, attacker.mob)
        worst = math.max(worst, high * combat.critical.factor * back)
        if (attacker.mob.speed or 0) > 0 then
            flow = flow + attacker.count * typical(low, high) / attacker.mob.speed * (1 + behind)
        end
    end
    return worst + flow * open
end

function M.spike(snap, attackers)
    local open = math.max(0, M.cast(snap) - M.invincible(snap))
    if open <= 0 then
        return 0
    end
    local behind = ((magic.back_attack or 1) - 1) / math.max(combat.adjacent - 1, 1)
    local worst  = 0
    local flow   = 0
    local count  = 0
    for _, attacker in ipairs(attackers) do
        count = count + attacker.count
    end
    local back = count > 1 and (magic.back_attack or 1) or 1
    for _, attacker in ipairs(attackers) do
        local _, high = M.spread(snap, attacker.mob)
        worst = math.max(worst, high * combat.critical.factor * back)
        if (attacker.mob.speed or 0) > 0 then
            flow = flow + attacker.count * M.blow(snap, attacker.mob) / attacker.mob.speed * (1 + behind)
        end
    end
    return worst + flow * open
end

function M.blow(snap, mob)
    local low, high = M.spread(snap, mob)
    return (low + high) / 2.0 * (1 + combat.critical.chance * (combat.critical.factor - 1))
end

local function normal(z)
    local t    = 1 / (1 + 0.3275911 * math.abs(z) / math.sqrt(2))
    local tail = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))) *
        math.exp(-z * z / 2) / 2
    return z >= 0 and 1 - tail or tail
end

local function above(low, high, hp)
    if high <= low then
        return high >= hp and 1 or 0
    end
    return math.max(0, math.min(1, (high - hp) / (high - low)))
end

function M.reaches(count, low, high, hp)
    if count <= 0 or high <= 0 then
        return 0
    elseif hp <= 0 or count == math.huge then
        return 1
    end
    local chance = combat.critical.chance
    local factor = combat.critical.factor
    local single = (1 - chance) * above(low, high, hp) + chance * above(low * factor, high * factor, hp)
    if count <= 1 then
        return count * single
    end
    local mean  = count * (low + high) / 2 * (1 + chance * (factor - 1))
    local width = high - low
    local sd    = math.sqrt(count * width * width / 12)
    local total = sd > 0 and 1 - normal((hp - mean) / sd) or (mean >= hp and 1 or 0)
    return math.max(total, 1 - (1 - single) ^ count)
end

function M.lethal(snap, mob, window, hp)
    local low, high = M.spread(snap, mob)
    local speed     = mob.speed
    if window <= 0 or high <= 0 or speed == nil or speed <= 0 then
        return 0
    elseif window == math.huge then
        return 1
    end
    local count = window / speed
    local whole = math.floor(count)
    local part  = count - whole
    return (1 - part) * M.reaches(whole, low, high, hp) + part * M.reaches(whole + 1, low, high, hp)
end

function M.capped(snap, exp)
    local levels = growth[snap.self.class]
    local now    = levels ~= nil and levels[snap.self.level] or nil
    if now == nil or levels[snap.self.level + 1] == nil then
        return exp
    end
    return math.min(exp, ((levels[snap.self.level + 1].exp - now.exp) / 100.0 * combat.exp_limit + 1) // 1)
end

function M.can_cast(snap)
    return snap.self.riding ~= true and snap.world.no_spell ~= true
end

function M.gain(mob, snap)
    local known = hunting.mobs[mob.id]
    local exp   = mob.exp or (known ~= nil and known.exp) or 0
    if snap == nil then
        return exp
    end
    return M.capped(snap, exp / (1 + #(snap.party or {}))) * (1 + #(snap.party or {}))
end

function M.surrounding(extra)
    return 1 + math.min(combat.adjacent - 1, extra or 0)
end

local choices = setmetatable({}, { __mode = "k" })

local function worn_weapon(snap)
    for _, slot in ipairs(snap.gear or {}) do
        if slot.type == "WEAPON" and slot.names[1] ~= nil then
            return slot.names[1]
        end
    end
    return nil
end

-- The crewmates a group heal reaches: alive, on my map and in my sight, as the server finds them (spell.heal_group).
-- A crewmate is told of by its profile, which holds no crew of its own, so it posts the count it sees around it.
function M.reached(snap)
    if snap.party == nil then
        return snap.reached or 0
    end
    local count = 0
    for _, member in ipairs(snap.party or {}) do
        local world = member.world or {}
        if (member.self or {}).ghost ~= true and world.map == snap.world.map and world.x ~= nil and snap.world.x ~= nil and
            math.abs(world.x - snap.world.x) <= combat.sight.x and math.abs(world.y - snap.world.y) <= combat.sight.y then
            count = count + 1
        end
    end
    return count
end

local function compute(snap, mob, extra)
    local me       = {
        hp = snap.self.hp,
        mp = snap.self.mp or 0,
        max_mp = snap.self.max_mp or snap.self.mp or 0,
        weapon = worn_weapon(snap),
        crew = M.reached(snap),
    }
    local result   = { offense = {}, heal = {}, group = {}, strike = {}, lane = {} }
    local boosted  = M.buffs(snap).skill / (mob.derate or 1)
    local replaced = {}
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        for _, name in ipairs(data ~= nil and data.replaces or {}) do
            replaced[name] = true
        end
    end
    for _, learned in ipairs(snap.spells or {}) do
        local data = magic.spells[learned.name]
        if data ~= nil and OFFENSE[data.role] and (data.limit == nil or (mob.hp or 0) <= data.limit) then
            local value = data.physical == true and
                M.mitigate(amount(data.damage, me), mob.defense or 0, resist(mob, "PHYSICAL")) or
                M.mitigate(amount(data.damage, me), M.resistance(mob.ward), resist(mob, "MAGIC"))
            local hits  = 1
            if data.role == "AREA" and data.sight == true then
                hits = 1 + (extra or 0)
            elseif data.role == "AREA" and data.type == "NORMAL" then
                hits = M.surrounding(extra)
            end
            table.insert(result.offense, {
                name   = learned.name,
                damage = value * (1 - resist(mob, "SPELL")) * hits * boosted,
                mp     = amount(data.mp, me),
                hp     = -amount(data.hp_spend or 0, me),
                front  = data.front == true,
                delay  = amount(data.delay, me),
            })
        elseif data ~= nil and data.role == "HEAL" then
            -- A group heal lands on my crewmates and never on me (spell.heal_group_baekho), so it is kept off the
            -- heals I may cast on myself.
            table.insert(data.group == true and result.group or result.heal, {
                name   = learned.name,
                hp     = amount(data.hp, me),
                mp     = amount(data.mp, me),
                others = data.self ~= true,
                delay  = amount(data.delay, me),
            })
        elseif data ~= nil and data.role == "STRIKE" and replaced[learned.name] ~= true then
            local value = M.mitigate(amount(data.damage, me), mob.defense or 0, resist(mob, "PHYSICAL"))
            table.insert(result.strike, {
                name   = learned.name,
                damage = value * boosted,
                hp     = amount(data.hp, me),
                mp     = amount(data.mp, me),
                reach  = data.reach or 1,
                front  = data.front == true,
                dash   = data.dash ~= nil,
                clear  = data.clear,
                cone   = data.cone,
                delay  = amount(data.delay, me),
            })
            if data.clear ~= nil then
                table.insert(result.lane, result.strike[#result.strike])
            end
        end
    end
    return result
end

function M.options(snap, mob, extra)
    local spells = snap.spells
    if spells == nil then
        return compute(snap, mob, extra)
    end
    local byspell = choices[spells]
    if byspell == nil then
        byspell = setmetatable({}, { __mode = "k" })
        choices[spells] = byspell
    end
    local bymob = byspell[mob.id or mob]
    if bymob == nil then
        bymob = {}
        byspell[mob.id or mob] = bymob
    end
    local stats   = string.format("%s|%s|%s|%s|%s", tostring(mob.defense), tostring(mob.ward), tostring(extra),
        tostring(mob.derate), M.buffs(snap).skill)
    local byextra = bymob[stats]
    if byextra == nil then
        byextra = {}
        bymob[stats] = byextra
    end
    -- Kept by the exact HP and MP: a spell whose damage follows HP (필살검무) came out for 2613.56 where 2613.6 was
    -- asked while the two shared a whole-number key, so which one was kept hung on which was asked first.
    local byhp = byextra[snap.self.hp]
    if byhp == nil then
        byhp = {}
        byextra[snap.self.hp] = byhp
    end
    local key   = (snap.self.mp or 0) .. "|" .. M.reached(snap)
    local found = byhp[key]
    if found == nil then
        found = compute(snap, mob, extra)
        byhp[key] = found
    end
    return found
end

local function best(choices, mp, field, hp)
    local found = nil
    for _, choice in ipairs(choices) do
        local spend = -(choice.hp or 0)
        if choice.mp <= mp and choice[field] > 0 and (hp == nil or spend <= 0 or spend < hp) and
            (found == nil or choice[field] > found[field]) then
            found = choice
        end
    end
    return found
end

-- A fight is worked out with the spells cast over and over. One that spends all the mana (헬파이어) is cast now and
-- then, between its delays and refills (user 11-15: the hunt goes on as it would without it meanwhile), so it is left
-- out here and weighed as a strike of its own when it can be cast (battle.candidates). Taken as the strongest spell,
-- a fight was one cast of it and blows after, the mana gone.
local function sustained(options)
    if options.sustained == nil then
        local found = {}
        for _, choice in ipairs(options.offense) do
            local spell = magic.spells[choice.name]
            if spell == nil or spell.drain ~= true then
                table.insert(found, choice)
            end
        end
        options.sustained = found
    end
    return options.sustained
end

local function volley(options, mp, left, hp)
    local casts   = 0
    local spent   = 0
    local offense = sustained(options)
    local spell   = best(offense, mp, "damage", hp)
    while spell ~= nil and left > 0 do
        local count = math.ceil(left / spell.damage)
        local spend = -(spell.hp or 0)
        if spell.mp > 0 then
            count = math.min(count, math.floor(mp / spell.mp))
        end
        if spend > 0 then
            count = math.min(count, math.ceil(hp / spend) - 1)
        end
        left  = left - count * spell.damage
        mp    = mp - count * spell.mp
        hp    = hp - count * math.max(spend, 0)
        spent = spent + count * math.max(spend, 0)
        casts = casts + count
        spell = count > 0 and best(offense, mp, "damage", hp) or nil
    end
    return left, mp, casts, spent
end

-- Nothing in this model gives back the hp a spell costs: its heals are paid from mp, and crew support is credited
-- only after the fight by survival. Counting a spell paid with hp against eating a dose every cast planned 40
-- 금강퇴 per mob for a lv81 rogue and sent it to 인어장군굴 (run 20261109-121438); counting it against the crew
-- aid planned a poet's hp down to nothing and charged under three skeletons (state charge_under_attack).
function M.bloodless(options)
    local offense = {}
    for _, choice in ipairs(options.offense) do
        if (choice.hp or 0) >= 0 then
            table.insert(offense, choice)
        end
    end
    return { offense = offense, heal = options.heal, group = options.group, strike = options.strike }
end

function M.plain(options, mp, left, cast, melee, hp)
    local casts = 0
    left, mp, casts = volley(options, mp, left, hp)
    local time = casts * cast
    if left > 0 then
        if melee <= 0 then
            return math.huge
        end
        time = time + left / melee
    end
    return time
end

function M.opener(snap, mob)
    return best(M.options(snap, mob).strike, snap.self.mp or 0, "damage")
end

local function landed(time, disable, speed, blow, mob)
    if speed == nil or speed <= 0 then
        return 0
    end
    local delay = mob ~= nil and mob.attack == "RETALIATE" and speed / 2 or 0
    return math.max(0, time - disable - delay) * M.striking(mob) / speed * blow
end

function M.interval()
    return 1000 / math.min(balance.cast_rate, magic.cast_rate)
end


function M.cast(snap)
    return math.max(M.interval(), (snap.pace or {}).cast or 0)
end

function M.cooldown(snap)
    local casted = snap.self.casted
    if casted == nil then
        return 0
    end
    return math.max(0, M.interval() - casted)
end

function M.backswing(snap)
    local swung = snap.self.swung
    if swung == nil then
        return 0
    end
    return math.max(0, math.min(combat.swing, combat.swing - swung))
end

function M.swinging(snap, action)
    if action.kind ~= ACTION.ATTACK or action.maneuver == nil or action.maneuver.kind ~= MANEUVER.SWING then
        return false
    end
    for _, mob in ipairs(snap.world.mobs or {}) do
        if mob.oid == action.oid and mob.x ~= nil then
            return math.abs(mob.x - snap.world.x) + math.abs(mob.y - snap.world.y) == 1
        end
    end
    return false
end

function M.casting(action)
    return action.kind == ACTION.CAST or (action.maneuver ~= nil and action.maneuver.kind == MANEUVER.CAST)
end

local outcomes = setmetatable({}, { __mode = "k" })

-- Debuffs are kept by their names. A mob with no word of what is on it has my own debuffs planned against it and one
-- known to bear none has not, so the two keep apart: kept as one, whichever was asked first answered both, and a
-- warrior chose 웅담 or a swing on the same mob by whether the danger checks had fought it first (offline audit, run
-- 17:06). A crew's table is no key either: it goes with its crew and its address comes back for another.
local function names_key(names)
    if names == nil then
        return "?"
    end
    local sorted = {}
    for name in pairs(names) do
        sorted[#sorted + 1] = name
    end
    table.sort(sorted)
    return table.concat(sorted, ",")
end

local rooms = setmetatable({}, { __mode = "k" })

-- The tiles a walk from a tile reaches before any mob that strikes is beside them, within my sight, as the mobs
-- beyond it are unknown: a mob that comes for me walks a tile a speed to reach a tile's side, and one that comes for
-- another or for nobody strikes the tiles beside it where it stands (party.chaser). The fewer they are, the sooner a
-- walk off the mobs runs out of tiles (user 11-19: kite so as never to be shut in): a 검황 that stepped off its mob
-- tile by tile was shut in by six 흉노 at 41% of its hp with no side tile free, and fled (offline profile trio3 seed 2,
-- 143s, run 20261119-111305).
function M.room(snap, query, from)
    local known = rooms[snap]
    if known == nil then
        local party  = require("brain.policies.party")
        local held   = {}
        local coming = {}
        local still  = {}
        for _, tile in ipairs(snap.world.occupied or {}) do
            held[tile.x .. "," .. tile.y] = true
        end
        for _, mob in ipairs(snap.world.mobs or {}) do
            if mob.x ~= nil then
                held[mob.x .. "," .. mob.y] = true
                if M.hits(mob) and (mob.speed or 0) > 0 then
                    local chaser = party.chaser(snap, mob, snap.world)
                    local own    = chaser ~= nil and chaser.name == snap.self.name and
                        (M.seeks(mob) or ((snap.record.memory.battle or {}).oid == mob.oid))
                    table.insert(own and coming or still, mob)
                end
            end
        end
        known       = { held = held, coming = coming, still = still, tiles = {} }
        rooms[snap] = known
    end
    local key = from.x .. "," .. from.y
    if known.tiles[key] == nil then
        local step  = snap.pace.step or combat.walk
        local start = math.abs(from.x - snap.world.x) + math.abs(from.y - snap.world.y)
        local function mine(x, y, walked)
            if math.abs(x - snap.world.x) > combat.sight.x or math.abs(y - snap.world.y) > combat.sight.y or
                (known.held[x .. "," .. y] ~= nil and (x ~= snap.world.x or y ~= snap.world.y)) or
                (query.floor ~= nil and query.floor(snap.world.map, x, y) == false) or
                (query.warp ~= nil and query.warp(snap.world.map, x, y)) then
                return false
            end
            for _, mob in ipairs(known.still) do
                if math.abs(x - mob.x) + math.abs(y - mob.y) <= 1 then
                    return false
                end
            end
            for _, mob in ipairs(known.coming) do
                if walked * step >= math.max(0, math.abs(x - mob.x) + math.abs(y - mob.y) - 1) * mob.speed then
                    return false
                end
            end
            return true
        end
        local count = 0
        if mine(from.x, from.y, start) then
            local seen  = { [key] = true }
            local queue = { { x = from.x, y = from.y, walked = start } }
            local head  = 1
            while head <= #queue do
                local at = queue[head]
                head     = head + 1
                count    = count + 1
                for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                    local x, y = at.x + side[1], at.y + side[2]
                    local id   = x .. "," .. y
                    if seen[id] == nil then
                        seen[id] = true
                        if mine(x, y, at.walked + 1) then
                            table.insert(queue, { x = x, y = y, walked = at.walked + 1 })
                        end
                    end
                end
            end
        end
        known.tiles[key] = count
    end
    return known.tiles[key]
end

-- How long I can step off the mob beside me as it acts: a free tile off every mob that strikes lets me step away
-- once the strike is cast, and the mob spends its next action walking after me, a mob acting once a speed (user
-- 11-19: strike, step off, strike again as it comes back), so its blows land only after that action, and stepping
-- off as they act none of the others lands one either (user 11-19: four at most are beside me at once). Each step
-- takes a tile the mobs have not shut, so the steps last as long as the room of the freest side tile (room), a step
-- an action of the mob: counted as lasting the whole fight wherever one tile was free, a 검황 struck from a thin bar
-- in a pocket of 흉노 that shut it in a moment later (offline profile trio3 seed 2, 143s, run 20261119-111305).
function M.kiting(snap, query, mob)
    if mob.x == nil or not M.hits(mob) or (mob.speed or 0) <= 0 then
        return 0
    end
    local held = {}
    for _, tile in ipairs(snap.world.occupied or {}) do
        held[tile.x .. "," .. tile.y] = true
    end
    for _, other in ipairs(snap.world.mobs or {}) do
        if other.x ~= nil then
            held[other.x .. "," .. other.y] = true
        end
    end
    local most = 0
    for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local x, y = snap.world.x + side[1], snap.world.y + side[2]
        local clear = held[x .. "," .. y] == nil and (query.floor == nil or query.floor(snap.world.map, x, y))
        for _, other in ipairs(clear and snap.world.mobs or {}) do
            clear = clear and (other.x == nil or not M.hits(other) or math.abs(x - other.x) + math.abs(y - other.y) > 1)
        end
        if clear then
            most = math.max(most, M.room(snap, query, { x = x, y = y }))
        end
    end
    return most * mob.speed
end

-- What I can do while my bar fills between the strikes of the fight ahead of the blow I strike now (design 10.5),
-- each with the hp it brings back a millisecond past the blows (net), the damage it deals and the mana it spends: a
-- swing beside the mob takes its blows; a step off it as it acts makes it spend that action walking after me, so
-- its blows stop and a step's walk is cut from the swings (user 11-19: strike, step off, strike again as it comes
-- back), and so do those of the others closing in but the ones that keep up with my steps (ahead.chase; user 11-19:
-- three closing in or a hundred, stepping off none of them lands a blow); a heal of my own costs a cast for its hp.
-- The crew's steady heals flow through all of them alike.
local function waiting(ahead, mob, blow, melee, cast, heal)
    local blows = (mob.speed or 0) > 0 and M.striking(mob) / mob.speed * blow or 0
    local found = { { net = ahead.crew - blows - ahead.crowd, deal = melee, mana = 0, heals = 0 } }
    if (ahead.kite or 0) > 0 and blows > 0 and mob.speed > combat.walk then
        table.insert(found, {
            net = ahead.crew - (ahead.chase or 0),
            deal = melee * (1 - combat.walk / mob.speed),
            mana = 0,
            heals = 0,
            kite = true
        })
    end
    if heal ~= nil and heal.hp > 0 then
        table.insert(found, {
            net = ahead.crew + heal.hp / cast - blows - ahead.crowd,
            deal = 0,
            mana = (heal.mp or 0) / cast,
            heals = heal.hp / cast
        })
    end
    return found, blows
end

-- The fight ahead of the blow I strike now with all that comes in and goes out of my bar counted once (design 10.3):
-- the crew's steady heals and mine against the blows of the mob and of those closing in and the hp my strikes spend.
-- Where that leaves me short, the gap is closed by the cheapest a point of hp first, in the time it costs: a step off
-- the mob, a heal of my own, or a dose, which survival.settle drinks; so a heal of my own is cast only where it is
-- the cheapest left (user 11-19: a cast of 333ms for a heal the crew's dwarf is no choice).
local function cover(snap, ahead, mob, blow, cast, heal, fight)
    local recovery = require("brain.policies.recovery")
    local time     = fight.time
    local kited    = fight.kited
    local mended   = fight.mended
    local mp       = fight.mp
    local standing = math.max(0, time - kited)
    local shed     = ahead.crowd - (ahead.chase or 0)
    local function account()
        local taken = landed(time - kited, fight.spared, mob.speed, blow, mob) + fight.spent + ahead.crowd * time -
            shed * kited
        return taken, ahead.crew * time + mended
    end
    local taken, healed = account()
    local dose          = math.huge
    for _, found in ipairs(recovery.doses(snap, "hp")) do
        if found.count > 0 and found.amount > 0 then
            dose = math.min(dose, cast / found.amount)
        end
    end
    local slow    = (ahead.kite or 0) > 0 and fight.blows > 0 and (mob.speed or 0) > combat.walk and
        combat.walk / mob.speed or nil
    local stepped = slow ~= nil and fight.blows + shed - (fight.blows + ahead.crowd - ahead.crew) * slow or 0
    local step    = stepped > 0 and slow / stepped or math.huge
    local gain    = heal ~= nil and heal.hp > 0 and heal.hp + (ahead.crew - fight.blows - ahead.crowd) * cast or 0
    local mend    = gain > 0 and cast / gain or math.huge
    while taken - healed >= snap.self.hp do
        local short = taken - healed - snap.self.hp + 1
        if stepped > 0 and step <= math.min(mend, dose) and standing > 0 and kited < ahead.kite then
            local walked = math.min(standing, short / stepped, ahead.kite - kited)
            kited        = kited + walked
            standing     = standing - walked
            time         = time + walked * slow
        elseif mend < dose and heal.mp <= mp and (heal.mp > 0 or gain > 0) then
            local count = math.ceil(short / gain)
            if heal.mp > 0 then
                count = math.min(count, math.floor(mp / heal.mp))
            end
            if count <= 0 then
                break
            end
            mended = mended + count * heal.hp
            mp     = mp - count * heal.mp
            time   = time + count * cast
        else
            break
        end
        taken, healed = account()
    end
    return taken, healed, time, mp
end

local function compute_outcome(snap, query, mob, density, aid, extra, ahead)
    local cast  = M.cast(snap)
    local mp    = snap.self.mp or 0
    local hp    = snap.self.hp
    local time  = 0
    local casts = 0
    local weak  = M.debuffs(snap, mob)
    if weak.mp > mp then
        weak = { defense = 0, dot = 0, dot_time = 0, disable = 0, mp = 0, casts = 0 }
    end
    mp    = mp - weak.mp
    time  = time + weak.casts * cast
    casts = casts + weak.casts

    local exposed = M.exposed(mob, weak)
    local strike  = mob.walled ~= true and M.strike(snap, query, exposed, density, nil, extra) or 0
    local blow    = M.blow(snap, mob)
    local buffs   = M.buffs(snap)
    local melee   = math.max(strike / combat.swing,
        buffs.opener > 1 and strike * buffs.opener / (2 * cast + combat.swing) or 0)
    local options = M.bloodless(M.options(snap, exposed, extra))
    -- A strike cast down a clear lane at its reach (초혼비무, 쇄혼비무) is a bonus taken where the lane is there, so the
    -- fight ahead of the blow I strike now goes on without it: counted in, a 검황's next blow always ended its 흉노평민
    -- and its 백호참 came out worth no more than a swing (user 11-17, 11-18). The grounds and the crews are weighed with
    -- it as before: left out there too, every crew of a 검황 left 흉노족5 for 도삭산층 and a 전사·도사·법사 crew made
    -- 0.1M in ten minutes (online 20261118-061445).
    if ahead then
        local kept = {}
        for _, choice in ipairs(options.strike) do
            if choice.clear == nil then
                table.insert(kept, choice)
            end
        end
        options = { offense = options.offense, heal = options.heal, group = options.group, strike = kept }
    end
    local left  = (mob.hp or 0) * (mob.ratio or 1)
    local ready = {}
    for _, choice in ipairs(options.strike) do
        if M.ready(snap, choice.name) then
            table.insert(ready, choice)
        end
    end
    local opener = mob.walled ~= true and best(ready, mp, "damage") or nil
    -- A strike on its delay comes back when the delay ends, the swings filling the wait: left out of the fight, a
    -- 검황 whose 어검술 would be on its delay once cast found the rest of the fight all swings and swung instead
    -- (brain unit test, user 11-18).
    local paused = 0
    if opener == nil and mob.walled ~= true and melee > 0 then
        local wait = math.huge
        for _, choice in ipairs(options.strike) do
            local ms = (snap.buff_left or NONE)[choice.name] or 0
            if ms > 0 and ms < wait and choice.mp <= mp and choice.damage > 0 then
                opener, wait = choice, ms
            end
        end
        if opener ~= nil and melee * wait < left then
            left   = left - melee * wait
            time   = time + wait
            paused = wait * melee / math.max(strike, 1e-9)
        else
            opener = nil
        end
    end
    local spent = 0
    local rival = left / math.max(M.plain(options, mp, left, cast, melee, hp), 1e-9)
    local heal  = best(options.heal, mp, "hp")
    local waits = { { net = aid or 0, deal = melee, mana = 0, heals = 0 } }
    local blows = 0
    if ahead then
        waits, blows = waiting(ahead, mob, blow, melee, cast, heal)
    end
    local mend = 0
    for _, wait in ipairs(waits) do
        mend = math.max(mend, wait.net)
    end
    -- A strike saves only the time its damage takes off the mob, never more than the hp the mob has left: counted
    -- whole, the less hp a mob had left the surer its 건곤대나이 paid, and a warrior spent 3179 hp on a mob one spell
    -- ended (brain unit test, warrior63 at a twentieth of a mob's hp).
    local repays = opener ~= nil and (opener.hp <= 0 or
        mend > 0 and math.min(opener.damage, left) / math.max(rival, 1e-9) >= opener.hp / mend)
    local before = { left = left, mp = mp, hp = hp, time = time, spent = spent, casts = casts }
    local struck = false
    if opener ~= nil and repays and hp - opener.hp > blow then
        left   = left - opener.damage
        mp     = mp - opener.mp
        hp     = hp - opener.hp
        spent  = opener.hp
        time   = time + cast
        casts  = casts + 1
        struck = true
    end
    local cycler = nil
    local period = 0
    local cycle  = 0
    local pace   = waits[1]
    -- The strikes the heals pay for in the rest of the fight are cast as soon as the bar holds the strike and a blow
    -- after it, the heals refilling what each spent and the swings filling the waits (user 11-28: strike once the hp
    -- after it outlasts the next blow, never waiting for the full bar). Cast from the full bar only, a strike now left
    -- the rest of the fight a wait for the whole bar, so a 검황 beside one 흉노평민 at 39% swung from 34% to 84% of its
    -- hp for 5.2s before its 백호참 (online 20261128-051626, 05:24:26-31; replayed at half its bar, the 백호참 now
    -- planned 5.7s against 4.1s for the swing, where a second 백호참 from 28% of the bar ended the mob). Only the fight
    -- ahead of the blow I strike now is weighed so: the grounds, the dangers and the rescues weighed with it changed
    -- their plans and moves, twenty brain unit tests failed (user 11-19: only for the strike).
    -- Where the heals bring back more within a cast than a strike spends, the bar climbs between the casts and a
    -- strike from a fuller bar deals more in the same cast, so the strikes from the bar the heals keep up within a cast
    -- are weighed beside those from the bar I hold, the sooner end taken: from the bar a strike left alone, a warrior
    -- whose poet heals 15,004 a second against its 7,004 hp swung at full hp where its 건곤대나이 ended the 지해골
    -- sooner (brain unit test, warrior93 beside poet94).
    local stand  = waits[1].net
    local topped = options.strike
    local level  = {}
    if ahead and mend > 0 then
        topped = {}
        local function raised(choice, from)
            if from <= hp then
                return choice
            end
            for _, found in ipairs(M.options(setmetatable({
                self = setmetatable({ hp = from }, { __index = snap.self })
            }, { __index = snap }), exposed, extra).strike) do
                if found.name == choice.name and found.clear == nil then
                    level[found] = from
                    return found
                end
            end
            return nil
        end
        for _, choice in ipairs(options.strike) do
            local cost = (magic.spells[choice.name] or {}).hp_cost or 0
            if cost > 0 and cost < 1 then
                local need = math.min(snap.self.max_hp, math.max(hp, blow / (1 - cost)))
                local kept = math.min(snap.self.max_hp, math.max(need, stand * cast / cost))
                table.insert(topped, raised(choice, need))
                if kept > need then
                    table.insert(topped, raised(choice, kept))
                end
            else
                table.insert(topped, choice)
            end
        end
    end
    -- A strike that spends my whole bar (동귀어진) leaves nothing for the next blow, so the rest of the fight never repeats
    -- it: cycled, it spent all but ten of a 검황's full bar a cycle, and the refill it waited for weighed every strike
    -- before it as a loss (brain unit probe, 11-19). Kept out by the blows instead, 건곤대나이 and 어검술 that leave a third
    -- dropped out of the plans of low warriors and their crews' grounds changed (brain unit test, 11-19).
    -- A strike and the wait for my bar after it are one turn. In the fight ahead of the blow I strike now the turn and
    -- its wait are the ones that end the fight the soonest, the mana the wait leaves the strikes counted: picked by
    -- what a turn deals a second, a warrior's heal of its own beat its weak swings, spent the mana of its 건곤대나이 and
    -- planned 19.4s for a mob it swung down in 5.7s (brain unit probe, 11-19; user 11-19: by the end of the fight). A
    -- wait off the mob refilled a 3rd promotion 검황's 백호참 in 11.7s where one beside it took 19.6s (user 11-19: kite
    -- meanwhile). The cast itself is struck beside the mob whatever the wait, so its blows land on the bar the wait then
    -- refills: refilled at the kite's flow through the cast too, a 검성 at 19% of its bar planned fourteen 백호참 back to
    -- back that ended it at 1 hp, its full share of the heals came out a death in three and its 어검술 lost to a swing
    -- (brain unit probe, 11-28).
    local function turning(choice, wait, span, made)
        local filled = level[choice] ~= nil and (level[choice] - hp) / wait.net or 0
        filled       = math.min(filled, left / math.max(wait.deal, 1e-9))
        if wait.mana > 0 then
            filled = math.min(filled, mp / wait.mana)
        end
        local rest  = left - wait.deal * filled
        local purse = math.max(0, mp - wait.mana * filled)
        local count = rest / made
        local turn  = choice.mp + wait.mana * (span - cast)
        if turn > 0 then
            count = math.min(count, math.floor(purse / turn))
        end
        local whole = math.floor(count)
        local last  = math.ceil(count) > whole and rest - whole * made or 0
        local after = math.max(0, last - choice.damage) / math.max(melee, 1e-9)
        return {
            choice = choice,
            wait   = wait,
            count  = count,
            after  = after,
            waited = filled + whole * (span - cast),
            left   = math.max(0, rest - whole * made - last),
            mp     = math.max(0, purse - math.ceil(count) * choice.mp - wait.mana * whole * (span - cast)),
            time   = filled + whole * span + (last > 0 and cast or 0) + after,
        }
    end
    local turned  = nil
    local turns   = {}
    local soonest = ahead and M.plain(options, mp, left, cast, melee, hp) or math.huge
    for _, choice in ipairs(opener ~= nil and mend > 0 and topped or NONE) do
        if choice.hp > 0 and choice.damage > 0 and choice.mp <= mp and
            ((magic.spells[choice.name] or {}).hp_cost or 0) < 1 then
            for _, wait in ipairs(waits) do
                if wait.net > 0 then
                    local span = math.max(cast + math.max(0, choice.hp - stand * cast) / wait.net,
                        (choice.delay or 0) * 1000)
                    local made = choice.damage + wait.deal * (span - cast)
                    if ahead then
                        local found = turning(choice, wait, span, made)
                        local total = found.time + M.plain(options, found.mp, found.left, cast, melee, hp)
                        table.insert(turns, found)
                        if total < soonest then
                            soonest, turned = total, found
                        end
                    elseif cycler == nil or made / span > cycle / period then
                        cycler, period, cycle, pace = choice, span, made, wait
                    end
                end
            end
        end
    end
    -- The last strike is cast whole and the swings after it last only as long as the hp it left: counted as a part
    -- of a cycle, a strike that ended the mob took less time than the cast, so a mob with less hp left fought longer
    -- and a rogue among foxes valued its 투명 as a swing still on its cooldown (offline profile trio seed 2, 733s,
    -- run 15:06).
    if ahead == nil and cycler ~= nil and left > 0 and cycle / period > rival then
        turned = turning(cycler, pace, period, cycle)
    end
    local guarded = M.invincible(snap)
    local spared  = math.max(weak.disable, guarded)
    local function finish(base, turn, spells)
        local left, mp, time, spent, casts = base.left, base.mp, base.time, base.spent, base.casts
        local fills, kited, mended, cycled = 0, 0, 0, 0
        if turn ~= nil and left > 0 then
            left   = turn.left
            mp     = turn.mp
            time   = time + turn.time
            casts  = casts + math.ceil(turn.count) + (turn.wait.heals > 0 and math.floor(turn.waited / cast) or 0)
            fills  = (turn.waited * turn.wait.deal + turn.after * melee) / math.max(strike, 1e-9)
            kited  = turn.wait.kite and math.min(turn.waited, ahead.kite) or 0
            mended = turn.wait.heals * turn.waited
            -- Each strike in the fight ahead of the blow I strike now spends its hp as that blow does, and the heals
            -- stand against the strikes and the blows alike: left out, the heals that refilled the strikes stood
            -- against the blows as well (user 11-19: one count of the heals).
            if ahead then
                cycled = math.ceil(turn.count) * turn.choice.hp
                spent  = spent + cycled
            end
        end
        if spells then
            local volleys, bled     = 0, 0
            left, mp, volleys, bled = volley(options, mp, left, base.hp)
            spent                   = spent + bled
            time                    = time + volleys * cast
            casts                   = casts + volleys
        end
        if left > 0 and strike <= 0 and weak.dot <= 0 then
            return {
                swings = math.huge,
                casts = casts,
                time = math.huge,
                taken = math.huge,
                healed = 0,
                drained = 0,
                margin = -math.huge,
                p_die = M.lethal(snap, mob, math.huge, base.hp),
                gain = 0
            }
        end
        if left > 0 then
            left = left - strike * (buffs.opener - 1)
        end
        local swings = 0
        if left > 0 then
            local poison = weak.dot * (mob.hp or 0) / ((magic.buff_tick or 1) * 1000)
            local during = math.min(weak.dot_time, left / math.max(melee + poison, 1e-9))
            local rest   = math.max(0, left - (melee + poison) * during)
            local after  = rest > 0 and (melee > 0 and rest / melee or math.huge) or 0
            swings       = math.ceil((during + after) * melee / math.max(strike, 1e-9))
            time         = time + during + after
        end
        -- The hp the strike cost is off hp already, so only the blows count against it: counted again within taken, a
        -- warrior that ended its mob with 건곤대나이 planned ten heals after the fight (brain unit test, warrior63).
        local taken  = landed(time - kited, spared, mob.speed, blow, mob) + spent
        local healed = 0
        if ahead then
            taken, healed, time, mp = cover(snap, ahead, mob, blow, cast, heal, {
                time = time, kited = kited, mended = mended, spent = spent, spared = spared, mp = mp, blows = blows
            })
        end
        -- The heals run one cast at a time, a thousand casts and more for a 3rd promotion mage's small heals against a
        -- 흉노, so what stays the same over them is worked out once: the mob's strikes, and the heal I cast, the best
        -- one for as long as I can still pay for it, as the mana only falls. Worked out each cast, the fights of a mage
        -- crewmate took most of the time its 검황 and poets spent deciding, 136ms a decision (offline profile wmpp,
        -- run 20261119-190721).
        local mend = best(options.heal, mp, "hp")
        if ahead == nil and mend ~= nil and mend.mp > 0 and taken - spent - healed >= base.hp then
            local speed   = mob.speed
            local paced   = speed ~= nil and speed > 0
            local delay   = paced and mob.attack == "RETALIATE" and speed / 2 or 0
            local strikes = paced and M.striking(mob) or 0
            repeat
                healed = healed + mend.hp
                mp     = mp - mend.mp
                time   = time + cast
                taken  = (paced and math.max(0, time - spared - delay) * strikes / speed * blow or 0) + spent
                if mp < mend.mp then
                    mend = best(options.heal, mp, "hp")
                end
            until mend == nil or mend.mp <= 0 or taken - spent - healed < base.hp
        end
        local guard = buffs.emergency
        if guard ~= nil and guarded <= 0 and taken - spent - healed >= base.hp and mp >= guard.mp and
            mob.speed ~= nil and mob.speed > 0 then
            mp    = mp - guard.mp
            taken = math.max(0, taken - guard.chance * guard.time / mob.speed * blow)
        end
        return {
            swings  = swings + fills + paused,
            casts   = casts,
            time    = time,
            taken   = taken,
            spent   = spent,
            cycled  = cycled,
            healed  = healed,
            drained = (snap.self.mp or 0) - mp,
            margin  = (base.hp + spent + healed - taken) / math.max(snap.self.max_hp, 1),
            p_die   = M.lethal(snap, mob, time - spared, base.hp + healed),
            gain    = M.gain(mob, snap),
        }
    end
    local chosen = finish({ left = left, mp = mp, hp = hp, time = time, spent = spent, casts = casts }, turned, true)
    if ahead == nil then
        return chosen
    end
    -- The fight ahead of the blow I strike now is fought the way that ends it soonest for the death it risks, at the
    -- hunt's time a death costs (ahead.stake), and the wait for the hp the next fight needs (ahead.ready, ahead.regen),
    -- as the blow itself is weighed (battle): with or without the strike it opens with, with or without the turns the
    -- heals pay for, with or without the mana its spells spend. Weighed by its time alone, a warrior alone at a third
    -- of its hp spent its mana on 건곤대나이 and its spells, kept none for a heal of its own and died of blows it could
    -- have swung through (brain unit probe, 11-19; user 11-19: alone it swings, steps off where it can, and heals).
    local opened = { left = left, mp = mp, hp = hp, time = time, spent = spent, casts = casts }
    local doses  = 0
    for _, dose in ipairs(require("brain.policies.recovery").doses(snap, "hp")) do
        doses = doses + dose.amount * dose.count
    end
    local low, high = M.spread(snap, mob)
    local function cost(found)
        if found.time == math.huge then
            return math.huge
        end
        local hits  = blow > 0 and (found.taken - found.spent) / blow or 0
        local death = M.reaches(hits, low, high, snap.self.hp + found.healed - found.spent + doses)
        local short = math.max(0, (ahead.ready or 0) - math.max(0, snap.self.hp + found.healed - found.taken))
        return found.time + (death > 0 and death * (ahead.stake or math.huge) or 0) +
            ((ahead.regen or 0) > 0 and short / ahead.regen * 1000 or 0)
    end
    local least = cost(chosen)
    local function weigh(found)
        local paid = cost(found)
        if paid < least then
            chosen, least = found, paid
        end
    end
    for _, spells in ipairs({ true, false }) do
        if spells == false or turned ~= nil then
            weigh(finish(opened, nil, spells))
        end
        for _, turn in ipairs(turns) do
            if spells == false or turn ~= turned then
                weigh(finish(opened, turn, spells))
            end
        end
        if struck then
            weigh(finish(before, nil, spells))
        end
    end
    return chosen
end

local bleeding = setmetatable({}, { __mode = "k" })

local function bleeds(spells)
    local known = bleeding[spells]
    if known == nil then
        known = false
        for _, learned in ipairs(spells) do
            local data = magic.spells[learned.name]
            known = known or (data ~= nil and data.role == "STRIKE" and (data.hp or 0) ~= 0)
        end
        bleeding[spells] = known
    end
    return known
end

function M.bleeds(snap)
    return bleeds(snap.spells or NONE)
end

-- With no fight ahead weighed, the heals coming in (aid) count only for a strike paid with hp, so a bot without one
-- fights the same whatever they are and its fight is known once for all of them: keyed by them, the crewmates of a
-- mage worked out the same fights again for every heal rate their crew gave, 13% of the time a wmpp crew spent
-- deciding (offline profile wmpp, 11-20).
function M.outcome(snap, query, mob, density, aid, extra, ahead)
    local gear = snap.gear
    if gear == nil then
        return compute_outcome(snap, query, mob, density, aid, extra, ahead)
    end
    local buffs  = M.buffs(snap)
    local bygear = outcomes[buffs]
    if bygear == nil then
        bygear = setmetatable({}, { __mode = "k" })
        outcomes[buffs] = bygear
    end
    local known = bygear[gear]
    if known == nil then
        known = {}
        bygear[gear] = known
    end
    local cooling = {}
    for name, ms in pairs(snap.buff_left or NONE) do
        local data = magic.spells[name]
        if ms > 0 and data ~= nil and data.role == "STRIKE" and data.delay ~= nil then
            cooling[name] = true
        end
    end
    local key = string.format("%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s", tostring(mob.id or mob.name or mob),
        snap.self.hp, snap.self.mp or 0, tostring(density),
        (ahead == nil and bleeds(snap.spells or NONE) == false) and "-" or tostring(aid), tostring(extra), mob.ratio or 1,
        names_key(mob.applied), names_key(mob.assist), snap.self.phydef or 0, mob.hp or 0, tostring(mob.walled),
        names_key(cooling), tostring(mob.rate), tostring(mob.derate),
        ahead and string.format("%.6f/%.6f/%.6f/%s/%s/%s/%s", ahead.crew, ahead.crowd, ahead.chase or 0,
            tostring(ahead.kite), tostring(ahead.stake), tostring(ahead.ready), tostring(ahead.regen)) or "-")
    local found = known[key]
    if found == nil then
        found = compute_outcome(snap, query, mob, density, aid, extra, ahead)
        known[key] = found
    end
    return found
end

return M
