local balance  = require("crew.data.balance")
local combat   = require("crew.data.combat")
local magic    = require("crew.data.spells")
local supplies = require("crew.data.items")
local danger   = require("crew.danger")
local engine   = require("crew.engine")
local field    = require("crew.field")
local hunting  = require("crew.data.hunting")
local loot     = require("crew.loot")
local rain     = require("crew.rain")
local teleport = require("crew.data.teleport")
local state    = require("crew.state")
local abs      = math.abs

local M = {}

local function number(value)
    return type(value) == "number" and value or 0
end

local function blasting(spell)
    return spell.role == "AREA" and spell.delay ~= nil and type(spell.damage) == "function" and (spell.sight == true or spell.box ~= nil)
end

function M.flank(member, sides)
    local aim = member.flank or {}
    return sides == 1 and magic.back_attack * (aim.back or 1) or (aim.side or 1)
end

function M.splashes(crew, member)
    local side, back = 0, 0
    for name, splash in pairs(magic.splashes or {}) do
        local rate = (member.buffs[name] or 0) > crew.now and splash.rate * M.flank(member, splash.sides) or 0
        side, back = side + (splash.sides > 1 and rate or 0), back + (splash.sides == 1 and rate or 0)
    end
    return side, back
end

function M.flanks(crew, member)
    local gains = {}
    for name, splash in pairs(magic.splashes or {}) do
        if (member.buffs[name] or 0) > crew.now then
            for _ = 1, splash.sides do
                gains[#gains + 1] = splash.rate * M.flank(member, splash.sides)
            end
        end
    end
    table.sort(gains, function(a, b)
        return a > b
    end)
    return gains
end

function M.sharpens(name)
    local boost = (magic.spells[name] or {}).boost or {}
    local echo  = false
    for _, echoed in ipairs(magic.echoes or {}) do
        echo = echo or echoed == name
    end
    return (boost.damage_rate or 0) > 0 or (boost.buff_hit or 0) > 0 or (boost.buff_dam or 0) > 0 or (magic.splashes or {})[name] ~= nil or echo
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
                table.insert(found.sweeps,
                    {
                        spell = name,
                        mp = number(spell.mp),
                        cone = spell.cone,
                        land = spell.land,
                        cost = spell.hp_cost,
                        delay = spell.delay * 1000,
                        damage = spell.damage,
                        physical =
                            spell.physical
                    })
            elseif blasting(spell) then
                local least  = type(spell.mp) == "function" and spell.mp({ hp = 0, mp = 0 }) or number(spell.mp)
                found.blasts = found.blasts or {}
                table.insert(found.blasts,
                    {
                        spell = name,
                        mp = least,
                        delay = spell.delay * 1000,
                        reach = spell.sight == true and combat.sight or spell.box,
                        damage = spell.damage,
                        cost = spell.hp_spend,
                        drain = spell.drain,
                        physical =
                            spell.physical
                    })
            elseif spell.role == "STRIKE" and spell.cone == nil and spell.delay == nil and spell.hp_cost == 1 then
                found.doom = { spell = name, mp = number(spell.mp), spend = spell.hp, cost = spell.hp_cost, rate = (spell.damage_hp or 0) / spell.hp_cost, damage = spell.damage }
            elseif spell.role == "STRIKE" and spell.front == true and spell.delay == nil then
                if found.strike == nil or spell.hp_cost < found.strike.cost then
                    local least  = type(spell.mp) == "function" and spell.mp({ hp = 0, mp = 0 }) or number(spell.mp)
                    found.strike = {
                        spell = name,
                        mp = least,
                        floor = 0,
                        cost = spell.hp_cost,
                        rate = (spell.damage_hp or 0) / spell.hp_cost,
                        damage = spell.damage,
                        drain = spell
                            .drain,
                        mark = spell.mark
                    }
                end
            elseif spell.role == "STRIKE" and spell.front == true and spell.cone == nil and spell.reach == nil then
                found.spares = found.spares or {}
                table.insert(found.spares,
                    { spell = name, mp = number(spell.mp), floor = 0, cost = spell.hp_cost, rate = (spell.damage_hp or 0) / spell.hp_cost, damage = spell.damage, mark = spell.mark })
            elseif spell.role == "LOOT" then
                found.seize = { spell = name, mp = number(spell.mp) }
            elseif spell.role == "COPY" then
                found.copy = { spell = name, mp = number(spell.mp) }
            elseif spell.role == "AMBUSH" then
                found.ambush = { spell = name, mp = number(spell.mp) }
            elseif spell.role == "BUFF" and (magic.multipliers or {})[name] ~= nil then
                found.cloak = { spell = name, mp = number(spell.mp), rate = magic.multipliers[name] }
            elseif spell.role == "HEAL" and spell.type == "TARGET" and type(spell.hp) == "function" and spell.delay ~= nil then
                found.burst = { spell = name }
            elseif spell.role == "HEAL" and spell.group == true and type(spell.hp) == "function" and spell.delay ~= nil then
                found.wave = { spell = name }
            elseif spell.role == "HEAL" and spell.type == "TARGET" and type(spell.hp) == "number" and
                (found.steady == nil or spell.hp > found.steady.hp) then
                found.steady = { spell = name, mp = number(spell.mp), hp = spell.hp }
            elseif spell.role == "HEAL" and spell.self == true and type(spell.hp) == "number" and (found.balm == nil or spell.hp > found.balm.hp) then
                found.balm = { spell = name, mp = number(spell.mp), hp = spell.hp }
            elseif spell.role == "ATTACK" and spell.type == "TARGET" and type(spell.mp) == "number" and spell.limit == nil then
                if found.draw == nil or number(spell.mp) < found.draw.mp then
                    found.draw = { spell = name, mp = number(spell.mp), damage = spell.damage, physical = spell.physical }
                end
            elseif spell.role == "CHARGE" then
                found.charge = {
                    spell = name,
                    mp = number(spell.mp),
                    cost = math.floor(member.max_mp * spell.hp_cost) + spell.hp_floor,
                    floor = spell.hp_floor,
                    chance = math.min(1, spell.chance + (spell.chance_int or 0) * (member.int or 0)),
                    ratios = {}
                }
            elseif spell.role == "TRANSFER" then
                found.pour = { spell = name }
            elseif spell.role == "REVIVE" then
                found.raise = { spell = name, mp = number(spell.mp) }
            elseif spell.role == "CURE" and spell.cures ~= nil then
                found.cures = found.cures or {}
                for _, ill in ipairs(spell.cures) do
                    found.cures[ill] = { spell = name, mp = number(spell.mp) }
                end
            elseif spell.role == "DEBUFF" and (spell.dot or 0) > 0 then
                found.poisons = found.poisons or {}
                table.insert(found.poisons,
                    { spell = name, mp = number(spell.mp), time = spell.buff_time * 1000, dot = spell.dot, cap = spell.dot_cap, floor = spell.dot_floor or 0, delay = spell.delay })
            elseif spell.role == "DEBUFF" and spell.type == "TARGET" and spell.paralysis == true then
                found.stun = { spell = name, mp = number(spell.mp), time = spell.buff_time * 1000 }
            elseif spell.role == "DEBUFF" and spell.type == "NORMAL" and spell.paralysis == true and spell.box ~= nil then
                found.snare = { spell = name, mp = number(spell.mp), time = spell.buff_time * 1000, reach = spell.box }
            elseif spell.role == "DEBUFF" and spell.type == "NORMAL" and spell.stats ~= nil and (spell.stats.buff_defense or 0) > 0 then
                found.hush = { spell = name, mp = number(spell.mp), time = spell.buff_time * 1000, reach = spell.sight == true and combat.sight or spell.box }
            elseif spell.role == "DEBUFF" and spell.type == "TARGET" and spell.stats ~= nil and (spell.stats.buff_defense or 0) > 0 and
                (found.curse == nil or spell.stats.buff_defense > found.curse.gain) then
                found.curse = { spell = name, mp = number(spell.mp), gain = spell.stats.buff_defense }
            elseif spell.role == "BUFF" and spell.type == "TARGET" and spell.others == true and spell.stats ~= nil and
                ((spell.stats.damage_derate or 0) > 0 or (spell.stats.buff_defense or 0) < 0) then
                found.boons = found.boons or {}
                table.insert(found.boons, { spell = name, mp = number(spell.mp), defense = spell.stats.buff_defense or 0, derate = spell.stats.damage_derate or 0 })
            elseif spell.role == "BUFF" and spell.aura ~= nil then
                local rate = ((magic.spells[spell.aura] or {}).boost or {}).damage_rate or 0
                if rate > 0 then
                    found.aura = {
                        spell = name,
                        mp = number(spell.mp),
                        rate = rate,
                        skill = magic.spells[spell.aura].boost.skill_damage_rate or 0,
                        worn = spell.aura,
                        reach = { x = spell.radius, y = spell.radius },
                        delay =
                            spell.delay * 1000
                    }
                end
            elseif spell.role == "BUFF" and spell.self == true and spell.delay ~= nil and ((spell.boost or {}).skill_damage_rate or 0) > 0 then
                if found.surge == nil or spell.boost.skill_damage_rate > found.surge.rate then
                    found.surge = { spell = name, mp = number(spell.mp), rate = spell.boost.skill_damage_rate, delay = spell.delay * 1000 }
                end
            elseif spell.role == "BUFF" and spell.trigger == "EMERGENCY" then
                found.guard = { spell = name, mp = number(spell.mp), time = spell.buff_time * 1000, chance = spell.chance }
            elseif spell.role == "BUFF" and spell.self == true and spell.others == false and spell.delay == nil and spell.trigger == nil and
                (magic.multipliers or {})[name] == nil and M.sharpens(name) then
                local beaten = false
                for _, other in ipairs(spell.excludes or {}) do
                    local rival = magic.spells[other]
                    beaten = beaten or (member.spells[other] ~= nil and rival ~= nil and ((rival.boost or {}).damage_rate or 0) > ((spell.boost or {}).damage_rate or 0))
                end
                if beaten == false then
                    found.keeps = found.keeps or {}
                    table.insert(found.keeps, { spell = name, mp = number(spell.mp) })
                end
            end
        end
    end
    for _, name in ipairs(names) do
        local spell = magic.spells[name]
        if spell ~= nil and old[name] == nil and (spell.role == "ATTACK" or spell.role == "AREA") and spell.damage ~= nil and spell.hp_spend == nil and spell.front == nil and blasting(spell) == false then
            local shape = spell.role == "ATTACK" and "one" or spell.type == "TARGET" and "spot" or spell.sight == true and "sight" or spell.box ~= nil and "box" or "cross"
            found.nukes = found.nukes or {}
            table.insert(found.nukes, { spell = name, shape = shape, mp = spell.mp, damage = spell.damage, box = spell.box, limit = spell.limit, delay = spell.delay })
        end
        if found.charge ~= nil and spell ~= nil and old[name] == nil and
            (((spell.role == "ATTACK" or spell.role == "AREA") and spell.drain == true) or (spell.role == "HEAL" and spell.self == false and type(spell.hp) == "function")) then
            table.insert(found.charge.ratios, name)
        end
    end
    if found.strike == nil and found.spares ~= nil then
        found.strike = table.remove(found.spares, 1)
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

function M.force(crew)
    local force = 0
    for name, power in pairs(crew.powers or {}) do
        local member = crew.members[name]
        force        = force + (member ~= nil and member.elsewhere ~= nil and 0 or power.total)
    end
    return force
end

function M.pace(crew)
    if (crew.harm or 0) > 0 then
        return crew.harm / math.max(crew.fought or 0, crew.pace)
    end
    return M.force(crew)
end

function M.plain(crew)
    local pace         = M.force(crew)
    local toil, toiled = crew.toil or 0, crew.toiled or 0
    if pace <= 0 then
        return toil > 0 and toiled / math.max(toil, crew.pace) or 0
    end
    local site        = crew.map ~= nil and require("crew.yield").site(crew.map) or nil
    local life, count = 0, 0
    for _, entry in ipairs(site ~= nil and site.mobs or {}) do
        life, count = life + entry.count * ((hunting.mobs[entry.id] or {}).hp or 0), count + entry.count
    end
    local sample = count > 0 and life / count or pace * crew.pace
    return (toiled + sample) / (toil + sample / pace)
end

function M.halted(crew)
    local near, whole = 0, 0
    for _, bent in pairs(crew.bents or {}) do
        near, whole = near + bent.near, whole + bent.power
    end
    return whole > 0 and near / whole or 1
end

function M.faces(sweep)
    M.turned    = M.turned or setmetatable({}, { __mode = "k" })
    local faces = M.turned[sweep.cone]
    if faces == nil then
        faces = {}
        for face = 1, 4 do
            local dx, dy, tiles = field.DX[face], field.DY[face], {}
            for _, tile in ipairs(sweep.cone) do
                tiles[#tiles + 1] = dx * tile[1] - dy * tile[2]
                tiles[#tiles + 1] = dy * tile[1] + dx * tile[2]
            end
            faces[face] = tiles
        end
        M.turned[sweep.cone] = faces
    end
    return faces
end

function M.angle(crew, sweep, x, y)
    local map, width = crew.field, crew.field.width
    local at         = {}
    for _, mob in pairs(crew.mobs) do
        local key = mob.y * width + mob.x
        at[key]   = (at[key] or 0) + 1
    end
    local faces = M.faces(sweep)
    local best  = nil
    for face = 1, 4 do
        local dx, dy = field.DX[face], field.DY[face]
        local lx, ly = x, y
        local clear  = true
        for _ = 1, sweep.land or 0 do
            lx, ly = lx + dx, ly + dy
            clear  = clear and lx >= 0 and ly >= 0 and lx < map.width and ly < map.height and map.open[ly * width + lx] == true
        end
        if clear and (sweep.land == nil or crew.taken[ly * width + lx] == nil) then
            local count, tiles = 0, faces[face]
            for index = 1, #tiles, 2 do
                local mx, my = x + tiles[index], y + tiles[index + 1]
                if mx >= 0 and my >= 0 and mx < map.width and my < map.height then
                    count = count + (at[my * width + mx] or 0)
                end
            end
            if count > 0 and (best == nil or count > best.hits) then
                best = { hits = count, face = face }
            end
        end
    end
    return best
end

function M.angles(crew, sweep, need)
    return engine.angles(crew.field.terrain, crew.mobs, M.faces(sweep), sweep.land, crew.taken, need)
end

function M.dared(crew, mob, map)
    local yield = require("crew.yield")
    local rated = yield.teams[crew.lead]
    local kind  = mob.id ~= nil and hunting.mobs[mob.id] or nil
    if rated == nil or kind == nil or danger.comes(mob) then
        return true
    end
    local kept = yield.kept(rated, map)
    if kept ~= nil and kept[mob.id] ~= nil then
        return kept[mob.id]
    end
    return yield.beats(rated, kind)
end

function M.hunted(crew, mob)
    return (crew.prey == nil or crew.prey[mob.oid] == true) and (crew.stranded == nil or crew.stranded[mob.oid] == nil)
end

local function stranded(crew)
    local map, lands = crew.field, {}
    local width      = map.width
    for _, member in pairs(crew.members) do
        if state.present(member) then
            local own = map.land[member.y * width + member.x]
            lands[own or false] = true
            for direction = 1, own == nil and #field.DX or 0 do
                local x, y = member.x + field.DX[direction], member.y + field.DY[direction]
                local key  = y * width + x
                if x >= 0 and y >= 0 and x < width and y < map.height and map.open[key] == true then
                    lands[map.land[key] or false] = true
                end
            end
        end
    end
    local found = nil
    for oid, mob in pairs(crew.mobs) do
        local reached = false
        for direction = 1, #field.DX do
            local x, y = mob.x + field.DX[direction], mob.y + field.DY[direction]
            local key  = y * width + x
            if x >= 0 and y >= 0 and x < width and y < map.height and map.open[key] == true and lands[map.land[key]] == true then
                reached = true
                break
            end
        end
        if reached == false then
            found      = found or {}
            found[oid] = true
        end
    end
    return found
end

local function comes(crew, lead, mob)
    if (lead.chase ~= nil and lead.chase.oid == mob.oid) or mob.hp < (mob.max_hp or mob.hp) or next(mob.dealt or {}) ~= nil then
        return true
    end
    local kind  = mob.id ~= nil and hunting.mobs[mob.id] or nil
    local seeks = kind == nil or (combat.attacks[kind.attack] or combat.attacks.NONE).seeks
    for _, member in pairs(crew.members) do
        if state.present(member) then
            if field.beside(mob, member) or (seeks and abs(mob.x - member.x) <= combat.sight.x and abs(mob.y - member.y) <= combat.sight.y) then
                return true
            end
        end
    end
    return false
end

local function passed(crew, found)
    local yield   = require("crew.yield")
    local lead    = crew.lead ~= nil and crew.members[crew.lead] or nil
    local rated   = yield.teams[crew.lead]
    local spacing = lead ~= nil and state.present(lead) and rated ~= nil and crew.map ~= nil and yield.spacing(rated, crew.map) or nil
    if spacing == nil then
        return found
    end
    local width = crew.field.width
    local from  = crew.reach
    if from == nil or from.x ~= lead.x or from.y ~= lead.y or from.field ~= crew.field then
        from       = { x = lead.x, y = lead.y, field = crew.field, steps = field.flow(crew.field, lead.x, lead.y) }
        crew.reach = from
    end
    local left = nil
    for oid, mob in pairs(crew.mobs) do
        if (found == nil or found[oid] == nil) and comes(crew, lead, mob) == false then
            local walk  = abs(mob.x - lead.x) <= combat.sight.x and abs(mob.y - lead.y) <= combat.sight.y and from.steps[mob.y * width + mob.x] or nil
            local count = 0
            for other, near in pairs(crew.mobs) do
                if (found == nil or found[other] == nil) and abs(near.x - mob.x) + abs(near.y - mob.y) <= spacing then
                    count = count + 1
                end
            end
            if walk == nil or math.max(walk - 1, 0) > spacing * count then
                left      = left or {}
                left[oid] = true
            end
        end
    end
    for oid in pairs(left or {}) do
        found      = found or {}
        found[oid] = true
    end
    return found
end

function M.endures(crew)
    local comes = {}
    for _, mob in pairs(crew.mobs) do
        local near, gap = nil, nil
        for name, member in pairs(crew.members) do
            local apart = abs(mob.x - member.x) + abs(mob.y - member.y)
            if state.present(member) and (near == nil or apart < gap or (apart == gap and name < near)) then
                near, gap = name, apart
            end
        end
        if near ~= nil and M.hunted(crew, mob) then
            local period = mob.period or crew.pace
            comes[near]  = comes[near] or {}
            table.insert(comes[near], { at = math.max(gap - 1, 0) * period, rate = ((crew.orders[near] or {}).blow or 0) / period })
        end
    end
    local least = math.huge
    for name, list in pairs(comes) do
        table.sort(list, function(a, b)
            return a.at < b.at
        end)
        local left, rate, at = crew.members[name].hp, 0, 0
        for _, come in ipairs(list) do
            if rate > 0 and left <= rate * (come.at - at) then
                break
            end
            left = left - rate * (come.at - at)
            at   = come.at
            rate = rate + come.rate
        end
        if rate > 0 then
            least = math.min(least, at + left / rate)
        end
    end
    return least
end

function M.threat(crew, steps, left)
    local width = crew.field.width
    for _, mob in pairs(crew.mobs) do
        local walk = M.hunted(crew, mob) and steps[mob.y * width + mob.x] or nil
        if walk ~= nil and math.max(walk - 1, 0) * (mob.period or crew.pace) <= left then
            return true
        end
    end
    return false
end

function M.pressed(crew, member)
    for _, mob in pairs(crew.mobs) do
        if M.hunted(crew, mob) and field.beside(mob, member) then
            return true
        end
    end
    return false
end

function M.worth(crew, mob)
    local data  = mob.id ~= nil and hunting.mobs[mob.id] or nil
    local total = 0
    for _, drop in ipairs(data ~= nil and data.drops or {}) do
        total = total + drop.chance * drop.count * loot.price({ drop.name })
    end
    return total * (1 + crew.exp)
end

function M.amount(value, body, mob)
    return type(value) == "function" and value(body, mob) or value or 0
end

local skilled = {}
for name, spell in pairs(magic.spells) do
    local rate = (spell.boost or {}).skill_damage_rate or 0
    if rate > 0 then
        skilled[name] = rate
    end
end

function M.empowered(member, at)
    local rate = 1000
    for name, gain in pairs(skilled) do
        rate = rate + ((member.buffs[name] or 0) > at and gain or 0)
    end
    return rate / 1000
end

function M.power(crew, body, damage, mob)
    return M.amount(damage, body, mob) * M.empowered(body, crew.now)
end

function M.backed(crew, name)
    for _, other in ipairs(crew.menders or {}) do
        if other ~= name then
            return true
        end
    end
    return false
end

function M.dying(crew, member)
    return math.min(member.peril or math.huge, member.verge or math.huge) <= crew.pace * crew.horizon
end

local curses, poisons = {}, {}
for name, spell in pairs(magic.spells) do
    local worse = spell.role == "DEBUFF" and (spell.stats or {}).buff_defense or 0
    if worse > 0 then
        curses[#curses + 1] = { name = name, worse = worse, delay = spell.delay }
    elseif spell.role == "DEBUFF" and spell.dot ~= nil then
        poisons[#poisons + 1] = { name = name, spell = spell, delay = spell.delay }
    end
end

local function ailing(crew, member, ill)
    local ends = member.buffs[ill.name]
    return ends ~= nil and ends > crew.now and (ill.delay == nil or (member.spells or {})[ill.name] == nil)
end

function M.bared(crew, member)
    local worse = 0
    for index = 1, #curses do
        local curse = curses[index]
        if ailing(crew, member, curse) then
            worse = worse + curse.worse
        end
    end
    return worse
end

function M.ache(crew, member, spell)
    return M.bear(crew, member, math.min(member.max_hp * spell.dot // 1, spell.dot_cap or math.huge))
end

function M.venom(crew, member, left, mend)
    local found = nil
    for _, poison in ipairs(poisons) do
        if ailing(crew, member, poison) then
            local spell = poison.spell
            local ends  = member.buffs[poison.name]
            local tick  = combat.buff_tick
            local hp    = M.ache(crew, member, spell)
            local ticks = math.ceil((ends - crew.now) / tick)
            if mend == nil then
                ticks = math.min(ticks, math.max(0, left - (spell.dot_floor or 0)) // math.max(hp, 1))
            end
            if ticks > 0 and hp > 0 then
                found             = found or {}
                found[#found + 1] = { at = crew.now + (ends - crew.now) % tick, every = tick, hp = -hp, left = ticks // 1 }
            end
        end
    end
    return found
end

function M.bear(crew, member, damage, shift)
    local defense = (member.armor or member.defense or 0) + M.bared(crew, member) + (shift or 0)
    local derate  = 1000
    local ahead   = crew.now + crew.pace * crew.horizon
    for spell, boon in pairs(crew.boons) do
        if (member.buffs[spell] or 0) > ahead then
            defense = defense + boon.defense
            derate = derate + boon.derate
        end
    end
    return M.soak(damage, defense) * 1000 // derate
end

local landings = nil

function M.odds(map, name)
    local count, sum = 0, 0
    for _, spawn in ipairs((require("crew.yield").site(map) or {}).mobs or {}) do
        local mob = hunting.mobs[spawn.id]
        if mob ~= nil and (combat.attacks[mob.attack] or combat.attacks.NONE).seeks then
            count, sum = count + spawn.count, sum + spawn.count * M.yields(mob, name)
        end
    end
    return count > 0 and sum / count or 1
end

function M.landing(map)
    if landings == nil then
        landings = {}
        for _, bundle in ipairs(hunting.bundles) do
            for _, floor in ipairs(bundle.floors) do
                local blows, period = {}, math.huge
                for _, spawn in ipairs(floor.mobs or {}) do
                    local mob = hunting.mobs[spawn.id]
                    if mob ~= nil and (combat.attacks[mob.attack] or combat.attacks.NONE).seeks then
                        for _ = 1, math.min(spawn.count, #field.DX) do
                            blows[#blows + 1] = rain.blow(mob)
                        end
                        period = math.min(period, mob.speed)
                    end
                end
                table.sort(blows, function(a, b)
                    return a > b
                end)
                local around = 0
                for index = 1, math.min(#blows, #field.DX) do
                    around = around + blows[index]
                end
                landings[floor.map] = #blows > 0 and { damage = math.ceil(around / #field.DX), period = period } or nil
            end
        end
    end
    return landings[map]
end

function M.cornered(crew, member)
    if (member.held or 0) > crew.now then
        return true
    end
    local map = crew.field
    for direction = 1, #field.DX do
        local tx, _, key = field.walk(map, member.x, member.y, direction)
        if tx ~= nil and crew.taken[key] == nil then
            return false
        end
    end
    return true
end

function M.hold(crew, member, plan)
    local charge = plan.charge
    if charge == nil or plan.guard ~= nil or plan.blow == nil then
        return nil
    end
    local now    = crew.now
    local spell  = magic.spells[charge.spell]
    local ends   = now + crew.beat / spell.chance + crew.beat
    local hit    = plan.blow * (1 + combat.critical.chance * (combat.critical.factor - 1))
    local need   = charge.cost
    local beset  = false
    local mx, my = member.x, member.y
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - mx) + abs(mob.y - my) == 1 then
            beset    = true
            local at = math.max(mob.acted + mob.period, now, mob.still or 0)
            while at < ends do
                need = need + hit
                at   = at + mob.period
            end
        end
    end
    if beset and need == charge.cost and member.fend ~= nil then
        return 0
    end
    return beset and need or nil
end

function M.peak(crew, member)
    local near, far, fatal = 0, 0, nil
    local foes             = {}
    local swell            = 1000 + (crew.swell or 0)
    local ahead            = crew.now + crew.pace * crew.horizon
    for oid, mob in pairs(crew.mobs) do
        local gap = abs(mob.x - member.x) + abs(mob.y - member.y)
        if (mob.damage or 0) > 0 and (gap == 1 or mob.aims == member.name or (mob.aims == nil and M.nearest(crew, mob, member, gap))) then
            local at   = math.max(mob.acted + mob.period, crew.now, mob.still or 0) + (gap - 1) * mob.period
            local blow = mob.damage * swell // 1000
            far        = math.max(far, blow)
            foes[oid]  = mob
            if at < ahead then
                near  = math.max(near, blow)
                fatal = M.bear(crew, member, blow) >= member.hp and math.min(fatal or at, at) or fatal
            end
        end
    end
    return near, far, fatal, foes
end

function M.felt(crew, member, order, blow, foes)
    return setmetatable({ blow = M.bear(crew, member, blow), pressing = M.pressing(crew, foes) }, { __index = order, __newindex = order })
end

function M.braces(crew, member, blow, reserve)
    local worse = 0
    for _, mob in pairs(crew.mobs) do
        for _, hex in ipairs((hunting.mobs[mob.id] or {}).hexes or {}) do
            local gain = ((magic.spells[hex.spell] or {}).stats or {}).buff_defense or 0
            if gain > worse and (member.buffs[hex.spell] or 0) <= crew.now and M.portion(hex, function() return M.aimed(crew, mob, member) end) > 0 and
                M.within(crew, mob, hex, member.x, member.y) then
                worse = gain
            end
        end
    end
    local need = worse > 0 and reserve - M.bear(crew, member, blow) + M.bear(crew, member, blow, worse) or reserve
    for _, flow in ipairs(M.venom(crew, member, member.hp) or {}) do
        need = need - math.min(flow.left, crew.pace * crew.horizon // flow.every) * flow.hp
    end
    return need
end

function M.sheds(mob, name, at, effects)
    for _, shed in ipairs((hunting.mobs[mob.id] or {}).sheds or {}) do
        for _, ill in ipairs(shed.cures) do
            local shown = ill == name and effects[shed.effect] or nil
            if shown ~= nil and shown > at then
                return shown
            end
        end
    end
    return nil
end

function M.keeps(crew, mob, name)
    local kind, rate = hunting.mobs[mob.id] or {}, 0
    for _, shed in ipairs(kind.sheds or {}) do
        for _, ill in ipairs(shed.cures) do
            rate = rate + (ill == name and 1 / rain.interval(shed, kind.speed) or 0)
        end
    end
    return rate > 0 and 1 / rate or math.huge
end

function M.outlives(crew, lead, mob, name)
    local keeps, pace = M.keeps(crew, mob, name), M.plain(crew)
    if keeps == math.huge or pace <= 0 then
        return mob.hp
    end
    local apart, ahead = abs(mob.x - lead.x) + abs(mob.y - lead.y), 0
    for _, other in pairs(crew.mobs) do
        local near = abs(other.x - lead.x) + abs(other.y - lead.y)
        if M.hunted(crew, other) and (near < apart or (near == apart and other.oid < mob.oid)) then
            ahead = ahead + other.hp
        end
    end
    local span = pace * keeps
    return span * (math.exp(-ahead / span) - math.exp(-(ahead + mob.hp) / span))
end

function M.stilled(crew, mob)
    for name, ends in pairs(mob.marks or {}) do
        if ends > crew.now and (magic.spells[name] or {}).paralysis == true then
            return true
        end
    end
    return M.pending(crew, mob, "마비")
end

function M.yields(mob, name)
    local resists = mob.resists or {}
    local chance  = 1 - (resists.SPELL or 0)
    for _, kind in ipairs((magic.spells[name] or {}).resists or {}) do
        chance = chance * (1 - (resists[kind] or 0))
    end
    return chance * (1 - ((mob.spell_resists or {})[name] or 0))
end

function M.share(crew, healer, plan)
    local share  = combat.duty
    local charge = plan.charge ~= nil and magic.spells[plan.charge.spell] or nil
    if charge ~= nil then
        local heals = healer.max_mp / plan.steady.mp
        share       = share * heals / (heals + 1 / charge.chance)
    end
    local hold = M.hold(crew, healer, plan)
    if hold ~= nil and M.cornered(crew, healer) then
        share = share * math.min(math.max((healer.hp - hold) / math.max(healer.max_hp - hold, 1), 0), 1)
    end
    return share
end

function M.regained(max_hp, span)
    return max_hp * balance.recovery.hp.rate / balance.recovery.hp.every * span
end

function M.relief(crew, member)
    local now   = crew.now
    local beat  = crew.beat
    local flows = {}
    local able  = {}
    for _, name in ipairs(crew.menders) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer ~= member and healer.pouring ~= true and state.present(healer) and field.sees(crew.field, healer.x, healer.y, member.x, member.y) then
            able[#able + 1] = name
        end
    end
    local queue = 0
    for name, other in pairs(#able > 0 and crew.members or {}) do
        local plan = crew.orders[name]
        local need = other.owed ~= nil and other.owed.hp or (plan ~= nil and plan.reserve or 0)
        if other ~= member and state.present(other) and other.hp < need and (other.peril or math.huge) <= (member.peril or math.huge) then
            queue = queue + math.ceil((need - other.hp) / crew.orders[able[1]].steady.hp)
        end
    end
    for _, name in ipairs(able) do
        local healer, plan = crew.members[name], crew.orders[name]
        do
            local at = math.max(healer.casting or now, now) + beat + math.ceil(queue / #able) * beat
            if plan.curse ~= nil then
                at = at + beat
            end
            if plan.guard ~= nil then
                for _, mob in pairs(crew.mobs) do
                    if field.beside(mob, healer) then
                        at = at + beat / plan.guard.chance
                        break
                    end
                end
            end
            if plan.stun ~= nil and healer.mp >= plan.stun.mp then
                for _, mob in pairs(crew.mobs) do
                    local guarded = field.beside(mob, member)
                    for _, other in pairs(crew.members) do
                        guarded = guarded or (state.present(other) and field.beside(mob, other) and (M.dying(crew, other) or (other.cornered or 0) > 0))
                    end
                    if guarded and M.stilled(crew, mob) == false and M.yields(mob, plan.stun.spell) > 0 and field.sees(crew.field, healer.x, healer.y, mob.x, mob.y) then
                        at = at + beat
                    end
                end
            end
            local parched = plan.charge ~= nil and M.parched(healer, plan.charge, M.urge(crew, healer, plan.charge), M.displaced(crew, healer, plan))
            if healer.bottled ~= nil or parched or healer.mp < plan.steady.mp * (crew.pace * crew.horizon // beat) then
                local charge = plan.charge ~= nil and magic.spells[plan.charge.spell] or nil
                if charge == nil and healer.mp < plan.steady.mp then
                    at = math.huge
                elseif charge ~= nil then
                    at = at + beat / charge.chance
                    if healer.bottled == nil and healer.mp < plan.charge.mp then
                        at = at + beat
                    end
                end
            end
            local hp = plan.steady.hp * M.share(crew, healer, plan)
            if at < math.huge and hp > 0 then
                flows[#flows + 1] = { at = at, every = beat, hp = hp, left = plan.charge == nil and healer.mp // plan.steady.mp or nil, by = name }
            end
        end
    end
    return flows
end

function M.kin(name, other)
    local spell, known = magic.spells[name] or {}, magic.spells[other] or {}
    return name == other or (spell.paralysis == true and known.paralysis == true) or (spell.stats ~= nil and known.stats ~= nil)
end

function M.casting(crew, me, mob, name)
    mob.casts       = mob.casts or {}
    mob.casts[name] = { at = crew.now }
end

function M.sweeping(crew, me, name)
    local spell = magic.spells[name] or {}
    local reach = spell.sight == true and combat.sight or spell.box
    for _, mob in pairs(reach ~= nil and crew.mobs or {}) do
        if math.abs(mob.x - me.x) <= reach.x and math.abs(mob.y - me.y) <= reach.y and M.grips(crew, mob, name) > 0 then
            M.casting(crew, me, mob, name)
        end
    end
    return { kind = "cast", spell = name }
end

function M.pending(crew, mob, name)
    for other, cast in pairs(mob.casts or {}) do
        if cast.at + crew.beat * 2 > crew.now and M.kin(name, other) then
            return true
        end
    end
    return false
end

function M.hexed(crew, mob, name)
    for other, ends in pairs(mob.marks or {}) do
        if ends + combat.buff_tick > crew.now and M.kin(name, other) then
            return true
        end
    end
    return M.pending(crew, mob, name)
end

function M.grips(crew, mob, name)
    return M.hexed(crew, mob, name) and 0 or M.yields(mob, name)
end

function M.nearest(crew, mob, member, gap)
    for _, other in pairs(crew.members) do
        if other ~= member and state.present(other) and abs(other.x - mob.x) + abs(other.y - mob.y) < gap then
            return false
        end
    end
    return true
end

function M.aimed(crew, mob, member)
    if mob.aims ~= nil then
        return mob.aims == member.name and 1 or 0
    end
    if mob.odds ~= nil and M.aggro(crew, mob.oid) ~= nil then
        return mob.odds[member.name] or 0
    end
    return M.nearest(crew, mob, member, abs(mob.x - member.x) + abs(mob.y - member.y)) and 1 or 0
end

function M.span(crew, mob, skill)
    if skill.shape == "around" and skill.range ~= nil then
        return mob.x - skill.range, mob.x + skill.range, mob.y - skill.range, mob.y + skill.range
    end
    local x0, x1, y0, y1 = field.screen(crew.field, mob.x, mob.y)
    return math.max(x0, mob.x - field.SCREEN.width), math.min(x1, mob.x + field.SCREEN.width), math.max(y0, mob.y - field.SCREEN.height), math.min(y1, mob.y + field.SCREEN.height)
end

function M.within(crew, mob, skill, x, y)
    local left, right, top, bottom = M.span(crew, mob, skill)
    return x >= left and x <= right and y >= top and y <= bottom
end

function M.portion(skill, aimed)
    return skill.shape == "around" and 1 or aimed()
end

function M.pelts(crew, mob, member)
    local kind  = mob.id ~= nil and hunting.mobs[mob.id] or {}
    local awake = crew.pace * crew.horizon - math.max((mob.still or 0) - crew.now, 0)
    local flow  = 0
    for _, skill in ipairs(awake > 0 and kind.skills or {}) do
        if rain.reaches(skill) and M.within(crew, mob, skill, member.x, member.y) then
            local share = M.portion(skill, function() return M.aimed(crew, mob, member) end)
            flow        = flow + share * rain.pour(skill, kind.speed)
        end
    end
    return flow > 0 and M.bear(crew, member, flow * awake) or 0
end

function M.lands(crew, mob, member, scout)
    local gap   = abs(mob.x - member.x) + abs(mob.y - member.y)
    local next  = math.max(mob.acted + mob.period, crew.now, mob.still or 0)
    local ahead = crew.now + crew.pace * crew.horizon
    if next + (gap - 1) * mob.period >= ahead then
        return 0
    end
    gap = danger.gap(crew, scout, mob, member)
    local first = gap ~= nil and next + (gap - 1) * mob.period or ahead
    if first >= ahead then
        return 0
    end
    return (math.floor((ahead - 1 - first) / mob.period) + 1) * M.bear(crew, member, mob.damage or 0)
end

function M.menace(crew, mob, member, scout)
    return M.lands(crew, mob, member, scout) + M.pelts(crew, mob, member)
end

function M.volley(crew, member, order)
    local blast = crew.blast
    if blast == nil or blast.fire ~= true or blast.hold == true or crew.blaster ~= member.name or (member.ready[blast.spell] or 0) > crew.now then
        return nil
    end
    local fills = blast.drain == true and M.refills(crew, member, order)
    if fills == false and member.mp < blast.mp then
        return nil
    end
    local spell = magic.spells[blast.spell]
    local wait  = fills and crew.beat / order.charge.chance + (member.mp < order.charge.mp and crew.beat or 0) or 0
    local body  = setmetatable({ mp = fills and member.max_mp or member.mp }, { __index = member })
    local fells = {}
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - member.x) <= blast.reach.x and abs(mob.y - member.y) <= blast.reach.y then
            fells[mob.oid] = M.harm(crew, mob, M.power(crew, body, spell.damage, mob), blast.spell) >= mob.hp
        end
    end
    return { spell = blast.spell, wait = wait, fells = fells, drain = blast.drain == true, mp = blast.mp }
end

function M.fend(crew, member, order)
    local stun, snare, guard, nukes = order.stun, order.snare, order.guard, order.nukes
    if stun == nil and nukes == nil then
        return nil
    end
    local now, beat = crew.now, crew.beat
    local ahead     = now + crew.pace * crew.horizon
    local name      = member.name
    local shut      = guard ~= nil and member.buffs[guard.spell] or 0
    local threats   = {}
    local left      = 0
    local scout     = {}
    for _, mob in pairs(crew.mobs) do
        local gap  = abs(mob.x - member.x) + abs(mob.y - member.y)
        local next = math.max(mob.acted + mob.period, now, mob.still or 0)
        local at   = next + (gap - 1) * mob.period
        if at < ahead and abs(mob.x - member.x) <= combat.sight.x and abs(mob.y - member.y) <= combat.sight.y then
            gap = danger.gap(crew, scout, mob, member)
            at  = gap ~= nil and next + (gap - 1) * mob.period or ahead
        end
        if at < ahead and abs(mob.x - member.x) <= combat.sight.x and abs(mob.y - member.y) <= combat.sight.y then
            local first = at < shut and at + math.ceil((shut - at) / mob.period) * mob.period or at
            if first < ahead then
                local count           = math.floor((ahead - 1 - first) / mob.period) + 1
                threats[#threats + 1] = {
                    mob    = mob,
                    first  = first,
                    count  = count,
                    gap    = gap,
                    pin    = snare ~= nil and M.grips(crew, mob, snare.spell) or 0,
                    bind   = stun ~= nil and M.grips(crew, mob, stun.spell) or 0,
                }
                left                  = left + count
            end
        end
    end
    local result = { need = 0, slack = math.huge, spare = math.huge }
    local soak   = member.storm ~= nil and M.drench(crew, member, now, math.min(member.storm.first, ahead)) or 0
    soak         = math.max(soak, member.pelted or 0)
    result.need  = soak
    if left == 0 then
        return result
    end
    table.sort(threats, function(a, b)
        if a.first ~= b.first then
            return a.first < b.first
        end
        return a.mob.oid < b.mob.oid
    end)
    local bolts = order.bolts
    if bolts == nil then
        bolts = {}
        for _, nuke in ipairs(nukes or {}) do
            if nuke.shape == "one" or nuke.shape == "spot" then
                bolts[#bolts + 1] = { nuke = nuke, once = nuke.delay ~= nil or magic.spells[nuke.spell].drain == true }
            end
        end
        order.bolts = bolts
    end
    local hit    = order.blow * (1 + combat.critical.chance * (combat.critical.factor - 1))
    local salve  = order.steady
    local floor  = salve ~= nil and type(salve.hp) == "number" and salve.hp / hit / beat or 0
    local clock  = math.max(now, member.casting or now)
    local mp     = member.mp
    local charge = order.charge
    local refuel = charge ~= nil and beat / charge.chance + (order.drink ~= nil and beat or 0) or nil
    local least  = stun ~= nil and stun.mp or 0
    local busy   = {}
    local loaded = M.volley(crew, member, order)
    local body   = { hp = member.hp, mp = mp, max_hp = member.max_hp, max_mp = member.max_mp, weapon = member.weapon }
    local function spared(threat, from, to)
        local blows = threat.blows
        if blows == nil then
            local period = threat.mob.period
            local lead   = from > threat.first and math.ceil((from - threat.first) / period) or 0
            local last   = math.min(threat.count - 1, to == math.huge and threat.count - 1 or math.ceil((to - threat.first) / period) - 1)
            if last < lead then
                return 0, nil
            end
            return last - lead + 1, threat.first + lead * period
        end
        local count, first = 0, nil
        for _, due in ipairs(blows) do
            if due >= from and due < to then
                count, first = count + 1, first or due
            end
        end
        return count, first
    end
    local exposed = {}
    local function exposure(mob)
        if exposed[mob] == nil then
            local hands  = require("crew.hands")
            local power  = hands.earning(crew, member, order)
            local risk   = hands.wake(crew, member, order, member.hp, 0, function(other)
                return other == mob
            end)
            exposed[mob] = power > 0 and risk * hands.ruin(crew, member) / power or 0
        end
        return exposed[mob]
    end
    local function free(spell)
        return math.max(clock, busy[spell] or member.ready[spell] or 0)
    end
    while left > 0 and clock < ahead do
        local best, rate = nil, floor
        body.mp          = mp
        for _, threat in ipairs(threats) do
            local mob = threat.mob
            if threat.count > 0 then
                for _, bolt in ipairs(bolts) do
                    local nuke   = bolt.nuke
                    local cost   = M.amount(nuke.mp, body)
                    local damage = M.harm(crew, mob, M.power(crew, member, M.amount(nuke.damage, body)), nuke.spell)
                    local casts  = damage > 0 and math.ceil(mob.hp / damage) or math.huge
                    if cost > 0 and mp >= cost * casts and (casts == 1 or bolt.once == false) then
                        local land       = free(nuke.spell) + casts * beat
                        local dry        = refuel ~= nil and mp - cost * casts < least
                        local took       = land - clock + (dry and refuel + exposure(mob) or 0)
                        local got, first = spared(threat, land, math.huge)
                        if got / took > rate then
                            best, rate =
                                {
                                    kind = "kill",
                                    threat = threat,
                                    spell = nuke.spell,
                                    land = land,
                                    to = math.huge,
                                    took = took,
                                    first = first,
                                    mp = cost * casts,
                                    dry = dry,
                                    nuke =
                                        nuke
                                },
                                got / took
                        end
                    end
                end
            end
        end
        if snare ~= nil and mp >= snare.mp then
            local land              = free(snare.spell) + beat
            local got, first, aimed = 0, nil, false
            for _, threat in ipairs(threats) do
                local mob = threat.mob
                if threat.pin > 0 and abs(mob.x - member.x) <= snare.reach.x and abs(mob.y - member.y) <= snare.reach.y then
                    local count, due = spared(threat, land, land + snare.time)
                    got              = got + count * threat.pin
                    first            = (due ~= nil and (first == nil or due < first)) and due or first
                end
            end
            if got / (land - clock) > rate then
                best, rate = { kind = "snare", spell = snare.spell, land = land, to = land + snare.time, took = land - clock, first = first, mp = snare.mp, reach = snare.reach },
                    got / (land - clock)
            end
        end
        if stun ~= nil and mp >= stun.mp then
            for _, threat in ipairs(threats) do
                if threat.bind > 0 and threat.count > 0 then
                    local took       = beat / threat.bind
                    local got, first = spared(threat, clock + took, clock + took + stun.time)
                    if got / took > rate then
                        best, rate =
                            {
                                kind = "stun",
                                threat = threat,
                                spell = stun.spell,
                                land = clock + took,
                                to = clock + took + stun.time,
                                took = took,
                                first = first,
                                mp = stun.mp /
                                    threat.bind
                            }, got / took
                    end
                end
            end
        end
        if guard ~= nil and mp >= guard.mp and shut <= clock then
            local took       = free(guard.spell) - clock + beat / guard.chance
            local got, first = 0, nil
            for _, threat in ipairs(threats) do
                local count, due = spared(threat, clock + took, clock + took + guard.time)
                got              = got + count
                first            = (due ~= nil and (first == nil or due < first)) and due or first
            end
            if got / took > rate then
                best, rate = { kind = "guard", spell = guard.spell, land = clock + took, to = clock + took + guard.time, took = took, first = first, mp = guard.mp / guard.chance },
                    got / took
            end
        end
        if loaded ~= nil and busy[loaded.spell] == nil then
            local land       = clock + loaded.wait + beat
            local took       = land - clock + (loaded.drain and refuel or 0)
            local got, first = 0, nil
            for _, threat in ipairs(threats) do
                if loaded.fells[threat.mob.oid] == true then
                    local count, due = spared(threat, land, math.huge)
                    got              = got + count
                    first            = (due ~= nil and (first == nil or due < first)) and due or first
                end
            end
            if got / took > rate then
                best, rate = { kind = "blast", spell = loaded.spell, land = land, to = math.huge, took = took, first = first, mp = loaded.drain and mp or loaded.mp }, got / took
            end
        end
        if best == nil then
            break
        end
        local aimed = false
        for _, threat in ipairs(threats) do
            local mob  = threat.mob
            local hits = best.threat == threat or
                (best.kind == "guard") or
                (best.kind == "blast" and loaded.fells[mob.oid] == true) or
                (best.kind == "snare" and threat.pin > 0 and abs(mob.x - member.x) <= best.reach.x and abs(mob.y - member.y) <= best.reach.y)
            if hits and threat.count > 0 then
                local blows = threat.blows
                if blows == nil then
                    blows = {}
                    for index = 0, threat.count - 1 do
                        blows[index + 1] = threat.first + index * mob.period
                    end
                end
                local kept = {}
                for _, due in ipairs(blows) do
                    if due < best.land or due >= best.to then
                        kept[#kept + 1] = due
                    end
                end
                if #kept < threat.count then
                    aimed = aimed or threat.gap == 1 or mob.aims == name or (mob.aims == nil and M.nearest(crew, mob, member, threat.gap))
                end
                left         = left - (threat.count - #kept)
                threat.blows = kept
                threat.count = #kept
            end
        end
        result.spare = math.min(result.spare, (best.first or best.land) - best.land)
        if result.act == nil and aimed then
            result.slack = (best.first or best.land) - best.land
            result.act   = { kind = best.kind, oid = best.threat ~= nil and best.threat.mob.oid or nil, spell = best.spell }
        end
        clock = clock + best.took
        mp    = mp - best.mp
        if best.kind == "guard" then
            shut = best.to
        elseif best.kind == "snare" then
            busy[best.spell] = math.huge
        elseif best.kind == "blast" then
            busy[best.spell] = math.huge
            if loaded.drain and refuel ~= nil then
                mp = member.max_mp
            end
        elseif best.kind == "kill" then
            local nuke = best.nuke
            if nuke.delay ~= nil then
                busy[nuke.spell] = best.land + (type(nuke.delay) == "function" and nuke.delay(body) or nuke.delay) * 1000
            end
            if best.dry then
                mp = member.max_mp
            end
        end
    end
    result.need = left * hit + soak
    if left > 0 then
        result.spare = 0
    end
    if loaded ~= nil and result.need >= member.hp then
        result.slack = 0
        result.act   = { kind = "blast", spell = loaded.spell }
    end
    return result
end

function M.owed(crew, member, order, shield)
    local _, _, contact = M.lasts(crew, member, order, member.hp, member.facing, nil, true)
    if contact == nil or contact - crew.now < shield then
        return nil
    end
    local beat   = crew.beat
    local steady = order.steady
    local heal   = steady ~= nil and member.mp >= steady.mp and { { at = crew.now + beat, every = beat, hp = steady.hp } } or M.relief(crew, member)
    local after  = {}
    local before = 0
    for _, flow in ipairs(heal) do
        local spent       = flow.at < contact and math.min(math.floor((contact - flow.at) / flow.every) + 1, flow.left or math.huge) or 0
        after[#after + 1] = { at = math.max(flow.at, contact + beat), every = flow.every, hp = flow.hp, left = flow.left ~= nil and flow.left - spent or nil }
        before            = before + spent * flow.hp
    end
    local lasting, lowest = M.lasts(crew, member, order, member.max_hp, member.facing, after, true)
    local need            = lasting < math.huge and member.max_hp or member.max_hp - lowest + 1
    local short           = need - member.hp - before
    if short <= 0 then
        return nil
    end
    return { by = contact, hp = need, short = short }
end

function M.due(crew, member, order, pressed)
    local now     = crew.now
    local contact = pressed > 0 and now or nil
    if contact == nil then
        local scout    = {}
        local pressing = crew.pressing or M.pressing(crew)
        for _, oid in ipairs(engine.nearing(pressing.native, member.name, member.x, member.y, pressing.slots[member] or 0)) do
            local mob  = crew.mobs[oid]
            local walk = danger.gap(crew, scout, mob, member)
            if walk ~= nil then
                local first = math.max(mob.acted + mob.period, now, mob.still or 0) + (walk - 1) * mob.period
                contact     = contact == nil and first or math.min(contact, first)
            end
        end
        for _, caster in ipairs(member.storm ~= nil and member.storm.casters or {}) do
            contact = math.min(contact or math.huge, caster.acts)
        end
        if contact == nil then
            return nil
        end
    end
    local beat = crew.beat
    if order.steady ~= nil and contact - now - math.ceil((member.max_hp - member.hp) / order.steady.hp) * beat >= crew.pace * crew.horizon then
        return nil
    end
    local steady = order.steady
    local heal   = steady ~= nil and member.mp >= steady.mp and { { at = contact + beat, every = beat, hp = steady.hp } } or M.relief(crew, member)
    for _, flow in ipairs(heal) do
        flow.at = math.max(flow.at, contact + beat)
    end
    local lasting, lowest = M.lasts(crew, member, order, member.max_hp, member.facing, heal, true, { ahead = math.huge, till = contact + crew.pace * crew.horizon })
    local need            = lasting < math.huge and member.max_hp or member.max_hp - lowest + 1
    local guard           = order.guard
    if guard ~= nil then
        local start = math.max(contact, member.buffs[guard.spell] or 0)
        _, lowest   = M.lasts(crew, member, order, member.max_hp, member.facing, nil, true, { ahead = math.huge, from = start, till = start + beat / guard.chance + beat })
        need        = math.min(need, member.max_hp - lowest + 1)
    end
    return { by = contact, hp = need }
end

function M.pressing(crew, mobs)
    local slots, spots = {}, {}
    for _, other in pairs(crew.members) do
        if state.present(other) then
            spots[#spots + 1] = other.x
            spots[#spots + 1] = other.y
            slots[other]      = #spots // 2
        end
    end
    return { native = engine.press(mobs or crew.mobs, spots), slots = slots }
end

function M.rested(mob, skill)
    local chant = (mob.chants or {})[skill.effect]
    if chant == nil or (chant.before ~= nil and chant.at - chant.before < skill.delay) then
        return 0
    end
    return chant.at + skill.delay
end

function M.storm(crew, member, order)
    local casters, shots, flow, tempo = {}, {}, 0, nil
    for _, mob in pairs(crew.mobs) do
        local kind = mob.id ~= nil and hunting.mobs[mob.id] or nil
        if kind ~= nil and kind.skills ~= nil and mob.aims ~= false then
            local skills, ready = {}, {}
            for _, skill in ipairs(kind.skills) do
                local share = M.within(crew, mob, skill, member.x, member.y) and M.portion(skill, function() return M.aimed(crew, mob, member) end) or 0
                if share > 0 then
                    ready[#ready + 1]   = M.rested(mob, skill)
                    skills[#skills + 1] = share == 1 and skill or setmetatable({ chance = skill.chance * share }, { __index = skill })
                end
            end
            local still  = math.max((mob.still or 0) - crew.now, 0)
            local window = crew.pace * crew.horizon
            local one    = { speed = kind.speed, skills = skills }
            local fresh  = still < kind.speed and rain.shots(one, true) or {}
            if #skills > 0 and still < window then
                casters[#casters + 1] = { mob = mob, acts = math.max(mob.acted + mob.period, crew.now, mob.still or 0), speed = mob.period, skills = skills, ready = ready }
                flow                  = flow + rain.flow(one) * (1 - still / window)
                tempo                 = math.min(tempo or kind.speed, kind.speed)
            end
            table.move(fresh, 1, #fresh, #shots + 1, shots)
        end
    end
    if #casters == 0 then
        return nil
    end
    local lap    = crew.plan ~= nil and crew.plan.lap ~= nil and crew.plan.lap * 1000 or nil
    local swell  = (1000 + (crew.swell or 0)) / 1000
    local beat   = crew.beat
    local first  = math.huge
    local cure   = order.cure or 0
    local steady = order.steady
    if steady ~= nil and (member.mp >= steady.mp or order.charge ~= nil) then
        first = math.max(crew.now, member.casting or 0) + beat + (member.mp >= steady.mp and 0 or beat / order.charge.chance)
        cure  = cure + steady.hp / beat
    end
    for _, relief in ipairs(M.relief(crew, member)) do
        first = math.min(first, relief.at)
    end
    return {
        casters = casters,
        lap = lap,
        swell = swell,
        raw = flow * swell,
        flow = M.bear(crew, member, flow * swell * 1000000) / 1000000,
        burst = M.bear(crew, member, rain.worst(shots, lap ~= nil and lap / tempo or nil) * swell),
        first = first,
        cure = cure,
        seen = {}
    }
end

function M.pelting(crew, member)
    local shots, tempo = {}, nil
    for _, mob in pairs(crew.mobs) do
        local kind = mob.id ~= nil and hunting.mobs[mob.id] or nil
        if kind ~= nil and kind.skills ~= nil and mob.aims ~= false and math.max((mob.still or 0) - crew.now, 0) < kind.speed then
            local skills = {}
            for _, skill in ipairs(kind.skills) do
                local share = M.within(crew, mob, skill, member.x, member.y) and M.portion(skill, function()
                    return math.max(M.aimed(crew, mob, member), M.eyed(crew, mob, member) * ((mob.odds or {})[member.name] or 1))
                end) or 0
                if share > 0 then
                    skills[#skills + 1] = setmetatable({ chance = skill.chance * share }, { __index = skill })
                    tempo               = math.min(tempo or kind.speed, kind.speed)
                end
            end
            local fresh = rain.shots({ speed = kind.speed, skills = skills }, true)
            table.move(fresh, 1, #fresh, #shots + 1, shots)
        end
    end
    local lap = crew.plan ~= nil and crew.plan.lap ~= nil and crew.plan.lap * 1000 or nil
    return tempo ~= nil and M.bear(crew, member, rain.worst(shots, lap ~= nil and lap / tempo or nil) * (1000 + (crew.swell or 0)) / 1000) or 0
end

function M.drench(crew, member, from, till)
    local storm = member.storm
    if storm == nil or till <= from then
        return 0
    end
    local key   = from .. ":" .. till
    local worst = storm.seen[key]
    if worst == nil then
        worst           = M.bear(crew, member, rain.worst(rain.volley(storm.casters, from, till), storm.lap ~= nil and storm.lap / (till - from) or nil) * storm.swell)
        storm.seen[key] = worst
    end
    return worst
end

function M.outlasts(crew, member, left)
    local first = crew.now + crew.pace * crew.horizon
    for _, flow in ipairs(M.relief(crew, member)) do
        first = math.min(first, flow.at)
    end
    return M.drench(crew, member, crew.now, first) < left
end

function M.falls(crew, member, hp, from, till, spared)
    local storm   = member.storm
    local casters = {}
    for _, caster in ipairs(storm.casters) do
        local mob = caster.mob
        if (spared == nil or spared(mob) == false) and M.stilled(crew, mob) == false then
            casters[#casters + 1] = caster
        end
    end
    local share = M.bear(crew, member, storm.swell * 1000000) / 1000000
    return share > 0 and rain.fall(casters, hp / share, from, till) or 0
end

function M.lurking(crew)
    local kept = crew.lurkers
    if kept ~= nil and kept.at == crew.now and kept.rev == crew.rev and kept.map == crew.map then
        return kept.kinds
    end
    local kinds, known = {}, {}
    local site         = M.standing(crew, crew.map)
    for _, mob in pairs(site ~= nil and crew.mobs or {}) do
        known[mob.id or 0] = (known[mob.id or 0] or 0) + 1
    end
    for _, entry in ipairs(site ~= nil and site.mobs or {}) do
        local kind  = hunting.mobs[entry.id]
        local count = entry.count - (known[entry.id] or 0)
        if count > 0 and kind ~= nil and kind.skills ~= nil and (combat.attacks[kind.attack] or combat.attacks.NONE).seeks == true then
            kinds[#kinds + 1] = { speed = kind.speed, skills = kind.skills, count = count }
        end
    end
    crew.lurkers = { at = crew.now, rev = crew.rev, map = crew.map, kinds = kinds }
    return kinds
end

function M.eyed(crew, mob, member)
    if mob.aims == nil and (mob.odds == nil or M.aggro(crew, mob.oid) == nil) then
        return 1
    end
    return M.aimed(crew, mob, member)
end

function M.armed(crew, member)
    local list = {}
    for _, mob in pairs(crew.mobs) do
        local kind = mob.id ~= nil and hunting.mobs[mob.id] or nil
        if kind ~= nil and kind.skills ~= nil and mob.aims ~= false then
            local kept = mob.kept ~= nil and mob.kept.name == member.name and mob.kept or nil
            for _, skill in ipairs(kind.skills) do
                local part = rain.reaches(skill) and M.portion(skill, function() return kept ~= nil and 1 or M.eyed(crew, mob, member) end) or 0
                local odds = part > 0 and mob.period / rain.interval(skill, mob.period) * part or 0
                if odds > 0 then
                    local acts      = math.max(mob.acted + mob.period, crew.now, mob.still or 0)
                    local ends      = kept ~= nil and kept.once and skill.shape ~= "around" and acts + mob.period or nil
                    list[#list + 1] = { mob = mob, skill = skill, acts = acts, ends = ends, speed = mob.period, odds = odds, chance = skill.chance * part, damage = skill.damage }
                end
            end
        end
    end
    return list
end

function M.casters(crew, member)
    local kept = member.casters
    if kept ~= nil and kept.at == crew.now and kept.rev == crew.rev and kept.x == member.x and kept.y == member.y then
        return kept.list
    end
    local list = {}
    for _, caster in ipairs(M.armed(crew, member)) do
        if M.within(crew, caster.mob, caster.skill, member.x, member.y) then
            list[#list + 1] = caster
        end
    end
    member.casters = { at = crew.now, rev = crew.rev, x = member.x, y = member.y, list = list }
    return list
end

function M.nears(crew, caster, member, x, y, till)
    local left, right, top, bottom = M.span(crew, caster.mob, caster.skill)
    local away                     = math.max(left - x, x - right, 0) + math.max(top - y, y - bottom, 0)
    local acts                     = caster.acts + away * caster.speed
    if away == 0 or acts >= till then
        return nil
    end
    return setmetatable({ acts = acts, nears = acts }, { __index = caster })
end

function M.slots(crew, casters, swings)
    local turns = {}
    for _, caster in ipairs(casters) do
        turns[#turns + 1] = caster.acts + crew.margin
    end
    for _, swing in ipairs(swings) do
        turns[#turns + 1] = swing.due + crew.margin + 1
    end
    return turns
end

function M.nearing(crew, member, till)
    local list = {}
    for _, caster in ipairs(M.armed(crew, member)) do
        list[#list + 1] = M.nears(crew, caster, member, member.x, member.y, till)
    end
    return list
end

function M.harried(crew, member)
    return #M.casters(crew, member) > 0 or #M.nearing(crew, member, crew.now + crew.pace * crew.horizon) > 0 or (#M.lurking(crew) > 0 and field.blind(crew.field, member.x, member.y) > 0)
end

local function outlasts(crew, member, heal, hp, at, timed, here, close, blind, span)
    local swell = (1000 + (crew.swell or 0)) / 1000
    local share = M.bear(crew, member, swell * 1000000) / 1000000
    if share <= 0 then
        return 0
    end
    local most = 0
    for _, caster in ipairs(here) do
        most = most + caster.damage * share
    end
    for _, mob in ipairs(close) do
        most = most + mob.damage * combat.critical.factor
    end
    local present = 0
    for _, other in pairs(crew.members) do
        present = state.present(other) and present + 1 or present
    end
    local hidden = blind / math.max(1, present)
    local guard  = (crew.orders[member.name] or {}).guard
    local shut   = guard ~= nil and (member.buffs or {})[guard.spell] or 0
    local from   = at
    local live   = 1
    local idle   = {}
    for _, kind in ipairs(hidden > 0 and M.lurking(crew) or {}) do
        for _, skill in ipairs(kind.skills) do
            most = most + (rain.reaches(skill) and skill.damage * share or 0)
        end
    end
    if hp > most * math.ceil(crew.pace * crew.horizon / crew.beat) then
        return 0
    end
    local ends   = at + (span or crew.pace * crew.horizon)
    while from < ends do
        local till  = from + crew.beat + (from == at and crew.margin or 0)
        till        = span ~= nil and math.min(till, ends + crew.margin) or till
        local shots = {}
        local whole = 0
        local mean  = 0
        local function add(odds, damage)
            if odds > 0 and damage > 0 then
                shots[#shots + 1] = { odds = math.min(1, odds), damage = damage }
                whole, mean       = whole + damage, mean + math.min(1, odds) * damage
            end
        end
        local bare  = math.max(from, math.min(till, shut))
        for _, caster in ipairs(bare < till and here or {}) do
            local still  = math.max(bare, caster.mob.still or 0, M.rested(caster.mob, caster.skill) - 2 * (caster.mob.lag or 0), caster.nears or 0)
            local turns  = timed and (still < till and rain.turns(caster, still, till - 1) or 0) or math.max(0, math.min(till, caster.ends or till) - still) / caster.speed
            local odds   = (idle[caster] or 1) * (1 - (1 - caster.chance) ^ turns)
            idle[caster] = (idle[caster] or 1) - odds
            add(odds, caster.damage * share)
        end
        for _, kind in ipairs(hidden > 0 and bare < till and M.lurking(crew) or {}) do
            for _, skill in ipairs(kind.skills) do
                local odds = rain.reaches(skill) and hidden * (till - bare) / rain.interval(skill, kind.speed) or 0
                add(1 - (1 - math.min(1, odds)) ^ kind.count, skill.damage * share)
            end
        end
        for _, mob in ipairs(bare < till and close or {}) do
            local first = mob.due + math.max(0, math.ceil((bare - mob.due) / mob.speed)) * mob.speed
            local turns = timed and mob.loose == false and math.max(0, math.ceil((till - first) / mob.speed)) or till > mob.due and (till - math.max(bare, mob.due)) / mob.speed or 0
            while turns > 0 do
                local odds = math.min(1, turns)
                add(mob.odds * odds * (1 - combat.critical.chance), mob.damage)
                add(mob.odds * odds * combat.critical.chance, mob.damage * combat.critical.factor)
                turns = turns - odds
            end
        end
        live = live * (1 - (whole >= hp and rain.sink(shots, hp) or 0))
        hp   = math.min(member.max_hp, math.max(1, hp - mean + heal))
        from = till
        if live <= 0 or (hp > most and heal >= most) then
            break
        end
    end
    return 1 - live
end

function M.threats(crew, member, spared)
    local list = {}
    for _, caster in ipairs(M.casters(crew, member)) do
        if (spared == nil or spared(caster.mob) == false) and M.pending(crew, caster.mob, "마비") == false then
            list[#list + 1] = { mob = caster.mob, caster = caster, damage = M.bear(crew, member, caster.damage), every = caster.speed }
        end
    end
    for _, mob in pairs(crew.mobs) do
        local gap = abs(mob.x - member.x) + abs(mob.y - member.y)
        if (spared == nil or spared(mob) == false) and mob.aims ~= false and (mob.damage or 0) > 0 and M.eyed(crew, mob, member) > 0 then
            local due = math.max(mob.acted + mob.period, crew.now, mob.still or 0) + math.max(0, gap - 1) * mob.period
            if due < crew.now + crew.pace * crew.horizon then
                local back      = member.facing ~= nil and mob.x == member.x - field.DX[member.facing] and mob.y == member.y - field.DY[member.facing]
                list[#list + 1] = { mob = mob, due = due, damage = M.bear(crew, member, mob.damage) * (back and combat.behind or 1), every = mob.period }
            end
        end
    end
    table.sort(list, function(a, b)
        return a.mob.oid < b.mob.oid or (a.mob.oid == b.mob.oid and a.caster == nil and b.caster ~= nil)
    end)
    return list
end

function M.course(crew, member, threats, heal, plan)
    local window = crew.pace * crew.horizon
    local from   = crew.now
    local hp     = member.hp
    local live   = 1
    local dealt  = 0
    local mends  = 0
    local gone   = {}
    local function strike()
        dealt = dealt + 1
        for mob, casts in pairs(plan.fells) do
            gone[mob] = casts <= dealt or nil
        end
    end
    local function pass(till)
        local shots, whole, mean = {}, 0, 0
        local function add(odds, damage)
            if odds > 0 then
                shots[#shots + 1] = { odds = math.min(1, odds), damage = damage }
                whole, mean       = whole + damage, mean + math.min(1, odds) * damage
            end
        end
        for _, threat in ipairs(threats) do
            if gone[threat.mob] == nil then
                if threat.caster ~= nil then
                    add(math.min(1, rain.turns(threat.caster, from, till)) * threat.caster.odds, threat.damage)
                else
                    for _ = math.max(0, math.ceil((from - threat.due) / threat.every)), math.ceil((till - threat.due) / threat.every) - 1 do
                        add(1 - combat.critical.chance, threat.damage)
                        add(combat.critical.chance, threat.damage * combat.critical.factor)
                    end
                end
            end
        end
        live = live * (1 - (whole >= hp and rain.sink(shots, hp) or 0))
        hp   = math.max(1, hp - mean)
        from = till
        return 1 - live > plan.limit
    end
    local function mend()
        hp = math.min(member.max_hp, hp + heal)
    end
    local function owed()
        local sum = 0
        for _, threat in ipairs(threats) do
            sum = sum + (gone[threat.mob] == nil and threat.damage * math.ceil(window / threat.every) or 0)
        end
        return hp < math.min(member.max_hp, sum)
    end
    for index = 1, plan.lead + plan.heals + plan.rest do
        if index > plan.lead and index <= plan.lead + plan.heals then
            mend()
        else
            strike()
        end
        if pass(from + crew.beat) then
            return nil
        end
    end
    if plan.charge ~= nil then
        if plan.wait ~= nil and plan.wait > from then
            if pass(plan.wait) then
                return nil
            end
        end
        hp = math.max(math.min(plan.charge.floor, hp), hp - plan.charge.cost)
        if pass(from + crew.beat + crew.margin) then
            return nil
        end
        for _ = 1, math.ceil(window / crew.beat) do
            if owed() then
                mends = mends + 1
                mend()
            else
                strike()
            end
            if pass(from + crew.beat) then
                return nil
            end
        end
    end
    return 1 - live, mends
end

local function openings(crew, mob, target, member)
    local found = {}
    for direction = 1, #field.DX do
        local tx, ty, key = field.walk(crew.field, mob.x, mob.y, direction)
        if tx ~= nil and crew.taken[key] == nil and (tx ~= member.x or ty ~= member.y) and abs(tx - target.x) + abs(ty - target.y) < abs(mob.x - target.x) + abs(mob.y - target.y) then
            found[key] = true
        end
    end
    return found
end

local function pursued(crew, mob)
    if mob.aims ~= nil then
        return crew.members[mob.aims]
    end
    local best, least = nil, nil
    for _, other in pairs(crew.members) do
        local gap = abs(mob.x - other.x) + abs(mob.y - other.y)
        if state.present(other) and (least == nil or gap < least or (gap == least and other.name < best.name)) then
            best, least = other, gap
        end
    end
    return best
end

function M.blocked(crew, mob, member)
    local target = crew.members[mob.aims or false]
    if target == nil or target == member or field.beside(mob, member) == false then
        return 0
    elseif state.present(target) == false then
        return 1
    elseif field.beside(mob, target) then
        return 0
    end
    local free = openings(crew, mob, target, member)
    local acts = math.max(mob.acted + mob.period, mob.still or 0, crew.now)
    local open = {}
    for key in pairs(free) do
        open[key] = 1
    end
    for _, rival in pairs(next(free) ~= nil and crew.mobs or {}) do
        local prey = rival ~= mob and abs(rival.x - mob.x) + abs(rival.y - mob.y) <= 2 and pursued(crew, rival) or nil
        if prey ~= nil and state.present(prey) and field.beside(rival, prey) == false then
            local ways, count = openings(crew, rival, prey, member), 0
            for _ in pairs(ways) do
                count = count + 1
            end
            local first = (acts - math.max(rival.acted + rival.period, rival.still or 0, crew.now)) / (2 * crew.margin) + 0.5
            for key in pairs(ways) do
                if open[key] ~= nil then
                    open[key] = open[key] * (1 - math.max(0, math.min(1, first)) / count)
                end
            end
        end
    end
    local shut = 1
    for _, chance in pairs(open) do
        shut = shut * (1 - chance)
    end
    return shut
end

function M.fronted(crew, mob, member)
    local kind = mob.id ~= nil and hunting.mobs[mob.id] or nil
    if kind == nil or mob.face == nil or mob.x + field.DX[mob.face] ~= member.x or mob.y + field.DY[mob.face] ~= member.y or field.beside(mob, member) == false then
        return 0
    end
    local acts, calm = math.max(mob.acted + mob.period, crew.now, mob.still or 0), 1
    for _, skill in ipairs(kind.skills or {}) do
        calm = skill.shape == "front" and M.rested(mob, skill) <= acts and calm * (1 - skill.chance) or calm
    end
    return 1 - calm
end

function M.swings(crew, member, till, spared)
    local close, far = {}, {}
    for _, mob in pairs(crew.mobs) do
        local gap = abs(mob.x - member.x) + abs(mob.y - member.y)
        local odds = (spared ~= nil and spared(mob) or mob.aims == false) and 0 or M.eyed(crew, mob, member) > 0 and 1 or 1 - (1 - M.blocked(crew, mob, member)) * (1 - M.fronted(crew, mob, member))
        if odds > 0 then
            local due = math.max(mob.acted + mob.period, crew.now, mob.still or 0) + math.max(0, gap - 1) * mob.period
            if due < till then
                local back  = member.facing ~= nil and mob.x == member.x - field.DX[member.facing] and mob.y == member.y - field.DY[member.facing]
                local loose = math.max(mob.acted + mob.period, mob.still or 0) + 2 * (mob.lag or 0) + crew.margin < crew.now
                local list         = gap == 1 and close or far
                list[#list + 1] = { mob = mob, due = due, speed = mob.period, loose = loose, odds = odds, damage = M.bear(crew, member, mob.damage or 0) * (back and combat.behind or 1) }
            end
        end
    end
    table.sort(far, function(a, b)
        return a.due < b.due or (a.due == b.due and a.mob.oid < b.mob.oid)
    end)
    local free = 0
    for direction = 1, #far > 0 and #field.DX or 0 do
        local tx, _, key = field.walk(crew.field, member.x, member.y, direction)
        free             = tx ~= nil and (crew.taken or {})[key] == nil and free + 1 or free
    end
    for index = 1, math.min(free, #far) do
        close[#close + 1] = far[index]
    end
    return close
end

function M.brunt(crew, member)
    local most = 0
    for _, swing in ipairs(M.swings(crew, member, crew.now + 2 * crew.beat + crew.margin)) do
        most = math.max(most, swing.odds * swing.damage * combat.critical.factor)
    end
    local share = M.bear(crew, member, 1000000 + 1000 * (crew.swell or 0)) / 1000000
    for _, caster in ipairs(M.casters(crew, member)) do
        most = math.max(most, caster.damage * share)
    end
    return most
end

function M.succumbs(crew, member, heal, hp, at, timed, spared)
    local here = {}
    for _, caster in ipairs(M.casters(crew, member)) do
        if (spared == nil or spared(caster.mob) == false) and M.pending(crew, caster.mob, "마비") == false then
            here[#here + 1] = caster
        end
    end
    for _, caster in ipairs(M.nearing(crew, member, at + crew.pace * crew.horizon)) do
        if (spared == nil or spared(caster.mob) == false) and M.pending(crew, caster.mob, "마비") == false then
            here[#here + 1] = caster
        end
    end
    local close = M.swings(crew, member, at + crew.pace * crew.horizon, spared)
    return outlasts(crew, member, heal, hp, at, timed, here, close, field.blind(crew.field, member.x, member.y))
end

function M.drain(crew, member, casters, swings, till)
    local share = M.bear(crew, member, 1000000 + 1000 * (crew.swell or 0)) / 1000000
    local sum   = 0
    for _, caster in ipairs(casters) do
        local from = math.max(crew.now, caster.mob.still or 0, M.rested(caster.mob, caster.skill))
        sum        = sum + (from < till and (1 - (1 - caster.chance) ^ rain.turns(caster, from, till - 1)) * caster.damage * share or 0)
    end
    for _, swing in ipairs(swings) do
        local turns = math.max(0, math.ceil((till - swing.due) / swing.speed))
        sum         = sum + turns * swing.odds * swing.damage * (1 + combat.critical.chance * (combat.critical.factor - 1))
    end
    return sum
end

function M.shown(crew, member, heal, hp, at, toll, span)
    local casters = {}
    for _, caster in ipairs(M.armed(crew, member)) do
        if M.pending(crew, caster.mob, "마비") == false then
            local left, right, top, bottom = M.span(crew, caster.mob, caster.skill)
            casters[#casters + 1]          = { caster = caster, left = left, right = right, top = top, bottom = bottom }
        end
    end
    local known, open = {}, {}
    local function unseen(notch)
        open[notch] = open[notch] or outlasts(crew, member, heal, hp, at, false, {}, {}, notch / combat.shades, span)
        return open[notch]
    end
    local till = at + crew.pace * crew.horizon
    return function(x, y)
        local here, marks = {}, {}
        for index, one in ipairs(casters) do
            local near = nil
            if x >= one.left and x <= one.right and y >= one.top and y <= one.bottom then
                near = one.caster
            else
                near = M.nears(crew, one.caster, member, x, y, till)
            end
            if near ~= nil then
                here[#here + 1], marks[#marks + 1] = near, index .. ":" .. (near.nears or 0)
            end
        end
        local kind  = table.concat(marks, ",")
        local blind = field.blind(crew.field, x, y) * combat.shades
        local notch = math.floor(blind)
        local risk  = blind > notch and unseen(notch) + (unseen(notch + 1) - unseen(notch)) * (blind - notch) or unseen(notch)
        local close = M.swings(crew, setmetatable({ x = x, y = y }, { __index = member }), till)
        if toll == nil then
            known[kind] = known[kind] or outlasts(crew, member, heal, hp, at, span ~= nil, here, {}, 0, span)
            local blows = #close > 0 and outlasts(crew, member, heal, hp, at, true, {}, close, 0, span) or 0
            return 1 - (1 - known[kind]) * (1 - risk) * (1 - blows)
        end
        local function lost(from)
            local mark  = kind .. "@" .. from
            known[mark] = known[mark] or outlasts(crew, member, heal, hp, from, true, here, {}, 0)
            local blows = #close > 0 and outlasts(crew, member, heal, hp, from, true, {}, close, 0) or 0
            return 1 - (1 - known[mark]) * (1 - risk) * (1 - blows) + (from - at) * toll
        end
        local least = lost(at)
        for _, from in ipairs(M.slots(crew, here, close)) do
            if from > at and from < till and (from - at) * toll < least then
                least = math.min(least, lost(from))
            end
        end
        return least
    end
end

function M.weather(crew, member, left, mend, from, till)
    local storm = member.storm
    local first = storm.first
    local cure  = storm.cure
    if mend ~= nil then
        first, cure = math.huge, 0
        for _, flow in ipairs(mend) do
            first = math.min(first, flow.at)
            cure  = cure + flow.hp / flow.every
        end
    end
    local heals = math.min(till, math.max(first, from))
    local worst = M.drench(crew, member, from, heals)
    if left <= worst then
        local low, high = from, heals
        while high - low > crew.margin do
            local half = (low + high) // 2
            if M.drench(crew, member, from, half) >= left then
                high = half
            else
                low = half
            end
        end
        return worst, 0, heals, high - crew.now
    end
    local loss = storm.flow - cure
    local ends = loss > 0 and heals + (left - worst) / loss or math.huge
    return worst, mend ~= nil and storm.flow or math.max(loss, 0), heals, ends < till and ends - crew.now or math.huge
end

function M.lasts(crew, member, order, left, face, mend, apart, span)
    local venom = M.venom(crew, member, left, mend)
    if member.storm == nil and venom == nil then
        return M.withstands(crew, member, order, left, face, mend, mend, apart, span)
    elseif member.storm == nil then
        return M.withstands(crew, member, order, left, face, mend, table.move(mend or {}, 1, #(mend or {}), #venom + 1, venom), apart, span)
    end
    local now                      = crew.now
    local from                     = span ~= nil and span.from or now
    local till                     = span ~= nil and span.till or now + crew.pace * crew.horizon
    local worst, loss, heals, ends = M.weather(crew, member, left, mend, from, till)
    local flows                    = venom or {}
    for _, flow in ipairs(mend or {}) do
        flows[#flows + 1] = flow
    end
    flows[#flows + 1]              = loss > 0 and { at = heals, every = crew.beat, hp = -loss * crew.beat } or nil
    local held                     = left > worst and left - worst or left
    local lasting, lowest, contact = M.withstands(crew, member, order, held, face, mend, #flows > 0 and flows or nil, apart, span)
    return math.min(lasting, ends), math.min(lowest, left - worst), contact
end

function M.withstands(crew, member, order, left, face, mend, flows, apart, span)
    local now    = crew.now
    local window = crew.pace * crew.horizon
    local width  = crew.field.width
    local back   = face ~= nil and (member.y - field.DY[face]) * width + member.x - field.DX[face] or nil
    local plan   = crew.field
    local first  = now
    if mend ~= nil and ((span ~= nil and span.dire == true) or M.cornered(crew, member)) then
        first = now + window
        for _, flow in ipairs(mend) do
            first = math.min(first, flow.at)
        end
    end
    local walks = 0
    for step = 1, #field.DX do
        if field.walk(plan, member.x, member.y, step) ~= nil then
            walks = walks | (1 << (step - 1))
        end
    end
    local pressing = order.pressing or crew.pressing or M.pressing(crew)
    return engine.lasts(pressing.native, member.name, member.x, member.y, pressing.slots[member] or 0, now, span ~= nil and span.ahead or now + window,
        span ~= nil and span.till or now + window, span ~= nil and span.from or now, back, width, walks, first, left, member.max_hp,
        (crew.harm or 0) / math.max(crew.fought or 0, crew.pace), order.blow * (1 + combat.critical.chance * (combat.critical.factor - 1)),
        order.blow * combat.critical.factor, combat.behind, apart == true, flows)
end

function M.stands(crew, member, order, left, face, mend, span)
    return M.lasts(crew, member, order, left, face or member.facing, mend, nil, span) == math.huge
end

local function stoked(member, order)
    return member.mp >= order.strike.mp or order.drink ~= nil or member.dry == false or order.charge ~= nil
end

local function fueled(crew, member, order)
    if stoked(member, order) then
        return true
    end
    for name, plan in pairs(crew.orders) do
        local other = crew.members[name]
        if plan.pour ~= nil and plan.drink ~= nil and other ~= nil and other ~= member and state.present(other) then
            return true
        end
    end
    return false
end

function M.might(crew, member, order)
    local bent, strike = crew.bents[member.name], order.strike
    local able         = strike ~= nil and fueled(crew, member, order) and
        M.stands(crew, member, order, member.max_hp - math.floor(member.max_hp * strike.cost), nil, M.relief(crew, member), { dire = true })
    local idle         = able and 0 or bent.burst
    return bent.power - idle, bent.whole - idle, able
end

function M.stifled(crew, member, order)
    if order.strike == nil or order.bereft == true or stoked(member, order) then
        return false
    end
    local _, _, able = M.might(crew, member, order)
    return able
end

function M.mended(crew, member, order)
    local short = (order.blow or 0) * combat.behind * combat.critical.factor - member.hp
    if short <= 0 then
        return 0
    end
    local window = crew.pace * crew.horizon
    local heals  = {}
    for _, flow in ipairs(M.relief(crew, member)) do
        local at = math.max(flow.at, crew.now)
        while at <= crew.now + window do
            heals[#heals + 1] = { at = at, hp = flow.hp }
            at                = at + flow.every
        end
    end
    table.sort(heals, function(a, b)
        return a.at < b.at
    end)
    for _, heal in ipairs(heals) do
        short = short - heal.hp
        if short <= 0 then
            return heal.at - crew.now
        end
    end
    return window
end

function M.dent(crew, member, order, blow)
    local window = crew.pace * crew.horizon
    local kept   = math.min(window, (M.lasts(crew, member, order, member.hp, member.facing, M.relief(crew, member))))
    local hurt   = member.hp > blow and math.min(window, (M.lasts(crew, member, order, member.hp - blow, member.facing, M.relief(crew, member)))) or 0
    return kept - hurt
end

function M.finishes(crew, member, order, prey)
    local rate = (crew.harm or 0) > 0 and crew.harm / math.max(crew.fought or 0, crew.pace) or (member.swing or 0) / crew.swing
    if rate <= 0 or order.blow == nil then
        return false
    end
    local span = prey.hp / rate
    if span > crew.pace * crew.horizon then
        return false
    end
    local till = crew.now + span
    return M.stands(crew, member, order, member.hp, nil, M.relief(crew, member), { ahead = till, till = till })
end


function M.hostile(crew, mob)
    local kind = mob.id ~= nil and hunting.mobs[mob.id] or nil
    return kind == nil or (combat.attacks[kind.attack] or combat.attacks.NONE).seeks or M.aggro(crew, mob.oid) ~= nil
end

function M.targets(crew, mob, member)
    local holder = M.aggro(crew, mob.oid)
    if holder ~= nil then
        return holder == member.name
    end
    local kind = mob.id ~= nil and hunting.mobs[mob.id] or nil
    return kind == nil or (combat.attacks[kind.attack] or combat.attacks.NONE).seeks
end

function M.retrieving(crew)
    for _, member in pairs(crew.members) do
        if state.present(member) and member.lost ~= nil then
            return true
        end
    end
    return false
end

function M.blockers(crew, lead)
    local found = {}
    local map   = crew.field
    local width = map.width
    local way   = crew.onward ~= nil and field.onto(map, crew.onward.map) or nil
    local here  = lead.y * width + lead.x
    local least = way ~= nil and way.steps[here] or nil
    if least == nil then
        return found
    end
    local walled = {}
    for _, mob in pairs(crew.mobs) do
        walled[mob.y * width + mob.x] = true
    end
    local depth, queue, head = { [here] = 0 }, { here }, 1
    while queue[head] ~= nil do
        local at = queue[head]
        head     = head + 1
        if way.steps[at] < least then
            return found
        end
        for direction = 1, 4 do
            local tx, _, key = field.walk(map, at % width, at // width, direction)
            if tx ~= nil and depth[key] == nil and walled[key] == nil and way.steps[key] ~= nil and depth[at] < field.RADIUS then
                depth[key]        = depth[at] + 1
                queue[#queue + 1] = key
            end
        end
    end
    local order    = crew.orders[crew.lead]
    local harm     = crew.harm or 0
    local rate     = harm > 0 and harm / math.max(crew.fought or 0, crew.pace) or (lead.swing or 0) / crew.swing
    local stands   = order ~= nil and order.blow ~= nil and M.stands(crew, lead, order, lead.hp)
    local fetching = M.retrieving(crew)
    for oid, mob in pairs(crew.mobs) do
        local ahead = (way.steps[mob.y * width + mob.x] or math.huge) < least
        if stands and rate > 0 and ahead and field.beside(mob, lead) and (fetching == false or M.hostile(crew, mob)) and mob.hp / rate <= crew.pace * crew.horizon then
            found[oid] = true
        end
    end
    return found
end

function M.prey(crew)
    crew.prey   = nil
    local lead  = crew.lead ~= nil and crew.members[crew.lead] or nil
    local width = crew.field.width
    if lead == nil or lead.dead == true or lead.elsewhere ~= nil or next(crew.mobs) == nil then
        return
    end
    if (crew.gate == true and crew.field.hunting == false) or crew.pass == true then
        crew.prey = M.blockers(crew, lead)
        return
    end
    local goal = nil
    for _, member in pairs(crew.members) do
        if state.present(member) and member.corpse ~= nil then
            goal = member.corpse
        end
    end
    local anchor = goal == nil and crew.anchor or nil
    local way    = nil
    if goal == nil and anchor == nil and crew.gate ~= true then
        if crew.onward == nil or crew.toll == nil or (crew.harm or 0) <= 0 or M.swept(crew) == false then
            return
        end
        way = field.onto(crew.field, crew.onward.map)
        if way == nil or way.steps[lead.y * width + lead.x] == nil then
            return
        end
    end
    local prey = {}
    for oid, mob in pairs(crew.mobs) do
        for _, member in pairs(crew.members) do
            if state.present(member) and field.beside(mob, member) and (goal == nil or M.hostile(crew, mob)) then
                prey[oid] = true
            end
        end
        if anchor ~= nil and field.sees(crew.field, anchor.x, anchor.y, mob.x, mob.y) then
            prey[oid] = true
        end
    end
    for _, member in pairs(crew.members) do
        local corpse = state.present(member) and member.corpse or nil
        if corpse ~= nil then
            local back = crew.back
            if back == nil or back.x ~= corpse.x or back.y ~= corpse.y or back.field ~= crew.field then
                back      = { x = corpse.x, y = corpse.y, field = crew.field, steps = field.flow(crew.field, corpse.x, corpse.y) }
                crew.back = back
            end
            local apart = back.steps[member.y * width + member.x]
            for oid, mob in pairs(crew.mobs) do
                local near = back.steps[mob.y * width + mob.x]
                if apart ~= nil and near ~= nil and near < apart and M.hostile(crew, mob) then
                    prey[oid] = true
                end
            end
        end
    end
    if way ~= nil then
        local from = crew.reach
        if from == nil or from.x ~= lead.x or from.y ~= lead.y then
            from       = { x = lead.x, y = lead.y, steps = field.flow(crew.field, lead.x, lead.y) }
            crew.reach = from
        end
        local rate = crew.harm / math.max(crew.fought or 0, crew.pace)
        local home = way.steps[lead.y * width + lead.x]
        for oid, mob in pairs(crew.mobs) do
            local key  = mob.y * width + mob.x
            local near = from.steps[key]
            local back = way.steps[key]
            if prey[oid] == nil and near ~= nil and back ~= nil then
                local detour = math.max(near - 1, 0) * crew.pace + mob.hp / rate + (back - home) * crew.pace
                prey[oid]    = M.worth(crew, mob) > crew.toll * detour or nil
            end
        end
    end
    crew.prey = prey
end

function M.lanes(crew, me, leap)
    local map, spots = crew.field, {}
    for _, mob in pairs(crew.mobs) do
        local sides = M.hunted(crew, mob) and math.max(mob.acted + mob.period, mob.still or 0) > crew.now + crew.pace and 4 or 0
        for direction = 1, sides do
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
                for _, name in ipairs(crew.menders) do
                    local healer = crew.members[name]
                    if state.present(healer) and field.sees(map, healer.x, healer.y, landed.x, landed.y) == false then
                        open = false
                    end
                end
            end
            local missed = me.missed
            if open and missed ~= nil and missed.spell == leap.spell and missed.x == x and missed.y == y and missed.oid == mob.oid and missed.mx == mob.x and missed.my == mob.y then
                open = false
            end
            if open then
                spots[#spots + 1] = { x = x, y = y, face = direction, mob = mob }
            end
        end
    end
    return spots
end

function M.soak(damage, defense)
    local steps   = (100 - defense) // 10
    local percent = -125 + (steps * (2 * 14.75 - (steps - 1) / 2)) / 2
    local left    = damage - math.floor(percent * damage / 100)
    return left > 0 and left or 0
end

function M.guard(crew, mob, spell)
    local guard = (mob.defense or 0) + (mob.cursed == true and (crew.curse or 0) or 0)
    for name, ends in pairs(mob.marks or {}) do
        local known = magic.spells[name]
        if name ~= spell and ends > crew.now and known ~= nil and known.mark ~= nil then
            guard = guard + known.mark.defense
        end
    end
    return guard
end

function M.harm(crew, mob, damage, spell, mark)
    local guard = M.guard(crew, mob, spell) + (mark ~= nil and mark.defense or 0)
    return M.soak(damage, math.max(-combat.defense_limit, math.min(combat.defense_limit, guard)))
end

function M.struck(crew, me, strike, mob)
    return math.min(M.harm(crew, mob, M.power(crew, me, strike.damage), strike.spell, strike.mark), mob.hp)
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
        local own = state.present(member) and member.away ~= true and map.land[member.y * map.width + member.x] or nil
        if own ~= nil then
            if own == land then
                return true
            end
            any = true
        end
    end
    return land == nil or any == false
end

local function hit(own)
    local most = type((own.draw or {}).damage) == "number" and own.draw.damage or 0
    for _, nuke in ipairs(own.nukes or {}) do
        if type(nuke.damage) == "number" and nuke.damage > most then
            most = nuke.damage
        end
    end
    return most
end

function M.urge(crew, member, charge)
    local urge = 1
    for _, name in ipairs(charge.ratios) do
        local left = math.max(0, (member.ready[name] or 0) - crew.now)
        urge       = urge + (1 - charge.chance) ^ (left / crew.beat)
    end
    return urge
end

function M.refill(crew, member, charge, rate)
    local lack = math.max(0, (member.max_mp or 0) - member.mp)
    local full = { hp = member.hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp, weapon = member.weapon }
    local gain = 0
    for _, name in ipairs(charge.ratios) do
        local spell = magic.spells[name]
        local out   = spell.damage or spell.hp
        local cost  = M.amount(spell.mp, full)
        local left  = math.max(0, (member.ready[name] or 0) - crew.now)
        if type(out) == "function" and cost > 0 then
            gain = gain + lack * out(full) / cost * (1 - charge.chance) ^ (left / crew.beat)
        end
    end
    if #charge.ratios == 0 then
        gain = lack * rate
    end
    return gain * charge.chance
end

function M.displaced(crew, me, order, best)
    local steady = order.steady
    if steady == nil or me.mp < steady.mp then
        return 0
    end
    local heal          = M.amount(steady.hp, me)
    local wanted, hands = 0, 0
    for name, member in pairs(crew.members) do
        local plan = crew.orders[name]
        if member ~= me and state.present(member) and member.hp < member.max_hp and field.sees(crew.field, me.x, me.y, member.x, member.y) then
            local casts = (member.max_hp - member.hp) // heal
            if math.min(member.peril or math.huge, member.verge or math.huge) <= crew.pace * crew.horizon then
                wanted = wanted + math.max(1, casts)
            elseif plan ~= nil and plan.strike ~= nil and heal * plan.strike.rate > (best or 0) then
                wanted = wanted + casts
            end
        end
    end
    for _, name in ipairs(crew.menders) do
        hands = hands + (state.present(crew.members[name]) and 1 or 0)
    end
    return math.min(1, wanted / math.max(1, hands))
end

function M.parched(member, charge, urge, forgone)
    local top  = member.max_mp or 0
    local toll = math.max(0, math.min(charge.cost, member.hp) - charge.floor)
    return top > 0 and (top - member.mp) * urge * member.hp > (toll + (forgone or 0) * member.hp) * top
end

function M.refills(crew, member, order)
    local charge = order.charge
    if charge == nil or member.mp >= member.max_mp or (member.mp < charge.mp and (order.drink == nil or ((member.stock or {})[order.drink] or 0) <= 0)) then
        return false
    end
    return M.stands(crew, member, order, member.hp - math.min(charge.cost, member.hp))
end

function M.casts(member, own)
    local full        = { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp, weapon = member.weapon }
    local kept, rated = {}, nil
    if own.charge == nil then
        if own.strike ~= nil then
            rated = { spell = own.strike.spell, damage = M.amount(own.strike.damage, full), mp = math.max(1, own.strike.mp) }
        end
        for _, nuke in ipairs(own.nukes or {}) do
            local damage, mp = M.amount(nuke.damage, full), M.amount(nuke.mp, full)
            if nuke.delay == nil and nuke.limit == nil and mp > 0 and (rated == nil or damage / mp > rated.damage / rated.mp) then
                rated = { spell = nuke.spell, damage = damage, mp = mp }
            end
        end
    end
    local least = rated ~= nil and rated.damage / rated.mp or 0
    for _, nuke in ipairs(own.nukes or {}) do
        local box  = nuke.shape == "box" and nuke.box or combat.sight
        local most = nuke.shape == "one" and 1 or nuke.shape == "cross" and #field.DX or nuke.shape == "spot" and #field.DX + 1 or (2 * box.x + 1) * (2 * box.y + 1) - 1
        if M.amount(nuke.damage, full) * most >= least * M.amount(nuke.mp, full) then
            kept[#kept + 1] = nuke
        end
    end
    return kept, rated
end

function M.firepower(crew, member, own, fed, clock, most)
    local sight = math.max(combat.sight.x, combat.sight.y)
    local full  = { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp, weapon = member.weapon }
    local casts = {}
    local function add(damage, period, reach, touch)
        casts[#casts + 1] = { damage = math.min(M.amount(damage, full), most or math.huge), share = crew.beat / math.max(period, crew.beat), reach = math.max(1, reach), touch =
        touch }
    end
    local splash = 1
    for name, side in pairs(magic.splashes or {}) do
        if member.spells[name] ~= nil then
            splash = splash + side.rate * side.sides * M.flank(member, side.sides)
        end
    end
    local total = (member.swing or 0) * (own.cloak ~= nil and own.cloak.rate or 1) * splash / crew.swing
    local near  = total
    local close = total
    local base  = total
    local touch = 0
    local burst = 0
    if own.strike ~= nil then
        add(math.min(member.max_hp * own.strike.cost, fed * crew.beat) * own.strike.rate, crew.beat, 1)
        casts[#casts].strike = true
    end
    for _, nuke in ipairs(M.casts(member, own)) do
        local reach = (nuke.shape == "cross" and 1) or (nuke.shape == "box" and math.max(nuke.box.x, nuke.box.y)) or sight
        add(nuke.damage, (M.amount(nuke.delay, full)) * 1000, reach, true)
    end
    for _, blast in ipairs(own.blasts or {}) do
        add(blast.damage, blast.delay, math.max(blast.reach.x, blast.reach.y))
    end
    table.sort(casts, function(a, b)
        return a.damage > b.damage or (a.damage == b.damage and a.reach > b.reach)
    end)
    local left = clock and 1 or math.huge
    for _, cast in ipairs(casts) do
        local share = math.min(left, cast.share)
        total       = total + cast.damage / crew.beat * share
        near        = near + cast.damage / crew.beat * share / cast.reach
        close       = close + cast.damage / crew.beat * share * math.max(0, sight - cast.reach) / (sight - 1)
        touch       = touch + (cast.touch and cast.damage / crew.beat * share * math.max(0, sight - cast.reach) / (sight - 1) or 0)
        burst       = burst + (cast.strike and cast.damage / crew.beat * share or 0)
        left        = left - share
    end
    return total, near, close, base, touch, burst
end

function M.bent(crew, member, own, fed, fuel)
    local total, _, near, _, touch, burst = M.firepower(crew, member, own, fed, true)
    local full                            = { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp }
    local mend                            = own.steady ~= nil and M.amount(own.steady.hp, full) / crew.beat * fuel or 0
    local whole                           = total + mend
    local stand                           = member.max_hp * 1000 / math.max(1, M.soak(1000, member.armor or member.defense or 0))
    local front                           = (member.swing or 0) * (own.cloak ~= nil and own.cloak.rate or 1) * 1000 / crew.swing
    if own.strike ~= nil then
        front = front + member.max_hp * own.strike.cost * own.strike.rate * 1000 / crew.beat
    end
    return {
        melee = whole > 0 and near / whole or 1,
        ranged = whole > 0 and (total - near) / whole or 0,
        mend = whole > 0 and mend / whole or 0,
        stand = stand,
        front = stand * front,
        near = near,
        power = total,
        whole = whole,
        touch = touch,
        burst = burst,
        free = 0
    }
end

function M.assign(crew)
    local names = {}
    for name in pairs(crew.members) do
        table.insert(names, name)
    end
    table.sort(names)
    local kits, pool, strikers = {}, 0, 0
    for _, name in ipairs(names) do
        kits[name] = kit(crew.members[name])
    end
    local heals = {}
    for _, name in ipairs(names) do
        local member, steady = crew.members[name], kits[name].steady
        heals[name]          = steady ~= nil and M.amount(steady.hp, { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp }) or 0
    end
    for _, name in ipairs(names) do
        local own, best = kits[name], 0
        for _, other in ipairs(names) do
            best = other ~= name and math.max(best, heals[other]) or best
        end
        if own.steady ~= nil and own.charge == nil and heals[name] * crew.members[name].max_mp <= own.steady.mp * best then
            own.steady = nil
        end
    end
    for _, name in ipairs(names) do
        local member, own = crew.members[name], kits[name]
        if own.steady ~= nil then
            local full = { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp }
            pool       = pool + M.amount(own.steady.hp, full) / crew.beat
        end
        if own.strike ~= nil and (own.strike.cost or 0) > 0 then
            strikers = strikers + 1
        end
    end
    local powers, lead = {}, nil
    crew.bents         = {}
    for _, name in ipairs(names) do
        local fuel = nil
        for _, other in ipairs(names) do
            local strike = other ~= name and kits[other].strike or nil
            if strike ~= nil and (fuel == nil or strike.rate > fuel) then
                fuel = strike.rate
            end
        end
        local fed         = strikers > 0 and pool / strikers or 0
        crew.pool         = pool
        crew.strikers     = strikers
        local bent        = M.bent(crew, crew.members[name], kits[name], fed, fuel or 1)
        local total, near = M.firepower(crew, crew.members[name], kits[name], fed)
        local best        = lead ~= nil and crew.bents[lead] or nil
        crew.bents[name]  = bent
        powers[name]      = { total = total, score = total > 0 and near / total or 0 }
        if best == nil or bent.front > best.front or (bent.front == best.front and bent.stand > best.stand) then
            lead = name
        end
    end
    if crew.dictated ~= nil and crew.bents[crew.dictated] ~= nil then
        lead = crew.dictated
    end
    for _, name in ipairs(names) do
        local most            = crew.bents[lead].front
        crew.bents[name].free = most > 0 and crew.bents[name].front / most or (name == lead and 1 or 0)
    end
    crew.lead    = lead
    crew.powers  = powers
    crew.menders = {}
    crew.roster  = {}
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
        local own   = kits[name]
        local wards = {}
        if own.steady ~= nil or own.guard ~= nil or own.boons ~= nil then
            table.insert(wards, lead)
            for _, other in ipairs(names) do
                if other ~= lead then
                    table.insert(wards, other)
                end
            end
        end
        if own.steady ~= nil then
            table.insert(crew.menders, name)
        end
        table.insert(crew.roster, name)
        crew.orders[name] = {
            legs = name == lead and "engage" or "follow",
            reach = { x = combat.sight.x - combat.adjacent, y = combat.sight.y - combat.adjacent },
            exposed = own.guard ~= nil and 1 - own.guard.time / (own.guard.time + crew.beat / own.guard.chance) or 1,
            lead = lead,
            wards = wards,
            strike = own.strike,
            keeps = own.keeps,
            leaps = own.leaps,
            sweeps = own.sweeps,
            doom = own.doom,
            cloak = own.cloak,
            ambush = own.ambush,
            spares = own.spares,
            copy = own.copy,
            steady = own.steady,
            balm = own.steady == nil and own.balm or nil,
            tonic = own.steady ~= nil and own.balm or nil,
            charge = own.charge,
            pour = own.pour,
            guard = own.guard,
            burst = own.burst,
            wave = own.wave,
            boons = own.boons,
            aura = own.aura,
            draw = own.draw,
            surge = own.surge,
            blasts = own.blasts,
            raise = own.raise,
            curse = own.curse,
            cures = own.cures,
            hush = own.hush,
            seize = own.seize,
            poisons = own.poisons,
            stun = own.stun,
            snare = own.snare,
            nukes = own.nukes
        }
    end
    M.feed(crew, kits)
    for _, name in ipairs(names) do
        local order              = crew.orders[name]
        order.casts, order.rated = M.casts(crew.members[name], order)
    end
end

local function spends(list)
    local kept = {}
    for _, entry in ipairs(list or {}) do
        if (entry.cost or 0) <= 0 then
            kept[#kept + 1] = entry
        end
    end
    return #kept > 0 and kept or nil
end

function M.feed(crew, kits)
    for _, order in pairs(crew.orders) do
        local strike = order.strike
        if strike ~= nil and (strike.cost or 0) > 0 and #crew.menders > 0 then
            local fed = false
            for _, healer in ipairs(crew.menders) do
                local own = kits[healer]
                fed       = fed or own.steady.hp * strike.rate >= hit(own)
            end
            if fed == false then
                order.strike, order.doom, order.blasts = nil, nil, nil
                order.spares, order.sweeps             = spends(order.spares), spends(order.sweeps)
            end
        end
    end
end

function M.pocket(crew)
    crew.pocket = nil
    local lead  = crew.lead ~= nil and crew.members[crew.lead] or nil
    local plan  = lead ~= nil and crew.orders[lead.name] or nil
    if lead == nil or lead.dead == true or next(crew.mobs) == nil or plan == nil then
        return
    end
    crew.pocket = engine.pocket(crew.field.terrain, lead.x, lead.y, crew.horizon, crew.mobs, crew.taken, crew.members)
end

function M.frees(crew, me, mob)
    for name, member in pairs(crew.members) do
        if name ~= me.name and state.present(member) and (member.held or 0) <= crew.now and field.beside(mob, member) and M.tied(crew, member) then
            return true
        end
    end
    return false
end

function M.tied(crew, member)
    if (member.held or 0) > crew.now or member.boxed == true then
        return true
    end
    local map = crew.field
    for direction = 1, #field.DX do
        local tx, _, key = field.walk(map, member.x, member.y, direction)
        local holder     = tx ~= nil and crew.taken[key] or nil
        if tx ~= nil and (holder == nil or crew.mobs[holder.oid] ~= holder) then
            return false
        end
    end
    return true
end

function M.leash(crew)
    local lead   = crew.lead ~= nil and crew.members[crew.lead] or nil
    local anchor = crew.anchor
    local map    = crew.field
    if lead == nil or lead.dead == true or lead.elsewhere ~= nil then
        crew.anchor = nil
        return
    end
    if anchor ~= nil then
        local member = crew.members[anchor.name]
        local beset  = false
        for _, mob in pairs(crew.mobs) do
            beset = beset or (member ~= nil and field.beside(mob, member))
        end
        local viewer = crew.self ~= nil and crew.members[crew.self] or nil
        local seen   = member ~= nil and (viewer == nil or field.sees(map, viewer.x, viewer.y, member.x, member.y))
        for direction = 1, #field.DX do
            seen = seen and (viewer == nil or field.sees(map, viewer.x, viewer.y, member.x + field.DX[direction], member.y + field.DY[direction]))
        end
        if member == nil or member.dead == true or member.elsewhere ~= nil or member.x ~= anchor.x or member.y ~= anchor.y or (seen and beset == false and M.tied(crew, member) == false) then
            anchor = nil
        end
    end
    if anchor == nil then
        local from = nil
        for name, member in pairs(crew.members) do
            if name ~= crew.lead and state.present(member) and M.tied(crew, member) then
                from        = from or field.flow(map, lead.x, lead.y)
                local steps = from[member.y * map.width + member.x] or math.huge
                if anchor == nil or steps < anchor.steps or (steps == anchor.steps and name < anchor.name) then
                    anchor = { name = name, x = member.x, y = member.y, steps = steps }
                end
            end
        end
    end
    crew.anchor = anchor
end

function M.scout(crew)
    local lead = crew.lead ~= nil and crew.members[crew.lead] or nil
    crew.goal  = nil
    if lead == nil or lead.dead == true then
        return
    end
    for oid in pairs(crew.mobs) do
        if crew.stranded == nil or crew.stranded[oid] == nil then
            return
        end
    end
    crew.goal = M.patrol(crew, lead)
end

function M.patrol(crew, lead)
    crew.scouted         = crew.scouted or {}
    local best, age, gap = nil, nil, nil
    for index, post in ipairs(field.posts(crew.field)) do
        local apart = abs(post.x - lead.x) + abs(post.y - lead.y)
        if apart <= 1 then
            crew.scouted[index] = crew.now
        end
        local seen = crew.scouted[index] or 0
        if best == nil or seen < age or (seen == age and apart < gap) then
            best, age, gap = post, seen, apart
        end
    end
    return best
end

function M.raisable(member, order)
    local raise, charge = order ~= nil and order.raise or nil, order ~= nil and order.charge or nil
    if raise == nil or member.away == true or member.parted == true then
        return false
    end
    if member.mp >= raise.mp then
        return true
    end
    return member.dead ~= true and charge ~= nil and (member.mp >= charge.mp or member.dry == false or next(member.stock or {}) ~= nil)
end

function M.recovers(member, order)
    if member.dead ~= true and M.raisable(member, order) then
        return true
    end
    local raise, charge = order ~= nil and order.raise or nil, order ~= nil and order.charge or nil
    if raise == nil or member.away == true or member.parted == true then
        return false
    end
    local left = member.mp - (member.dead == true and raise.mp or 0)
    return left >= raise.mp or (left >= 0 and charge ~= nil and (left >= charge.mp or member.buried ~= nil))
end

function M.boxed(crew, member)
    if (member.held or 0) > crew.now then
        return true
    end
    local map          = crew.field
    local shut, joined = { member }, { [member] = true }
    local index        = 1
    while shut[index] ~= nil do
        local body = shut[index]
        for direction = 1, #field.DX do
            local tx, _, key = field.walk(map, body.x, body.y, direction)
            local occupant   = tx ~= nil and crew.taken[key] or nil
            if tx ~= nil and occupant == nil then
                return false
            end
            if occupant ~= nil and crew.members[occupant.name] == occupant and (occupant.held or 0) <= crew.now and joined[occupant] == nil then
                joined[occupant] = true
                shut[#shut + 1]  = occupant
            end
        end
        index = index + 1
    end
    return true
end

function M.restores(crew, healer, order, heal, lack, span)
    local drink  = order.drink ~= nil and ((healer.stock or {})[order.drink] or 0) > 0 and supplies[order.drink].mp or 0
    local refill = order.charge ~= nil and healer.max_mp * order.charge.chance or drink
    local regen  = healer.max_mp * balance.recovery.mp.rate * crew.beat / balance.recovery.mp.every
    local gain   = refill + regen
    local stock  = healer.mp / math.max(1, span / crew.beat)
    return math.min(M.amount(heal.hp, healer), lack) * math.min(1, (gain + stock) / (gain + heal.mp))
end

function M.menaces(crew, mob, member)
    if field.beside(mob, member) == false then
        return false
    end
    if M.targets(crew, mob, member) then
        return true
    end
    local dealt  = mob.dealt or {}
    local mine   = dealt[member.name] or 0
    local holder = crew.members[M.aggro(crew, mob.oid) or ""]
    if mine <= 0 or holder == nil or state.present(holder) == false or field.beside(mob, holder) then
        return false
    end
    local apart = abs(mob.x - holder.x) + abs(mob.y - holder.y)
    for direction = 1, #field.DX do
        local tx, ty, key = field.walk(crew.field, mob.x, mob.y, direction)
        if tx ~= nil and crew.taken[key] == nil and abs(tx - holder.x) + abs(ty - holder.y) < apart then
            return false
        end
    end
    for name, other in pairs(crew.members) do
        if other ~= member and state.present(other) and field.beside(mob, other) and (dealt[name] or 0) > mine then
            return false
        end
    end
    return true
end

function M.loaded(crew, member, order)
    local plan = crew.blaster == member.name and crew.blast or nil
    for _, blast in ipairs(plan ~= nil and order.blasts or {}) do
        if blast.spell == plan.spell then
            return { spell = blast.spell, damage = M.power(crew, setmetatable({ mp = plan.mana }, { __index = member }), blast.damage) }
        end
    end
    return nil
end

function M.flees(crew, member, order)
    if state.present(member) == false or M.boxed(crew, member) == false then
        return false
    end
    local guard, stun, snare, steady = order.guard, order.stun, order.snare, order.steady
    local now, harm, weakest, awake  = crew.now, 0, math.huge, 0
    local pinned, bound              = false, false
    local till, toll                 = now + crew.beat + crew.margin, 0
    local loaded                     = M.loaded(crew, member, order)
    for _, mob in pairs(crew.mobs) do
        if (mob.still or 0) <= now and M.menaces(crew, mob, member) then
            local blow  = M.bear(crew, member, mob.damage or 0)
            local first = math.max(mob.acted + mob.period, now)
            harm        = harm + blow / mob.period
            toll        = toll + (first <= till and blow * ((till - first) // mob.period + 1) or 0)
            awake       = awake + 1
            pinned      = pinned or (snare ~= nil and M.yields(mob, snare.spell) > 0)
            bound       = bound or (stun ~= nil and M.yields(mob, stun.spell) > 0)
            weakest     = math.min(weakest, mob.hp - (loaded ~= nil and M.harm(crew, mob, loaded.damage, loaded.spell) or 0))
        end
    end
    local function castable(spell)
        return spell ~= nil and member.mp >= spell.mp and (member.ready[spell.spell] or 0) <= now
    end
    if awake == 0 or castable(guard) or (pinned and castable(snare)) or (awake == 1 and bound and castable(stun)) then
        return false
    end
    if member.hp <= toll then
        if castable(steady) and member.hp + M.amount(steady.hp, member) > toll then
            return false
        end
        for _, flow in ipairs(M.relief(crew, member)) do
            if flow.at <= till and member.hp + flow.hp > toll then
                return false
            end
        end
        return true
    end
    if (crew.toiled or 0) <= 0 then
        return false
    end
    local span, relief = math.max(0, weakest) / M.plain(crew), 0
    for _, name in ipairs(crew.menders) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer ~= member and state.present(healer) then
            relief = relief + M.restores(crew, healer, plan, plan.steady, math.huge, span) / crew.beat
        end
    end
    local mend = steady ~= nil and M.restores(crew, member, order, steady, math.huge, span) / crew.beat or 0
    if order.tonic ~= nil and member.max_mp >= order.tonic.mp then
        mend = math.max(mend, M.restores(crew, member, order, order.tonic, math.huge, span) / crew.beat)
    end
    if mend + relief >= harm then
        return false
    end
    return member.hp / (harm - relief) < span
end

local function ahead(one, other)
    for index = 1, #one do
        if one[index] ~= other[index] then
            return one[index] > other[index]
        end
    end
    return false
end

local function meets(crew, raiser, body)
    local from, to = raiser.elsewhere or crew.map, body.elsewhere or crew.map
    return from == to or crew.joined == nil or crew.joined(from, to)
end

local function patient(crew, body)
    return body.patience == nil or crew.now < body.patience
end

local function overdue(crew, body)
    local hands = require("crew.hands")
    if hands.dooms(crew, body, hands.mending(body, crew.orders[body.name]), body.name) > 0 then
        body.able = nil
        return true
    end
    body.able = body.able or crew.now
    return crew.now - body.able > crew.beat * 2
end

local function reviver(crew, raises, body)
    local best, most = nil, nil
    local missing    = {}
    for _, name in ipairs(crew.missing or {}) do
        missing[name] = true
    end
    for other, order in pairs(crew.orders) do
        local raiser = crew.members[other]
        if raiser ~= body and M.recovers(raiser, order) and (raiser.dead ~= true or (raiser.idle ~= true and patient(crew, body))) and meets(crew, raiser, body) then
            local ease = { missing[other] == nil and 1 or 0, raiser.dead ~= true and 1 or 0, raiser.elsewhere == body.elsewhere and 1 or 0, raises[other] == nil and 1 or 0, raiser.mp >= order.raise.mp and 1 or 0, raiser.peril or 0,
                -(abs(raiser.x - body.x) + abs(raiser.y - body.y)) }
            if best == nil or ahead(ease, most) or (ahead(most, ease) == false and other < best) then
                best, most = other, ease
            end
        end
    end
    return best
end

function M.revival(crew)
    local fallen  = {}
    crew.raisable = false
    crew.wiped    = true
    for name, member in pairs(crew.members) do
        crew.wiped    = crew.wiped and member.dead == true
        member.able   = member.dead == true and member.able or nil
        crew.raisable = crew.raisable or M.raisable(member, crew.orders[name]) or M.recovers(member, crew.orders[name])
        if member.dead == true and member.away ~= true and crew.orders[name] ~= nil then
            table.insert(fallen, name)
        end
    end
    table.sort(fallen, function(a, b)
        if (crew.orders[a].raise ~= nil) ~= (crew.orders[b].raise ~= nil) then
            return crew.orders[a].raise ~= nil
        end
        if (a == crew.lead) ~= (b == crew.lead) then
            return a == crew.lead
        end
        return a < b
    end)
    local rising, raises = {}, {}
    for _, name in ipairs(fallen) do
        local body, own = crew.members[name], crew.orders[name].raise
        local rises     = own ~= nil and body.mp >= own.mp and (crew.wiped == false or patient(crew, body))
        if rises and body.idle ~= true then
            rising[name] = name
        else
            local best = reviver(crew, raises, body)
            if best == nil and rises then
                rising[name] = name
            elseif best ~= nil then
                local held, near = crew.members[raises[best] or ""], crew.members[best].elsewhere
                rising[name]     = best
                if held == nil or (held.elsewhere ~= near and body.elsewhere == near) then
                    raises[best] = name
                end
            end
        end
    end
    for _, name in ipairs(fallen) do
        local body = crew.members[name]
        if rising[name] == name and overdue(crew, body) then
            local best = reviver(crew, raises, body)
            if best ~= nil and raises[best] == nil and crew.members[best].dead ~= true then
                raises[best] = name
            end
        end
    end
    crew.rising, crew.raises = rising, raises
end

function M.lost(crew)
    for _, member in pairs(crew.members) do
        if state.present(member) and member.away ~= true and member.corpse ~= nil then
            return true
        end
    end
    return false
end

function M.fetching(crew)
    return crew.onward ~= nil and (crew.graves or {})[crew.onward.target] == true
end

local spawns = nil

function M.helpless(crew, name)
    local member, order = crew.members[name], crew.orders[name]
    if order == nil or member.dead == true or member.dry ~= true or (order.charge ~= nil and member.mp >= (order.charge.mp or 0)) then
        return false
    end
    if member.bare == nil or crew.map == nil then
        return false
    end
    if spawns == nil then
        spawns = {}
        for _, bundle in ipairs(hunting.bundles) do
            for _, floor in ipairs(bundle.floors) do
                spawns[floor.map] = spawns[floor.map] or floor.mobs
            end
        end
    end
    local deadly = {}
    for _, id in ipairs(member.bare) do
        deadly[id] = true
    end
    local floors = { crew.map }
    if crew.onward ~= nil and M.fetching(crew) == false and (crew.gate == true or M.swept(crew)) then
        floors[2] = crew.onward.map
    end
    local exposed = false
    for _, floor in ipairs(floors) do
        for _, entry in ipairs(spawns[floor] or {}) do
            exposed = exposed or deadly[entry.id] == true
        end
    end
    return exposed
end

local function wanted(crew)
    local parted = crew.parted
    local kept   = parted ~= nil and parted.since == crew.entered and parted.why or nil
    local why    = nil
    local count  = 0
    for _ in pairs(crew.members) do
        count = count + 1
    end
    if crew.last == true and next(crew.mobs) == nil and M.swept(crew) then
        why = "lap"
    end
    for name, member in pairs(crew.members) do
        if member.out ~= true and (member.dead == true or member.hp <= 0 or (kept == nil and (member.elsewhere ~= nil or (member.pressed or 0) > 0))) then
            return nil, true
        end
        if member.short == true or (count == 1 and member.stuffed ~= nil and M.hauls(crew, member)) or (member.out ~= true and M.helpless(crew, name)) then
            why = "supply"
        end
        if count == 1 and member.joining == true then
            why = why or "crew"
        end
        if count == 1 and member.study ~= nil then
            why = why or "lesson"
        end
        if member.told ~= nil and member.told.at >= (crew.entered or 0) then
            why = why or member.told.why
        end
    end
    return why or kept
end

local function downed(crew)
    local found = nil
    for name, member in pairs(crew.members) do
        if member.dead == true then
            if member.away == true or member.elsewhere == nil or crew.rising[name] == nil then
                return nil, true
            end
            if found == nil or name == crew.lead or (found ~= crew.lead and name < found) then
                found = name
            end
        end
    end
    return found ~= nil and crew.members[found].elsewhere or nil, false
end

function M.march(crew)
    local settled  = crew.settled
    local closed   = crew.closed
    local mustered = crew.mustered
    crew.closed    = nil
    crew.mustered  = nil
    crew.advance   = false
    crew.entry     = nil
    crew.settled   = nil
    crew.bound     = nil
    crew.urge      = nil
    crew.go        = nil
    for _, member in pairs(crew.members) do
        member.foothold, member.thirsty = nil, nil
    end
    local lead = crew.lead ~= nil and crew.members[crew.lead] or nil
    if lead == nil or (M.bound(crew) == false and M.lost(crew) == false and wanted(crew) ~= nil) then
        return
    end
    local hunted = false
    for _, mob in pairs(crew.mobs) do
        hunted = hunted or M.hunted(crew, mob)
    end
    local lost  = M.lost(crew)
    crew.urge   = (lead.elsewhere ~= nil or hunted == false or M.fetching(crew)) and lost == false and crew.anchor == nil
    local urged = crew.urge
    if crew.self ~= nil and crew.self ~= crew.lead and lead.elsewhere == nil then
        urged = ((crew.heard or {})[crew.lead] or {}).urge == true
    end
    local chief = crew.self == nil or crew.chief == nil or crew.chief == crew.self or crew.members[crew.chief] == nil
    if chief == false and crew.members[crew.chief].elsewhere == nil and crew.ordered ~= true then
        return
    end
    if chief and (urged == false or lost or crew.anchor ~= nil) then
        crew.go = false
        return
    end
    local fallen, stuck = downed(crew)
    if stuck then
        return
    end
    local onward = crew.onward
    local target = fallen or lead.elsewhere
    if target ~= nil and crew.route ~= nil then
        local hop = crew.route(target)
        onward    = hop ~= nil and { map = hop } or nil
    end
    local way = onward ~= nil and field.onto(crew.field, onward.map) or nil
    if way == nil then
        return
    end
    local count = 0
    for _, member in pairs(crew.members) do
        if fallen == nil and member.elsewhere ~= nil and member.elsewhere ~= onward.map then
            return
        end
        count = member.elsewhere == nil and count + 1 or count
    end
    local fill = nil
    for _, name in ipairs(crew.menders) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer.elsewhere == nil and (fill == nil or plan.steady.hp < fill) then
            fill = plan.steady.hp
        end
    end
    local ready = true
    local close = true
    local land  = M.landing(onward.map)
    local blow  = land ~= nil and land.damage * (1000 + (crew.swell or 0)) // 1000 or 0
    local tempo = land ~= nil and land.period or nil
    for name, member in pairs(crew.members) do
        if member.elsewhere == nil then
            local order  = crew.orders[name]
            local steps  = way.near[member.y * crew.field.width + member.x]
            local struck = M.bear(crew, member, blow)
            local alone  = tempo ~= nil and struck * #field.DX * (crew.pace * count // tempo + 1) or 0
            local quell  = alone
            if name == crew.lead and tempo ~= nil then
                local snare = order.snare ~= nil and (member.ready[order.snare.spell] or 0) <= crew.now and M.odds(onward.map, order.snare.spell) or 0
                local stun  = order.stun ~= nil and M.odds(onward.map, order.stun.spell) or 0
                quell       = math.min(snare * (struck * #field.DX * crew.beat / tempo) + (1 - snare) * alone,
                    stun * (struck * #field.DX * (#field.DX + 1) / 2 * crew.beat / tempo) + (1 - stun) * alone)
            end
            local tended   = order.steady ~= nil and name ~= crew.lead
            local foot     = tempo ~= nil and struck * #field.DX * (crew.beat // tempo + 1) or 0
            local least    = math.min(name == crew.lead and alone or foot, name == crew.lead and quell or foot, member.max_hp - (fill or 1))
            local quenched = order.charge == nil or M.parched(member, order.charge, 1) == false or member.dry == true
            if name == crew.lead then
                crew.brace = alone
                crew.entry = least
            elseif tended then
                member.foothold = least
                member.thirsty  = quenched == false
            end
            close = close and steps ~= nil and steps <= 2 * count
            ready = ready and member.hp > least and quenched
        end
    end
    crew.go       = chief or nil
    crew.bound    = onward
    crew.advance  = true
    crew.mustered = mustered or crew.now
    crew.closed   = (close or closed ~= nil) and (closed or crew.now) or nil
    if ready and crew.closed ~= nil then
        crew.settled = settled or crew.now
    end
end

function M.deal(crew, oid, me, damage)
    local mob = crew.mobs[oid]
    if mob ~= nil then
        mob.dealt          = mob.dealt or {}
        mob.dealt[me.name] = (mob.dealt[me.name] or 0) + (M.amount(damage, me, mob))
    end
end

function M.follows(crew, mob, me)
    if mob.aims ~= nil then
        return mob.aims == me.name
    end
    if M.aggro(crew, mob.oid) ~= nil then
        return ((mob.odds or {})[me.name] or 0) > 0
    end
    return danger.comes(mob) and M.nearest(crew, mob, me, abs(mob.x - me.x) + abs(mob.y - me.y))
end

function M.taken(crew, mob, me)
    return M.aggro(crew, mob.oid) ~= nil and M.follows(crew, mob, me) == false
end

function M.rivaled(crew, me)
    for _, other in pairs(crew.members) do
        if other ~= me and state.present(other) then
            return true
        end
    end
    return false
end

function M.lured(crew, mob, me, damage)
    if mob.aims == me.name or M.aggro(crew, mob.oid) == me.name or (M.follows(crew, mob, me) and M.rivaled(crew, me) == false) then
        return false
    end
    local mine = ((mob.dealt or {})[me.name] or 0) + M.power(crew, me, damage, mob)
    for name, amount in pairs(mob.dealt or {}) do
        if name ~= me.name and amount >= mine then
            return false
        end
    end
    return true
end

function M.aggro(crew, oid)
    local top, most = nil, nil
    for name, amount in pairs((crew.mobs[oid] or {}).dealt or {}) do
        if most == nil or amount > most or (amount == most and name < top) then
            top, most = name, amount
        end
    end
    return top
end

function M.poisoning(crew, me, mob, name)
    me.doses          = me.doses or {}
    me.doses[mob.oid] = { spell = name, at = crew.now, ticks = 0 }
    M.casting(crew, me, mob, name)
end

function M.dose(crew, mob, name)
    local spell = magic.spells[name]
    local raw   = math.min((mob.max_hp or mob.hp) * spell.dot // 1, spell.dot_cap or math.huge)
    return math.min(M.harm(crew, mob, raw, name), math.max(0, mob.hp - (spell.dot_floor or 0)))
end

function M.steep(crew, me)
    for oid, dose in pairs(me.doses or {}) do
        local mob = crew.mobs[oid]
        dose.ends = mob ~= nil and (mob.marks or {})[dose.spell] or dose.ends
        if dose.ends ~= nil and mob ~= nil then
            local began = dose.ends - magic.spells[dose.spell].buff_time * 1000
            local whole = magic.spells[dose.spell].buff_time * 1000 // combat.buff_tick
            local ticks = crew.now >= began and math.min(whole, (crew.now - began) // combat.buff_tick + 1) or 0
            if ticks > dose.ticks then
                M.deal(crew, oid, me, (ticks - dose.ticks) * M.dose(crew, mob, dose.spell))
                dose.ticks = ticks
            end
        end
        if crew.now >= (dose.ends or dose.at + 2 * crew.beat) then
            me.doses[oid] = nil
        end
    end
end

local function watched(crew, mob, names)
    local seen = {}
    for _, name in ipairs(names) do
        local member = crew.members[name]
        if field.sees(crew.field, mob.x, mob.y, member.x, member.y) then
            seen[#seen + 1] = name
        end
    end
    return #seen > 0 and seen or names
end

local function settle(crew, mob, top)
    local kept  = mob.kept
    local dealt = mob.dealt or {}
    local name  = kept ~= nil and kept.name or nil
    local held  = crew.members[name or false]
    local lead  = crew.members[top or false]
    if held == nil or state.present(held) == false or field.sees(crew.field, mob.x, mob.y, held.x, held.y) == false then
        held = nil
    end
    if lead == nil or field.sees(crew.field, mob.x, mob.y, lead.x, lead.y) == false then
        top, lead = nil, nil
    end
    local taken = held == nil
    if lead ~= nil and held ~= nil and lead ~= held then
        local rate = field.beside(mob, lead) and combat.switch.melee or combat.switch.ranged
        taken      = dealt[top] > (dealt[name] or 0) * rate
    end
    if name == nil or mob.acted ~= kept.acted then
        if taken then
            name = top
        end
        taken = false
    end
    mob.kept = { name = name, acted = mob.acted, once = taken }
end

function M.aim(crew)
    local members       = crew.members
    local alive, fallen = {}, {}
    for name, member in pairs(members) do
        if state.present(member) then
            alive[#alive + 1] = name
        elseif member.dead == true then
            fallen[#fallen + 1] = name
        end
    end
    for _, mob in pairs(crew.mobs) do
        local shown     = watched(crew, mob, alive)
        local dealt     = mob.dealt
        local top, most = nil, 0
        for _, name in ipairs(dealt ~= nil and fallen or {}) do
            dealt[name] = nil
        end
        if dealt ~= nil then
            for _, name in ipairs(shown) do
                local amount = dealt[name] or 0
                if amount > most or (amount == most and amount > 0 and name < top) then
                    top, most = name, amount
                end
            end
        end
        settle(crew, mob, top)
        local odds, total = nil, 0
        local rivals      = 0
        if top ~= nil then
            odds = {}
            local lead = crew.members[top]
            local held = abs(lead.x - mob.x) + abs(lead.y - mob.y) == 1 and combat.switch.melee or combat.switch.ranged
            for _, name in ipairs(shown) do
                local amount = dealt[name] or 0
                if name == top or (amount > 0 and most <= amount * held) then
                    odds[name] = amount
                    total      = total + amount
                    rivals     = name ~= top and rivals + 1 or rivals
                end
            end
        else
            if danger.comes(mob) then
                odds = {}
                for _, name in ipairs(shown) do
                    local member = members[name]
                    odds[name]   = 1 / math.max(1, abs(member.x - mob.x) + abs(member.y - mob.y))
                    total        = total + odds[name]
                end
                rivals = 1
            else
                top = false
            end
        end
        if rivals > 0 then
            for name, weight in pairs(odds) do
                odds[name] = weight / total
            end
            mob.aims, mob.odds = nil, odds
        else
            mob.aims, mob.odds = top, nil
        end
    end
end

function M.closed(dx, dy, steps, least)
    local wide, tall = abs(dx), abs(dy)
    local left       = math.max(0, math.min(steps, wide + tall - least))
    local even       = math.min(left, abs(wide - tall))
    if wide >= tall then
        wide = wide - even
    else
        tall = tall - even
    end
    left = left - even
    if wide >= tall then
        wide, tall = wide - (left + 1) // 2, tall - left // 2
    else
        wide, tall = wide - left // 2, tall - (left + 1) // 2
    end
    return dx < 0 and -wide or wide, dy < 0 and -tall or tall
end

function M.pledged(crew)
    local owner, plan = nil, nil
    if crew.self ~= nil and crew.blast ~= nil and crew.blaster == crew.self then
        owner, plan = crew.self, crew.blast
    end
    for name, heard in pairs(crew.heard or {}) do
        local member, own = crew.members[name], crew.orders[name]
        if heard.blast ~= nil and member ~= nil and state.present(member) and own ~= nil and
            (plan == nil or heard.blast.since < plan.since or (heard.blast.since == plan.since and name < owner)) then
            for _, blast in ipairs(own.blasts or {}) do
                if blast.spell == heard.blast.spell then
                    owner, plan = name, heard.blast
                end
            end
        end
    end
    return owner ~= crew.self and owner or nil, plan
end

function M.withheld(crew, spell)
    if crew.spared[spell] ~= nil then
        return true
    end
    for name, heard in pairs(crew.heard or {}) do
        if crew.members[name] ~= nil and state.present(crew.members[name]) and (heard.spared or {})[spell] == true then
            return true
        end
    end
    return false
end

function M.rings(reach)
    M.offsets   = M.offsets or {}
    local index = reach.x * 1000 + reach.y
    local found = M.offsets[index]
    if found == nil then
        found = {}
        for dy = -reach.y, reach.y do
            for dx = -reach.x, reach.x do
                if dx ~= 0 or dy ~= 0 then
                    found[#found + 1] = { dx = dx, dy = dy, gap = abs(dx) + abs(dy) }
                end
            end
        end
        table.sort(found, function(a, b)
            if a.gap ~= b.gap then
                return a.gap < b.gap
            end
            if a.dy ~= b.dy then
                return a.dy < b.dy
            end
            return a.dx < b.dx
        end)
        M.offsets[index] = found
    end
    return found
end

function M.forgone(crew, lead, order, site)
    local intake, count, flow = 0, 0, 0
    local guard               = lead.armor or lead.defense or 0
    for _, entry in ipairs(site.mobs or {}) do
        local mob  = hunting.mobs[entry.id]
        local kind = mob ~= nil and (combat.attacks[mob.attack] or combat.attacks.NONE) or combat.attacks.NONE
        count      = count + entry.count
        if kind.hits == true and (mob.damage or 0) > 0 and (mob.speed or 0) > 0 then
            intake = intake + entry.count * M.soak(mob.damage + rain.extra(mob), guard) / mob.speed
        end
        if kind.seeks == true and mob.skills ~= nil then
            flow = flow + entry.count * M.soak(rain.flow(mob) * 1000000, guard) / 1000000
        end
    end
    intake                  = count > 0 and intake / count or 0
    flow                    = count > 0 and flow / count * (site.density or 0) * (2 * combat.sight.x + 1) * (2 * combat.sight.y + 1) or 0
    local fed               = (crew.strikers or 0) > 0 and math.max(0, (crew.pool or 0) - intake * combat.adjacent - flow) / crew.strikers or 0
    local plain, _, _, base = M.firepower(crew, lead, setmetatable({ blasts = {} }, { __index = order }), fed)
    return plain - base
end

function M.raze(crew, mob)
    crew.razed   = crew.razed or {}
    local fallen = crew.razed[crew.map] or {}
    local known  = fallen[mob.oid]
    if known ~= nil and known.at == mob.at then
        return false
    end
    fallen[mob.oid]      = { id = mob.id, at = mob.at }
    crew.razed[crew.map] = fallen
    return true
end

local function losses(crew, crowd)
    local fallen, lost = (crew.razed or {})[crew.map] or {}, 0
    for _, mob in ipairs(crowd) do
        lost = fallen[mob.oid] ~= nil and lost + 1 or lost
    end
    return lost
end

function M.felled(crew, crowd)
    return #crowd > 0 and losses(crew, crowd) == #crowd
end

function M.standing(crew, map)
    local site = map ~= nil and require("crew.yield").site(map) or nil
    if site == nil or (site.density or 0) <= 0 then
        return nil
    end
    local gone, whole, left = {}, 0, 0
    for _, entry in ipairs(site.mobs) do
        gone[entry.id] = 0
        for _, fallen in pairs((crew.razed or {})[map] or {}) do
            if fallen.id == entry.id and crew.now - fallen.at < entry.rezen then
                gone[entry.id] = gone[entry.id] + 1
            end
        end
    end
    local mobs = {}
    for _, entry in ipairs(site.mobs) do
        local count = math.max(0, entry.count - gone[entry.id])
        whole, left = whole + entry.count, left + count
        mobs[#mobs + 1] = { id = entry.id, count = count }
    end
    return { mobs = mobs, density = whole > 0 and site.density * left / whole or 0, count = left }
end

function M.clearing(here, rate)
    local life = 0
    for _, entry in ipairs(here.mobs) do
        life = life + entry.count * ((hunting.mobs[entry.id] or {}).hp or 0)
    end
    return rate > 0 and life / rate or 0
end

local function count(floor)
    local total = 0
    for _, entry in ipairs(floor ~= nil and floor.mobs or {}) do
        total = total + (hunting.mobs[entry.id] ~= nil and entry.count or 0)
    end
    return total
end

local function density(crew, ground)
    local ratios, total, seen = crew.ratios or {}, 0, 0
    for _, floor in ipairs(ground) do
        local ratio = ratios[floor.map]
        total, seen = total + (ratio or 0), ratio ~= nil and seen + 1 or seen
    end
    return (total + 1) / (seen + 1)
end

function M.par(crew, plan, age)
    if crew.onward == nil then
        return 0
    end
    local ground, total = require("crew.yield").ground(crew.map) or {}, 0
    local ratios, usual = crew.ratios or {}, density(crew, ground)
    for _, floor in ipairs(ground) do
        total = total + count(floor) * (ratios[floor.map] or usual)
    end
    local share = total / math.max(1, #ground)
    return combat.landed * share * plan.delay / (plan.delay + age)
end

function M.margin(crew, plan, lead, order, ratio, site, spent)
    local found = M.prospect(crew, plan, lead, order, ratio, M.forgone(crew, lead, order, site), site)
    return found ~= nil and found.total - M.plain(crew) * math.max(0, found.time - (spent or 0)) or 0
end

function M.saves(crew, plan, here, present, lead, order, spent)
    if here == nil or crew.onward == nil then
        return false
    end
    local yield              = require("crew.yield")
    local ground, ratios     = yield.ground(crew.map) or {}, crew.ratios or {}
    local usual, total, seen = density(crew, ground), 0, 0
    local margins            = {}
    for _, floor in ipairs(ground) do
        if floor.map ~= crew.map then
            local ratio     = ratios[floor.map] or usual
            local alike     = margins[ratio] or {}
            local kind      = yield.kind(floor)
            alike[kind]     = alike[kind] or M.margin(crew, plan, lead, order, ratio, floor)
            margins[ratio]  = alike
            total, seen     = total + alike[kind], seen + 1
        end
    end
    local wait = M.clearing(here, M.plain(crew)) * present
    return seen > 0 and M.margin(crew, plan, lead, order, present, here, spent) < total / seen * plan.delay / (plan.delay + wait)
end

function M.besieged(crew, lead)
    local ring = {}
    for oid, mob in pairs(crew.mobs) do
        if field.beside(mob, lead) then
            ring[#ring + 1] = tostring(oid)
        end
    end
    table.sort(ring)
    return string.format("%d ", crew.field.width * lead.y + lead.x) .. table.concat(ring, " ")
end

function M.scaled(crew, damage, body)
    local function whole(hp)
        local sum, one = 0, setmetatable({ hp = hp }, { __index = body })
        for _, mob in pairs(crew.mobs) do
            sum = sum + math.min(M.amount(damage, one, mob), mob.hp)
        end
        return sum
    end
    local base = whole(body.hp)
    return function(hp)
        return base > 0 and whole(hp) / base or 1
    end
end

function M.regains(crew, spare, owner, order)
    local plan, reach              = spare.plan, spare.plan.reach
    local held, value, outside     = 0, 0, 0
    local whole, sure, led         = 0, {}, {}
    local far                      = spare.trail.steps[owner.y * crew.field.width + owner.x]
    for _, mob in pairs(crew.mobs) do
        local steps  = math.max(0, abs(mob.x - owner.x) - reach.x) + math.max(0, abs(mob.y - owner.y) - reach.y)
        local amount = math.min(M.amount(plan.damage, owner, mob), mob.hp)
        whole        = whole + amount
        if steps == 0 then
            held, value = held + 1, value + amount
        else
            outside = outside + 1
            if danger.comes(mob) then
                sure[#sure + 1] = math.max(0, (mob.still or 0) - crew.now) + (steps + 1) * mob.period
            end
        end
    end
    if far == nil or held + outside == 0 then
        return 0
    end
    local each     = held > 0 and value / held or whole / outside
    local _, paces = M.reveals(crew, crew.known, owner, spare.trail.steps)
    for index, walked in ipairs(paces) do
        led[index] = walked * crew.pace
    end
    local found = require("crew.breach").weigh(crew, owner, order, spare.trail, {
        held = held,
        each = each,
        cost = M.plain(crew) + value / plan.delay,
        scale = M.scaled(crew, plan.damage, owner),
        far = far * crew.pace,
        room = outside + crew.known.unseen,
        sure = sure,
        fetched = {},
        led = led
    })
    return math.max(found.worth, found.stay)
end

function M.resumes(crew, spare, owner, sighted)
    local site, order = M.standing(crew, crew.map), crew.orders[spare.by]
    if order == nil or site == nil or state.present(owner) == false then
        return false
    end
    local mark = M.besieged(crew, owner) .. " " .. sighted
    if spare.mark == mark then
        return false
    end
    spare.mark = mark
    return M.regains(crew, spare, owner, order) > spare.worth and M.saves(crew, spare.plan, site, M.present(crew.known, site), owner, order) == false
end

function M.prospect(crew, plan, lead, order, ratio, harm, site)
    if site == nil or (site.density or 0) <= 0 then
        return nil
    end
    local seek, still, life, slow = 0, 0, 0, combat.walk
    for _, entry in ipairs(site.mobs) do
        local mob = hunting.mobs[entry.id]
        if mob ~= nil and (mob.hp or 0) > 0 then
            life = life + entry.count * mob.hp
            if (combat.attacks[mob.attack] or combat.attacks.NONE).seeks == true then
                seek = seek + entry.count
                slow = math.max(slow, mob.speed or 0)
            else
                still = still + entry.count
            end
        end
    end
    local whole = seek + still
    if whole == 0 then
        return nil
    end
    life          = life / whole
    local area    = whole / site.density
    local strip   = combat.sight.x + combat.sight.y + 1
    local screen  = (2 * combat.sight.x + 1) * (2 * combat.sight.y + 1)
    local seekers = site.density * ratio * seek / whole
    local others  = site.density * ratio * still / whole
    local lures   = order.draw ~= nil and slow / crew.beat or 0
    local body    = setmetatable({ x = 0, y = 0, hp = lead.max_hp, mp = lead.max_mp }, { __index = lead })
    local spot    = { x = 0, y = 0 }
    local function dealt(count)
        local total, gap = 0, 0
        for index, offset in ipairs(M.rings(plan.reach)) do
            if index > count then
                break
            end
            spot.x, spot.y = offset.dx, offset.dy
            total          = total + math.min(M.amount(plan.damage, body, spot), life)
            gap            = offset.gap
        end
        return total, gap
    end
    local best = nil
    for step = 0, math.ceil(math.max(0, area - screen) / strip) do
        local seen       = math.min(area, screen + step * strip)
        local count      = math.floor(math.min(whole * ratio, seekers * seen + math.min(others * seen, step * lures)))
        local total, gap = dealt(count)
        local walk       = step * crew.pace
        local worth      = (total - harm * walk) / (walk + gap * slow + plan.delay)
        if best == nil or worth > best.worth then
            best = { worth = worth, goal = step > 0 and count or 0, aim = count, still = best ~= nil and best.still or worth, slow = slow, total = total, time = walk + gap * slow, life = life, keen = seek / whole }
        end
    end
    return best
end

function M.footing(crew, kept, lead)
    local near = kept.near
    if near == nil or near.map ~= crew.field or near.x ~= lead.x or near.y ~= lead.y then
        near      = { map = crew.field, x = lead.x, y = lead.y, steps = field.flow(crew.field, lead.x, lead.y) }
        kept.near = near
    end
    return near.steps
end

function M.approaches(crew, kept, mob, lead, reach)
    local seen = false
    for _, member in pairs(crew.members) do
        seen = seen or
            (state.present(member) and field.sees(crew.field, mob.x, mob.y, member.x, member.y))
    end
    if seen == false then
        return false
    end
    return M.footing(crew, kept, lead)[mob.y * crew.field.width + mob.x] ~= nil
end

function M.towed(crew, mob, lead)
    if danger.comes(mob) == false then
        return false
    end
    local x0, x1, y0, y1 = field.screen(crew.field, mob.x, mob.y)
    for _, member in pairs(crew.members) do
        if member.name ~= lead.name and state.present(member) and member.x >= x0 and member.x <= x1 and member.y >= y0 and member.y <= y1 and M.boxed(crew, member) == false then
            return true
        end
    end
    return false
end

function M.closing(crew, kept, mob, lead)
    local steps = M.footing(crew, kept, lead)[mob.y * crew.field.width + mob.x]
    if steps == nil then
        return nil
    end
    local since = math.max(crew.now, mob.still or 0)
    kept.dues   = kept.dues or {}
    local due   = kept.dues[mob.oid]
    if due == nil or due.near ~= kept.near then
        due                = { near = kept.near, from = steps, at = since, seen = since, steps = steps, by = since + steps * mob.period }
        kept.dues[mob.oid] = due
    elseif steps < due.steps then
        due.seen, due.steps, due.by = since, steps, since + steps * mob.period
    end
    return { mob = mob, steps = steps, since = since, by = due.by, pace = math.max(mob.period, since - due.seen, (since - due.at + mob.period) / (due.from - due.steps + 1)) }
end

function M.awaited(crew, kept, mob, lead, reach)
    local dx, dy = abs(mob.x - lead.x), abs(mob.y - lead.y)
    if (dx <= reach.x and dy <= reach.y) or M.approaches(crew, kept, mob, lead, reach) == false then
        return nil
    end
    local entry = M.closing(crew, kept, mob, lead)
    local short = entry.steps - dx - dy + math.max(0, dx - reach.x) + math.max(0, dy - reach.y)
    entry.after = entry.since + short * entry.pace - crew.now
    return entry.by + mob.period > crew.now and entry or nil
end

function M.trails(crew, kept, lead, reach)
    local now, times, late = crew.now, {}, 0
    local tows             = {}
    kept.seen              = kept.seen or {}
    for oid in pairs(kept.first) do
        local mob, seen = crew.mobs[oid], kept.seen[oid]
        if mob ~= nil then
            local gap = abs(mob.x - lead.x) + abs(mob.y - lead.y)
            if seen == nil then
                seen           = { gap = gap, at = now }
                kept.seen[oid] = seen
            else
                seen.gap = seen.gap + gap - abs(mob.x - seen.from.x) - abs(mob.y - seen.from.y)
                if gap < seen.gap or (mob.still or 0) > now then
                    seen.gap, seen.at = math.min(seen.gap, gap), now
                end
            end
            seen.x, seen.y, seen.period = mob.x, mob.y, mob.period
            seen.last, seen.still       = now, mob.still or 0
            seen.from                   = { x = lead.x, y = lead.y }
            seen.tow                    = M.tow(crew, mob, lead)
            seen.at                     = (kept.tasks or {})[seen.tow] ~= nil and now or seen.at
        end
        local follows = kept.bound[oid] == true or (mob ~= nil and danger.comes(mob))
        local mate    = seen ~= nil and crew.members[seen.tow] or nil
        local stuck   = mate ~= nil and M.boxed(crew, mate)
        if seen ~= nil and follows and stuck == false and (mob ~= nil or (crew.lost or {})[oid] ~= nil) then
            local steps = math.max(0, abs(seen.x - lead.x) - reach.x) + math.max(0, abs(seen.y - lead.y) - reach.y)
            if steps > 0 then
                local due = math.max(seen.at, seen.still) + (steps + 1) * seen.period
                if due > now and seen.tow ~= nil then
                    tows[seen.tow] = tows[seen.tow] or {}
                    table.insert(tows[seen.tow], due - now)
                elseif due > now then
                    times[#times + 1] = due - now
                else
                    late = late + 1
                end
            end
        end
    end
    return times, late, tows
end

function M.reckon(times, need, each, cost)
    table.sort(times)
    local best = 0
    for count, after in ipairs(times) do
        best = count >= need and math.max(best, count * each - cost * after) or best
    end
    return best
end

function M.stays(times, held)
    local all = { table.unpack(times) }
    for _ = 1, held do
        all[#all + 1] = 0
    end
    return all
end

function M.goes(crew, kept, lead, tows, dues, walk, need, each, cost)
    local width, best, last = crew.field.width, 0, nil
    local bound             = {}
    for oid in pairs(kept.bound) do
        local mob = crew.mobs[oid]
        if mob ~= nil and M.tow(crew, mob, lead) == nil then
            bound[#bound + 1] = mob
        end
    end
    for index, due in ipairs(dues) do
        local steps = math.ceil(walk.paces[index] or index / walk.gain)
        if steps ~= last then
            last          = steps
            local spot    = walk.route[math.min(#walk.route, steps + 1)]
            local x, y    = spot % width, spot // width
            local arrives = {}
            for _, mob in ipairs(bound) do
                local over            = math.max(0, abs(mob.x - x) - kept.reach.x) + math.max(0, abs(mob.y - y) - kept.reach.y)
                arrives[#arrives + 1] = over > 0 and math.max(due, math.max(mob.acted + mob.period, mob.still or 0) - crew.now + (over - 1) * mob.period) or due
            end
            for other, after in ipairs(dues) do
                arrives[#arrives + 1] = other <= index and due or (walk.paces[other] or other / walk.gain) <= steps and due or nil
            end
            for _, towed in pairs(tows) do
                for _, after in ipairs(towed) do
                    arrives[#arrives + 1] = math.max(due, after)
                end
            end
            best = math.max(best, M.reckon(arrives, need, each, cost))
        end
    end
    return best
end

function M.tow(crew, mob, lead)
    for name, member in pairs(crew.members) do
        if name ~= lead.name and state.present(member) and M.follows(crew, mob, member) then
            return name
        end
    end
    return nil
end

function M.surplus(times, short, each, cost)
    table.sort(times)
    local best, last = 0, 0
    for count, after in ipairs(times) do
        local gain = (count - short) * each - cost * after
        if gain > best then
            best, last = gain, after
        end
    end
    return best, last
end

function M.pays(times, held, peak, need, each, cost)
    table.sort(times)
    local base = peak >= need and peak * each or 0
    for count, after in ipairs(times) do
        if held + count >= need and (held + count) * each - cost * after > base then
            return true
        end
    end
    return false
end

function M.rise(crew, member, harm)
    local rise = -harm * (1 + combat.critical.chance * (combat.critical.factor - 1)) - (member.storm ~= nil and member.storm.flow or 0)
    for _, flow in ipairs(M.relief(crew, member)) do
        rise = rise + flow.hp / flow.every
    end
    return rise
end

function M.bides(crew, plan, member, harm)
    local rise = M.rise(crew, member, harm)
    return rise < 0 and math.max(0, member.hp - M.amount(plan.cost, member)) / -rise or math.huge
end

function M.waiting(crew, plan, lead, order, harm, held, awaited, loss, mana)
    local now   = crew.now
    local rise  = M.rise(crew, lead, harm)
    local lasts = M.bides(crew, plan, lead, harm)
    local rings = M.rings(plan.reach)
    local body  = setmetatable({ x = 0, y = 0, hp = lead.hp, mp = mana }, { __index = lead })
    local spot  = { x = 0, y = 0 }
    local best  = nil
    table.sort(awaited, function(a, b)
        if a.after ~= b.after then
            return a.after < b.after
        end
        return a.mob.oid < b.mob.oid
    end)
    for last, entry in ipairs(awaited) do
        local after = entry.after
        if after > lasts then
            break
        end
        if awaited[last + 1] == nil or awaited[last + 1].after > after then
            body.hp     = math.max(1, math.min(lead.max_hp, lead.hp + rise * after))
            local total = 0
            for _, mob in ipairs(held) do
                spot.x, spot.y = mob.x - lead.x, mob.y - lead.y
                total          = total + math.min(M.amount(plan.damage, body, spot), mob.hp)
            end
            for index = 1, last do
                local mob      = awaited[index].mob
                local dx, dy   = mob.x - lead.x, mob.y - lead.y
                local walked   = math.max(0, now + after - awaited[index].since) // awaited[index].pace
                local ring     = rings[#held + index]
                local left     = math.max(ring ~= nil and ring.gap or 0, awaited[index].steps - walked)
                local scale    = math.min(1, left / (abs(dx) + abs(dy)))
                spot.x, spot.y = math.max(-plan.reach.x, math.min(plan.reach.x, dx * scale)), math.max(-plan.reach.y, math.min(plan.reach.y, dy * scale))
                total          = total + math.min(M.amount(plan.damage, body, spot), mob.hp)
            end
            local worth = total - (loss + total / plan.delay) * after
            if best == nil or worth > best.worth then
                best = { worth = worth, total = total, after = after, count = last }
            end
        end
    end
    return best
end

function M.aide(crew, body)
    local best, soon = nil, nil
    for _, name in ipairs(crew.roster) do
        local healer, aura = crew.members[name], crew.orders[name].aura
        local lit          = aura ~= nil and (healer.buffs[aura.spell] or 0) > crew.now
        local wait         = (aura == nil or lit) and 0 or math.max(0, (healer.ready[aura.spell] or 0) - crew.now)
        if aura ~= nil and state.present(healer) and (lit or healer.mp >= aura.mp) and (soon == nil or wait < soon) then
            local steps = (body == nil or (abs(healer.x - body.x) <= aura.reach.x and abs(healer.y - body.y) <= aura.reach.y)) and 0 or nil
            for key, walked in pairs(steps == nil and field.flow(crew.field, healer.x, healer.y, nil, nil, crew.taken) or {}) do
                local x, y = key % crew.field.width, key // crew.field.width
                if abs(x - body.x) <= aura.reach.x and abs(y - body.y) <= aura.reach.y and (steps == nil or walked < steps) then
                    steps = walked
                end
            end
            local after = steps ~= nil and math.max(steps * crew.pace, wait) or nil
            if after ~= nil and (soon == nil or after < soon) then
                best, soon = name, after
            end
        end
    end
    return best, soon
end

function M.boost(crew, order, blast, lead, aide, after)
    local aura  = blast.physical == true and aide.name ~= nil and aide.after <= after and crew.orders[aide.name].aura or nil
    local swell = aura ~= nil and (lead.buffs[aura.worn] or 0) <= crew.now + after and aura.skill or 0
    local surge = order.surge
    local rises = surge ~= nil and (lead.buffs[surge.spell] or 0) <= crew.now and surge.rate or 0
    return M.empowered(lead, crew.now + after) + (swell + rises) / 1000
end

function M.primed(crew, plan, lead, order, rest)
    local aide = { after = math.huge }
    if plan.physical == true then
        local name, soon = M.aide(crew, lead)
        aide             = { name = name, after = (soon or math.huge) + crew.beat }
    end
    local boost      = M.boost(crew, order, plan, lead, aide, math.max(rest or 0, crew.horizon * crew.pace))
    local sum, count = 0, 0
    for _, mob in pairs(crew.mobs) do
        sum, count = sum + M.harm(crew, mob, 1000, plan.spell) / 1000, count + 1
    end
    local usual = count > 0 and sum / count or 1
    return setmetatable({
        raw    = plan,
        damage = function(body, mob)
            local rate = mob ~= nil and mob.oid ~= nil and M.harm(crew, mob, 1000, plan.spell) / 1000 or usual
            return M.amount(plan.damage, body, mob) * boost * rate
        end,
    }, { __index = plan })
end

function M.dented(crew, plan, lead, order, harm, packed, kept)
    local mended = lead.hp + M.rise(crew, lead, harm) * kept.rest
    local whole  = setmetatable({ hp = math.max(0, math.min(lead.max_hp, mended)), mp = kept.mana }, { __index = lead })
    local struck = setmetatable({ hp = math.max(0, math.min(lead.max_hp, mended - order.blow)), mp = kept.mana }, { __index = lead })
    local dent   = 0
    for _, mob in ipairs(packed) do
        dent = dent + math.min(M.amount(plan.damage, whole, mob), mob.hp) - math.min(M.amount(plan.damage, struck, mob), mob.hp)
    end
    return dent
end

function M.room(map, x, y)
    local open = 0
    for direction = 1, 4 do
        open = open + (field.walk(map, x, y, direction) ~= nil and 1 or 0)
    end
    return open / 4
end

function M.roomy(map)
    if map.roomy == nil then
        map.roomy = {}
        for key = 0, map.width * map.height - 1 do
            if M.room(map, key % map.width, key // map.width) == 1 then
                map.roomy[#map.roomy + 1] = key
            end
        end
    end
    return map.roomy
end

function M.leaves(crew, kept, lead)
    local map, width = crew.field, crew.field.width
    if M.room(map, lead.x, lead.y) == 1 then
        kept.leaves = nil
        return 0
    end
    local shut = {}
    for key in pairs(crew.taken) do
        shut[key] = true
    end
    local after = math.huge
    for key, steps in pairs(field.flow(map, lead.x, lead.y, crew.horizon, nil, shut)) do
        after = M.room(map, key % width, key // width) == 1 and math.min(after, steps * crew.pace) or after
    end
    kept.leaves = after < math.huge and (kept.leaves or crew.now + after) or nil
    return after + math.max(0, crew.now - (kept.leaves or crew.now))
end

function M.gathers(crew, kept, plan, lead, order, harm, packed, awaited, loss)
    local crowd, beat = {}, math.huge
    for _, mob in ipairs(packed) do
        local entry = M.closing(crew, kept, mob, lead)
        if entry ~= nil then
            entry.pace        = (kept.bound[mob.oid] == true or danger.comes(mob)) and entry.pace or math.huge
            crowd[#crowd + 1] = entry
        end
    end
    for _, entry in ipairs(awaited) do
        crowd[#crowd + 1] = entry
    end
    local own = {}
    for _, entry in ipairs(crowd) do
        own[entry.mob.y * crew.field.width + entry.mob.x] = true
        entry.rate = M.harm(crew, entry.mob, 1000, plan.spell) / 1000
        beat       = entry.pace < math.huge and math.min(beat, entry.mob.period) or beat
    end
    local aide = { after = math.huge }
    if plan.physical == true then
        local name, soon = M.aide(crew, lead)
        aide             = { name = name, after = (soon or math.huge) + crew.beat }
    end
    local swells  = aide.after < math.huge and M.boost(crew, order, plan, lead, aide, aide.after) > M.boost(crew, order, plan, lead, aide, 0)
    local moments = { 0, swells and aide.after or nil }
    for step = 1, beat < math.huge and plan.reach.x + plan.reach.y or 0 do
        moments[#moments + 1] = step * beat
    end
    local steps                = M.footing(crew, kept, lead)
    local slots, width, height = {}, crew.field.width, crew.field.height
    local room, roomy          = M.room(crew.field, lead.x, lead.y), M.leaves(crew, kept, lead)
    for y = math.max(0, lead.y - plan.reach.y), math.min(height - 1, lead.y + plan.reach.y) do
        for x = math.max(0, lead.x - plan.reach.x), math.min(width - 1, lead.x + plan.reach.x) do
            local key = y * width + x
            if (x ~= lead.x or y ~= lead.y) and steps[key] ~= nil and (crew.taken[key] == nil or own[key]) then
                slots[#slots + 1] = steps[key]
            end
        end
    end
    table.sort(slots)
    moments[#moments + 1] = roomy > 0 and roomy < math.huge and roomy or nil
    local rise = M.rise(crew, lead, harm)
    local body = setmetatable({ x = 0, y = 0, hp = lead.hp, mp = kept.mana }, { __index = lead })
    local spot = { x = 0, y = 0 }
    local base = nil
    for _, after in ipairs(moments) do
        local boost = M.boost(crew, order, plan, lead, aide, after)
        body.hp     = math.max(1, math.min(lead.max_hp, lead.hp + rise * after))
        for _, entry in ipairs(crowd) do
            entry.left = math.max(1, entry.steps - math.max(0, crew.now + after - entry.since) // entry.pace)
        end
        table.sort(crowd, function(a, b)
            if a.left ~= b.left then
                return a.left < b.left
            end
            return a.mob.oid < b.mob.oid
        end)
        local total = 0
        for index, entry in ipairs(crowd) do
            local dx, dy   = entry.mob.x - lead.x, entry.mob.y - lead.y
            local left     = after > 0 and math.max(entry.left, slots[index] or entry.steps) or entry.steps
            local scale    = math.min(1, left / (abs(dx) + abs(dy)))
            spot.x, spot.y = dx * scale, dy * scale
            if abs(spot.x) <= plan.reach.x and abs(spot.y) <= plan.reach.y then
                total = total + math.min(M.amount(plan.damage, body, spot) * boost * entry.rate, entry.mob.hp)
            end
        end
        total = total * (after >= roomy and 1 or room)
        if base == nil then
            base = total
        elseif total - (loss + total / plan.delay) * after > base then
            return true
        end
    end
    return false
end

function M.survey(crew)
    crew.ratios = crew.ratios or {}
    local map   = crew.field
    local since = crew.entered or 0
    local known = crew.known
    if known == nil or known.map ~= crew.map or known.since ~= since then
        local site = M.standing(crew, crew.map)
        known      = {
            map = crew.map,
            since = since,
            density = site ~= nil and site.density or 0,
            whole = site ~= nil and site.count or 0,
            prior = crew.ratios[crew.map] or 1,
            shown = {},
            count = 0,
            stands = {},
            met = {},
            total = 0
        }
        crew.known = known
    end
    for name, member in pairs(crew.members) do
        local key = member.y * map.width + member.x
        if state.present(member) and known.stands[name] ~= key then
            known.stands[name] = key
            known.count        = known.count + M.reveal(map, known.shown, known.shown, member.x, member.y, crew.now)
        end
    end
    for oid, mob in pairs(crew.mobs) do
        if known.met[oid] == nil then
            local shown     = known.shown[mob.y * map.width + mob.x]
            known.met[oid]  = true
            known.total     = (shown == nil or crew.now - shown <= crew.beat) and known.total + 1 or known.total
        end
    end
    local fallen, alive = (crew.razed or {})[crew.map] or {}, 0
    for oid in pairs(known.met) do
        alive = fallen[oid] == nil and alive + 1 or alive
    end
    known.alive  = alive
    known.share  = math.min(1, (known.total + known.prior) / (known.density * known.count + 1))
    known.unseen = math.min(math.max(0, known.whole - alive), known.share * known.density * math.max(0, map.width * map.height - known.count))
    if crew.map ~= nil then
        crew.ratios[crew.map] = known.share
    end
    return known
end

function M.reveal(map, shown, noted, x, y, at)
    local x0, x1, y0, y1 = field.screen(map, x, y)
    local count          = 0
    for ty = y0, y1 do
        for key = ty * map.width + x0, ty * map.width + x1 do
            if shown[key] == nil and noted[key] == nil then
                noted[key], count = at or true, count + 1
            end
        end
    end
    return count
end

function M.reveals(crew, known, lead, steps)
    local map, x, y  = crew.field, lead.x, lead.y
    local noted, sum = {}, 0
    local bared      = {}
    local paces      = {}
    local walked     = 0
    local route      = { y * map.width + x }
    local gap        = steps[y * map.width + x]
    while gap ~= nil and gap > 0 do
        local nx, ny, least = nil, nil, gap
        for direction = 1, 4 do
            local tx, ty, key = field.walk(map, x, y, direction)
            if tx ~= nil and (steps[key] or math.huge) < least then
                nx, ny, least = tx, ty, steps[key]
            end
        end
        if nx == nil then
            break
        end
        x, y, gap         = nx, ny, least
        walked            = walked + 1
        route[walked + 1] = y * map.width + x
        bared[walked]     = M.reveal(map, known.shown, noted, x, y, walked)
        sum               = sum + bared[walked]
        while #paces + 1 <= known.share * known.density * sum do
            paces[#paces + 1] = walked
        end
    end
    return known.share * known.density * sum, paces, { route = route, noted = noted, bared = bared }
end

function M.present(known, site)
    if (site.count or 0) <= 0 then
        return 0
    end
    return math.min(1, (known.alive + known.unseen) / site.count)
end

function M.blast(crew)
    local now                      = crew.now
    local known                    = M.survey(crew)
    local pledge, told             = M.pledged(crew)
    local plan, owner, lead, order = nil, nil, nil, nil
    crew.saving                    = nil
    crew.tasks                     = nil
    local swell                    = false
    crew.aural                     = false
    for _, name in ipairs(crew.roster) do
        local healer = crew.members[name]
        crew.aural   = crew.aural or crew.orders[name].aura ~= nil
        swell        = swell or (crew.orders[name].aura ~= nil and state.present(healer))
    end
    local names = {}
    for name, own in pairs(crew.orders) do
        if own.blasts ~= nil and crew.members[name] ~= nil then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    local locked = false
    local sighted = 0
    for _ in pairs(crew.mobs) do
        sighted = sighted + 1
    end
    crew.spared = crew.spared or {}
    for spell, spare in pairs(crew.spared) do
        local owner = spare.by ~= nil and crew.members[spare.by] or nil
        local around = 0
        for _, mob in pairs(owner ~= nil and crew.mobs or {}) do
            around = abs(mob.x - owner.x) <= spare.reach.x and abs(mob.y - owner.y) <= spare.reach.y and around + 1 or around
        end
        if spare.map ~= crew.map or (spare.by == nil and sighted > spare.count) or (spare.by ~= nil and (owner == nil or around >= spare.need or M.felled(crew, spare.crowd) or (spare.trail ~= nil and M.resumes(crew, spare, owner, sighted)))) then
            crew.spared[spell] = nil
        end
    end
    for _, name in ipairs(names) do
        local member, own = crew.members[name], crew.orders[name]
        local surge       = own.surge or { mp = 0 }
        local rested      = surge.spell == nil or (member.ready[surge.spell] or 0) <= now
        local raised      = surge.spell ~= nil and (member.buffs[surge.spell] or 0) > now
        for _, blast in ipairs(own.blasts) do
            local wait = (member.ready[blast.spell] or 0) - now
            if state.present(member) and (name == pledge or blast.physical ~= true or swell or crew.aural == false) then
                crew.saving = blast.physical == true and (crew.saving == nil or wait < crew.saving) and wait or crew.saving
                local begun = crew.blast ~= nil and crew.blaster == name and crew.blast.spell == blast.spell
                if begun then
                    crew.blast.spent = rested == false and (crew.blast.spent or now) or nil
                end
                local primed  = rested or (begun and (raised or now - crew.blast.spent <= 2 * crew.beat))
                local salve   = own.steady
                local backing = own.cure + (salve ~= nil and (member.mp >= salve.mp or (begun and M.refills(crew, member, own))) and salve.hp / crew.beat or 0)
                local aided   = blast.physical ~= true or crew.aural == false or crew.aura ~= nil or crew.auror ~= nil
                local fueled  = begun or member.mp >= blast.mp + surge.mp
                local backed  = (own.bereft ~= true or salve ~= nil) and backing > 0
                local calm    = crew.advance ~= true and crew.leaving == nil and next(crew.rising) == nil
                local spared  = begun == false and M.withheld(crew, blast.spell)
                if pledge ~= nil then
                    if name == pledge and blast.spell == told.spell then
                        plan, owner, lead, order = blast, name, member, own
                    end
                elseif wait <= 0 and primed and aided and fueled and backed and calm and spared == false and (plan == nil or (locked == false and (begun or blast.delay < plan.delay))) then
                    plan, owner, lead, order = blast, name, member, own
                    locked                   = begun
                end
            end
        end
    end
    if pledge == nil and crew.self ~= nil and owner ~= crew.self then
        plan = nil
    end
    local kept = crew.blast
    if plan ~= nil and (kept == nil or kept.spell ~= plan.spell or crew.blaster ~= owner or (pledge ~= nil and kept.since ~= told.since)) then
        kept = {
            spell = plan.spell,
            mp = plan.mp,
            reach = plan.reach,
            since = pledge ~= nil and told.since or now,
            physical = plan.physical,
            drain = plan.drain,
            steps = 0,
            harm = crew.harm or 0,
            x = lead.x,
            y = lead.y
        }
    end
    if plan == nil then
        if crew.blast ~= nil then
            pcall(function() log("debug", string.format("[crew:blast] self=%s bot=%s spell=%s end=noplan", tostring(crew.self), tostring(crew.blaster), crew.blast.spell)) end)
        end
        crew.blast, crew.blaster, crew.firing = nil, nil, false
        return
    end
    crew.blaster = owner
    plan         = M.primed(crew, plan, lead, order, kept.rest)
    kept.damage  = plan.damage
    kept.first   = kept.first or {}
    kept.bound   = kept.bound or {}
    if kept.x ~= lead.x or kept.y ~= lead.y then
        kept.steps, kept.x, kept.y = kept.steps + 1, lead.x, lead.y
    end
    local held, met = 0, 0
    local stride    = crew.pace
    local coming    = 0
    local packed    = {}
    local awaited   = {}
    local width     = crew.field.width
    kept.mana       = plan.drain == true and M.refills(crew, lead, order) and lead.max_mp or lead.mp
    local body      = setmetatable({ x = lead.x, y = lead.y, mp = kept.mana }, { __index = lead })
    local top       = setmetatable({ x = lead.x, y = lead.y, hp = lead.max_hp, mp = kept.mana }, { __index = lead })
    local lost      = 0
    local value     = 0
    local harm      = 0
    local stray     = nil
    local strays    = 0
    local outside   = 0
    for oid, mob in pairs(crew.mobs) do
        local dx, dy = mob.x - lead.x, mob.y - lead.y
        local first  = kept.first[oid]
        if first == nil then
            first           = { x = mob.x, y = mob.y, at = now }
            kept.first[oid] = first
        end
        local chases = mob.aims == nil and danger.comes(mob) and M.nearest(crew, mob, lead, abs(dx) + abs(dy))
        if chases or M.aggro(crew, oid) == owner or abs(dx) + abs(dy) == 1 or abs(dx) + abs(dy) < abs(first.x - lead.x) + abs(first.y - lead.y) then
            kept.bound[oid] = true
        end
        local comes  = (kept.bound[oid] == true or now - first.at < mob.period) and (mob.still or 0) <= now
        local holds  = abs(dx) <= plan.reach.x and abs(dy) <= plan.reach.y
        local loose  = kept.bound[oid] ~= true and M.taken(crew, mob, lead) == false and (holds or M.towed(crew, mob, lead) == false)
        local sought = oid == (kept.trail or {}).oid
        if loose and (sought or holds == false) and (stray == nil or (stray.oid ~= (kept.trail or {}).oid and (sought or abs(dx) + abs(dy) < abs(stray.x - lead.x) + abs(stray.y - lead.y)))) then
            stray = mob
        end
        strays  = loose and holds == false and strays + 1 or strays
        outside = holds and outside or outside + 1
        coming = comes and coming + 1 or coming
        if holds then
            packed[#packed + 1] = mob
        elseif comes or (danger.comes(mob) and (mob.still or 0) <= now) then
            awaited[#awaited + 1] = M.awaited(crew, kept, mob, lead, plan.reach)
        end
        stride = (kept.bound[oid] == true or comes or holds) and math.max(stride, mob.period) or stride
        harm   = abs(dx) + abs(dy) == 1 and harm + M.bear(crew, lead, (mob.damage or 0) * (1000 + crew.swell) // 1000) / mob.period or harm
        if abs(dx) <= plan.reach.x and abs(dy) <= plan.reach.y then
            held  = held + 1
            value = value + math.min(M.amount(plan.damage, body, mob), mob.hp)
            lost  = lost + math.min(M.amount(plan.damage, top, mob), mob.hp) - math.min(M.amount(plan.damage, body, mob), mob.hp)
        end
    end
    kept.fire = held > 0 and kept.fire or nil
    local behind = 0
    for oid in pairs(kept.first) do
        met    = met + 1
        behind = crew.mobs[oid] == nil and kept.bound[oid] == true and (crew.lost or {})[oid] ~= nil and behind + 1 or behind
    end
    coming          = coming + behind
    crew.scouted    = crew.scouted or {}
    local goal, gap = nil, nil
    local site      = M.standing(crew, crew.map) or { mobs = {}, density = 0, count = 0 }
    local present   = M.present(known, site)
    for index, post in ipairs(field.posts(crew.field)) do
        local apart = abs(post.x - lead.x) + abs(post.y - lead.y)
        if apart <= 1 then
            crew.scouted[index] = now
        end
        local fresh = crew.scouted[index] == nil or crew.scouted[index] < (crew.entered or 0)
        fresh       = fresh and known.share * known.density * M.reveal(crew.field, known.shown, {}, post.x, post.y) >= 1
        if fresh and (goal == nil or (goal ~= kept.post and (post == kept.post or apart < gap))) then
            goal, gap = post, apart
        end
    end
    local way = crew.onward ~= nil and field.onto(crew.field, crew.onward.map) or nil
    kept.way  = way
    if way ~= nil and (way.steps[lead.y * width + lead.x] or 0) <= 1 then
        crew.neared = now
    end
    way         = way ~= nil and (crew.neared == nil or crew.neared < (crew.entered or 0)) and way or nil
    if way ~= nil and way.airy == nil then
        local doors = {}
        for key, steps in pairs(way.steps) do
            if steps <= 1 then
                doors[#doors + 1] = key
            end
        end
        way.airy = { goals = doors, steps = field.airy(crew.field, doors) }
    end
    way         = way ~= nil and M.reveals(crew, known, lead, way.airy.steps) >= 1 and way or nil
    local trail = kept.trail
    if stray ~= nil and (trail == nil or trail.oid ~= stray.oid or trail.x ~= stray.x or trail.y ~= stray.y) then
        local spot = { stray.y * width + stray.x }
        trail      = { oid = stray.oid, x = stray.x, y = stray.y, goals = spot, steps = field.airy(crew.field, spot) }
        stray      = trail.steps[lead.y * width + lead.x] ~= nil and stray or nil
    end
    if stray ~= nil then
        kept.post, kept.trail = nil, trail
    elseif way ~= nil then
        kept.post, kept.trail = nil, way.airy
    elseif goal ~= nil and kept.post ~= goal then
        local spot            = { goal.y * width + goal.x }
        kept.post, kept.trail = goal, { goals = spot, steps = field.airy(crew.field, spot) }
    end
    kept.pace = M.pace(crew)
    if kept.floor == nil or (kept.share ~= known.share and pledge == nil and kept.fire ~= true) then
        local forgone = M.forgone(crew, lead, order, site)
        local found   = M.prospect(crew, plan, lead, order, present, forgone, site) or { goal = 0, unknown = true }
        kept.floor    = (kept.floor == nil or found.goal > kept.floor.goal) and found or kept.floor
    end
    if kept.share ~= known.share and pledge == nil and kept.fire ~= true then
        kept.share = known.share
        if M.saves(crew, plan, site, present, lead, order, now - kept.since) then
            pcall(function()
                log("debug", string.format("[crew:blast] self=%s bot=%s spell=%s end=saved left=%d", tostring(crew.self), owner, plan.spell, site.count))
            end)
            crew.spared[plan.spell]               = { map = crew.map, count = sighted }
            crew.blast, crew.blaster, crew.firing = nil, nil, false
            return
        end
    end
    local floor = kept.floor
    if pledge == nil and (floor.goal == 0 or (way == nil and goal == nil)) and (floor.unknown == true or held == 0) and kept.fire ~= true then
        pcall(function()
            log("debug",
                string.format("[crew:blast] self=%s bot=%s spell=%s end=sparse met=%d steps=%d ratio=%.2f", tostring(crew.self), owner, plan.spell, met, kept.steps, known.share))
        end)
        crew.blast, crew.blaster, crew.firing = nil, nil, false
        return
    end
    kept.goal                = floor.goal
    local far                = (stray ~= nil or way ~= nil or goal ~= nil) and kept.trail.steps[lead.y * width + lead.x] or 0
    local found, paces, walk = 0, {}, { route = { lead.y * width + lead.x }, noted = {}, bared = {} }
    if far > 0 then
        found, paces, walk = M.reveals(crew, known, lead, kept.trail.steps)
    end
    local gain   = far > 0 and ((stray ~= nil and 1 or 0) + found) / math.max(1, far) or 0
    local ahead  = strays + known.unseen
    local here   = (kept.trail or {}).steps or {}
    local onward = false
    local penned = {}
    for _, mob in pairs(crew.mobs) do
        penned[mob.y * width + mob.x] = true
    end
    for _, member in pairs(crew.members) do
        if member ~= lead and state.present(member) and M.boxed(crew, member) then
            penned[member.y * width + member.x] = true
        end
    end
    for direction = 1, far > 0 and 4 or 0 do
        local tx, ty, key = field.walk(crew.field, lead.x, lead.y, direction)
        onward            = onward or (tx ~= nil and here[key] ~= nil and penned[key] == nil)
    end
    local ground = (stray ~= nil or ((way ~= nil or goal ~= nil) and known.unseen >= 1)) and held < kept.goal
    kept.boxed   = ground and onward == false and (kept.boxed or now) or nil
    kept.closed  = far > 0 and onward == false and (kept.closed or now) or nil
    local shut   = kept.closed ~= nil and now - kept.closed >= stride
    local spell  = now - kept.since
    local loss   = math.max(0, M.plain(crew) - ((crew.harm or 0) - kept.harm) / math.max(spell, crew.pace))
    local early  = (floor.goal or 0) > 0 and combat.adjacent / floor.goal or 0
    local pays   = held == 0 or value * (held + #awaited + behind) / held + early * (floor.total or 0) >= loss * (spell + early * (floor.time or 0))
    local worth  = math.max(kept.top or 0, value) - loss * spell
    kept.crest   = math.max(kept.crest or worth, worth)
    local mark   = kept.trail ~= nil and (kept.trail.oid or kept.trail) or nil
    if kept.leg == nil or kept.leg.mark ~= mark then
        kept.leg = { mark = mark, far = far }
    end
    if kept.led == nil or far < kept.leg.far then
        kept.led, kept.peak = now, 0
    end
    kept.leg.far      = math.min(kept.leg.far, far)
    kept.rose         = held > kept.peak and now or kept.rose or now
    kept.peak         = math.max(kept.peak, held)
    local each        = held > 0 and value / held or (floor.total or 0) / math.max(1, floor.aim or 0)
    local cost        = loss + value / plan.delay
    kept.cost         = cost
    local times, late, tows = M.trails(crew, kept, lead, plan.reach)
    local paid        = M.amount(plan.cost, lead)
    local lasts       = M.bides(crew, plan, lead, harm)
    kept.due          = { sure = #times, late = late }
    for index = 1, late do
        times[#times + 1] = (now - kept.rose) * index
    end
    local lived = {}
    for _, after in ipairs(times) do
        lived[#lived + 1] = after <= lasts and after or nil
    end
    times         = lived
    for name, towed in pairs(tows) do
        local alive = {}
        for _, after in ipairs(towed) do
            alive[#alive + 1] = after <= lasts and after or nil
        end
        tows[name] = alive
    end
    local floored = M.par(crew, plan, spell + M.clearing(site, M.plain(crew)) * present)
    local need    = math.min(M.par(crew, plan, spell), value > 0 and floored * (value + lost) / value or floored)
    local brought = { table.unpack(times) }
    local unmet   = gain <= 0 and 0 or math.floor(math.min(kept.goal - held, ahead))
    local fresh   = {}
    local dues    = {}
    for index = 1, unmet do
        fresh[index] = (paces[index] or index / gain) * crew.pace + now - kept.led
        dues[index]  = fresh[index] <= lasts and fresh[index] or nil
    end
    kept.held    = held
    walk.paces   = paces
    walk.gain    = gain
    local tasks  = pledge ~= nil and M.told(crew, told, lead) or M.shares(crew, kept, plan, lead, harm, each, times, tows, dues, walk)
    local sure   = M.joined(times, tows, tasks, {})
    times        = M.joined(times, tows, tasks, dues)
    brought      = M.joined(brought, tows, tasks, {})
    local comes  = held > 0 and M.pays(brought, held, kept.peak, need, each, cost)
    local gains  = each <= 0 or (M.pays(times, held, kept.peak, need, each, cost) and
        (held == 0 or M.goes(crew, kept, lead, tows, dues, walk, need, each, cost) > M.reckon(M.stays(brought, held), need, each, cost)))
    kept.bides   = false
    local view   = {
        held = held,
        each = each,
        cost = cost,
        scale = M.scaled(crew, plan.damage, lead),
        far = far * crew.pace,
        room = outside + known.unseen,
        sure = sure,
        fetched = M.fetched(tasks),
        led = dues
    }
    kept.breach  = pledge == nil and (kept.fire ~= true or M.room(crew.field, lead.x, lead.y) < 1) and kept.closed ~= nil and pays and M.breach(crew, kept, lead, order, view) or nil
    shut         = shut and kept.breach == nil
    local seek   = ground and pays and gains and (kept.boxed == nil or kept.breach ~= nil or now - kept.boxed < stride)
    kept.more    = ground and (held == 0 and math.max(0, math.min(kept.goal, ahead)) or M.surplus(fresh, 0, 1, cost / each)) or 0
    kept.nigh    = #awaited
    kept.fresh   = seek and math.min(gain, kept.goal - held) or 0
    kept.seek    = seek
    kept.ahead   = seek and (times[math.max(1, math.ceil(need - held))] or times[#times]) or 0
    local spent  = lead.hp - paid <= harm * crew.beat
    local begins = kept.grew == nil and held > 0 and shut == false and seek == false and comes == false and
        M.pays(times, held, kept.peak, need * M.halted(crew), math.max(each, (floor.total or 0) / math.max(1, floor.aim or 0)), M.plain(crew) * M.halted(crew) + value / plan.delay) == false
    kept.grew    = value > (kept.top or 0) and now or kept.grew or kept.since
    kept.top     = math.max(kept.top or 0, value)
    local later  = shut and spent == false and M.waiting(crew, plan, lead, order, harm, packed, awaited, loss, kept.mana) or nil
    local better = later ~= nil and later.worth > value
    local dues   = {}
    for index, entry in ipairs(shut and held > 0 and awaited or {}) do
        dues[#dues + 1] = entry.after <= lasts and entry.after or nil
    end
    local nears  = M.pays(dues, held, kept.peak, need, each, cost)
    local wait   = shut and (better or nears)
    if shut == false then
        wait = now < kept.grew + stride or comes
    end
    wait = wait and spent == false
    if pledge == nil and kept.fire ~= true and (spent or begins or (shut and nears == false) or (wait == false and seek == false)) then
        local bar   = M.par(crew, plan, now - kept.since)
        local thin  = held + (better and later.count or 0) < bar
        local after = thin and M.par(crew, plan, now - kept.since + M.clearing(site, M.plain(crew)) * present) or bar
        if thin and held * value > after * (value + lost) then
            kept.fire = begins == false or spent
        elseif thin and kept.bides and spent == false then
            wait = true
        elseif thin then
            pcall(function()
                log("debug", string.format("[crew:blast] self=%s bot=%s spell=%s end=forgone held=%d nigh=%d bar=%.1f", tostring(crew.self), owner, plan.spell, held, #awaited, bar))
            end)
            local spare                           = {
                map = crew.map,
                by = owner,
                reach = plan.reach,
                need = math.max(bar, held + 1),
                crowd = packed,
                plan = plan,
                trail = kept.trail
            }
            spare.worth                           = spare.trail ~= nil and math.max(bar * each, M.regains(crew, spare, lead, order)) or nil
            spare.mark                            = M.besieged(crew, lead) .. " " .. sighted
            crew.spared[plan.spell]               = spare
            crew.blast, crew.blaster, crew.firing = nil, nil, false
            return
        end
    end
    kept.ceased = seek == false and (kept.ceased or now) or nil
    local late  = kept.ceased ~= nil and value * (now - kept.ceased) / plan.delay or 0
    if seek or kept.best == nil or value >= kept.best.value then
        kept.best = { value = value, lost = lost }
    end
    local fell = kept.best.value - value
    local fire = pledge ~= nil and told.fire
    if pledge == nil then
        fire = kept.fire == true or (held > 0 and ((wait == false and seek == false and kept.crest - worth + late + fell >= math.min(lost, kept.best.lost)) or spent))
    end
    kept.held   = held
    kept.fire   = fire
    kept.hold   = fire == true and spent == false and owner == (crew.self or owner) and (kept.breach ~= nil or M.gathers(crew, kept, plan.raw, lead, order, harm, packed, awaited, loss))
    kept.stride = stride
    kept.coming = coming
    kept.rest   = math.max(kept.ahead, select(2, M.surplus(seek and times or wait and (shut and dues or brought) or {}, 0, each, cost)))
    kept.dent   = M.dented(crew, plan, lead, order, harm, packed, kept)
    pcall(function()
        local said = string.format(
            "held=%d met=%d goal=%d ratio=%.2f value=%.0f wait=%s seek=%s fresh=%.3f fire=%s hold=%s onward=%s boxed=%s far=%.1f pace=%.0f lost=%.0f more=%.0f nigh=%.0f later=%.1f",
            held, met,
            kept.goal, known.share, value, tostring(wait),
            tostring(seek),
            kept.fresh, tostring(kept.fire), tostring(kept.hold), tostring(onward), tostring(kept.boxed ~= nil), far, kept.pace, lost, kept.more, kept.nigh,
            better and later.after / 1000 or 0)
        said = string.format("%s due=%d/%d quiet=%.0f", said, kept.due.sure, kept.due.late, (now - kept.rose) // 1000)
        local sent = {}
        for name, task in pairs(tasks) do
            sent[#sent + 1] = string.format("%s>%d", name, task.post)
        end
        table.sort(sent)
        said = string.format("%s sent=%s", said, table.concat(sent, ","))
        if kept.tug ~= nil then
            said = string.format("%s tug=%.1f/%.1f/%.1f why=%.1f/%.1f/%.0f/%.0f", said, kept.tug.mobs, kept.tug.walk, kept.tug.mates, kept.tug.seal, kept.tug.blow, kept.tug.due,
                kept.tug.next)
        end
        if kept.said ~= said then
            kept.said = said
            log("debug",
                string.format("[crew:blast] self=%s bot=%s spell=%s at=%.0f,%.0f hp=%.0f mp=%.0f age=%.0f %s map=%s", tostring(crew.self), lead.name, plan.spell, lead.x, lead.y,
                    lead.hp, lead.mp, now - kept.since, said, tostring(crew.map)))
        end
    end)
    kept.tasks  = kept.fire ~= true and tasks or nil
    crew.tasks  = kept.tasks
    crew.blast  = kept
    crew.firing = kept.fire
    if kept.fire ~= true then
        crew.goal = goal
    end
end

function M.weighed(crew, lead, order, trail, view, mark)
    local found = require("crew.breach").weigh(crew, lead, order, trail, view)
    found.mark  = mark
    found.at    = crew.now
    found.life  = (crew.mobs[found.oid] or {}).hp
    found.view  = view
    return found
end

function M.presses(crew, found, view, stay)
    local mob = found.oid ~= nil and crew.mobs[found.oid] or nil
    if mob == nil then
        return nil
    end
    local done = math.max(0, found.life - mob.hp) / math.max(1, found.life)
    local lag  = (crew.now - found.at) / math.max(crew.beat, found.cut) - done
    return found.worth - view.cost * found.after * math.max(0, lag - 1) > stay and found.oid or nil
end

function M.breach(crew, kept, lead, order, view)
    local mark = M.besieged(crew, lead) .. " " .. tostring(kept.trail.oid or kept.post)
    if kept.weighed == nil or kept.weighed.mark ~= mark then
        kept.weighed = M.weighed(crew, lead, order, kept.trail, view, mark)
        pcall(function()
            local found = kept.weighed
            log("debug",
                string.format("[crew:breach] self=%s bot=%s at=%.0f,%.0f held=%d worth=%.0f stay=%.0f tries=%d through=%.2f after=%.0f hp=%.2f felled=%.1f prey=%s", tostring(crew.self),
                    lead.name, lead.x, lead.y, view.held, found.worth, found.stay, found.count, found.through or 0, found.after or 0, found.hp or 0, found.felled or 0,
                    tostring(found.oid)))
        end)
    end
    local found = kept.weighed
    kept.bides  = require("crew.breach").stay(found.scene, lead.hp, view) > view.held * view.each * M.room(crew.field, lead.x, lead.y)
    return M.presses(crew, found, view, found.stay)
end

function M.told(crew, told, lead)
    local tasks, posts = {}, field.posts(crew.field)
    for name, index in pairs(told.errands or {}) do
        local post  = posts[index]
        tasks[name] = post ~= nil and setmetatable({ name = name, post = index, x = post.x, y = post.y }, { __index = lead }) or nil
    end
    return tasks
end

function M.spares(walk, map, x, y)
    local x0, x1, y0, y1 = field.screen(map, x, y)
    local over, sum      = {}, 0
    for ty = y0, y1 do
        for key = ty * map.width + x0, ty * map.width + x1 do
            local at = walk.noted[key]
            if at ~= nil then
                over[at] = (over[at] or 0) + 1
            end
        end
    end
    local spared = {}
    for index, at in ipairs(walk.paces) do
        sum = sum + (over[at] or 0) / walk.bared[at]
        if sum >= 1 then
            spared[index], sum = true, sum - 1
        end
    end
    return spared
end

function M.trips(crew, kept, lead, tows, walk)
    local map, known, trips = crew.field, crew.known, {}
    crew.leads              = crew.leads ~= nil and crew.leads.map == map and crew.leads or { map = map }
    kept.errands            = kept.errands or {}
    local walks, shut       = {}, {}
    local herds             = {}
    for _, mob in pairs(crew.mobs) do
        shut[mob.y * map.width + mob.x] = true
        local name                      = M.tow(crew, mob, lead)
        if name ~= nil then
            herds[name] = herds[name] or {}
            table.insert(herds[name], mob)
        end
    end
    for name, member in pairs(crew.members) do
        if name ~= lead.name and state.present(member) and (kept.errands[name] ~= nil or #(tows[name] or {}) == 0) then
            walks[name] = field.flow(map, member.x, member.y, nil, nil, shut)
        end
    end
    for index, post in ipairs(field.posts(map)) do
        local key   = post.y * map.width + post.x
        local fresh = (crew.scouted[index] or -1) < (crew.entered or 0)
        local whole = fresh and known.share * known.density * M.reveal(map, known.shown, {}, post.x, post.y) or 0
        if whole >= 1 then
            local spared      = M.spares(walk, map, post.x, post.y)
            crew.leads[index] = crew.leads[index] or field.flow(map, post.x, post.y)
            local back        = crew.leads[index]
            for name, steps in pairs(walks) do
                local errand = kept.errands[name]
                local member = crew.members[name]
                local after  = math.huge
                local clear  = (errand == nil or errand.post == index) and steps[key] ~= nil and
                    (herds[name] == nil or field.sealing(map, { key }, herds[name], crew.now, crew.pace, math.huge)[member.y * map.width + member.x] ~= 0)
                for walked, spot in ipairs(clear and walk.route or {}) do
                    local dx, dy = abs(post.x - spot % map.width), abs(post.y - spot // map.width)
                    local drag   = back[spot] ~= nil and back[spot] - math.min(dx, kept.reach.x) - math.min(dy, kept.reach.y) or math.huge
                    after        = math.min(after, math.max(steps[key] * crew.pace + drag * kept.floor.slow, (walked - 1) * crew.pace))
                end
                if after < math.huge then
                    local late        = errand ~= nil and math.max(0, crew.now - errand.at - (errand.gap - steps[key]) * crew.pace) or 0
                    trips[#trips + 1] = { name = name, post = index, x = post.x, y = post.y, count = whole, spared = spared, after = after + late, gap = steps[key], bound = errand ~= nil }
                end
            end
        end
    end
    table.sort(trips, function(a, b)
        if a.after ~= b.after then
            return a.after < b.after
        elseif a.name ~= b.name then
            return a.name < b.name
        end
        return a.post < b.post
    end)
    return trips
end

function M.fetched(tasks)
    local sooner = {}
    for _, task in pairs(tasks) do
        for index in pairs(task.spared or {}) do
            sooner[index] = math.min(sooner[index] or math.huge, task.after)
        end
    end
    return sooner
end

function M.joined(times, tows, tasks, dues)
    local all, sooner = { table.unpack(times) }, M.fetched(tasks)
    for name, towed in pairs(tows) do
        for _, after in ipairs(towed) do
            all[#all + 1] = tasks[name] ~= nil and math.max(after, tasks[name].after or 0) or after
        end
    end
    for _, task in pairs(tasks) do
        local met = 0
        for _ in pairs(task.spared or {}) do
            met = met + 1
        end
        for _ = met + 1, (task.count or 0) // 1 do
            all[#all + 1] = task.after
        end
    end
    for index, after in pairs(dues) do
        all[#all + 1] = math.min(after, sooner[index] or math.huge)
    end
    return all
end

function M.shares(crew, kept, plan, lead, harm, each, times, tows, dues, walk)
    local floor = kept.floor
    if kept.fire == true or (floor.goal or 0) <= kept.held then
        return {}
    end
    local rise, flows = M.rise(crew, lead, harm), {}
    for _, flow in ipairs(M.relief(crew, lead)) do
        flows[flow.by] = (flows[flow.by] or 0) + flow.hp / flow.every
    end
    local trips      = M.trips(crew, kept, lead, tows, walk)
    local best, sent = {}, {}
    local want, left = floor.goal - kept.held, rise
    local function stands(trip, after)
        return lead.hp + (left - (flows[trip.name] or 0)) * after > M.amount(plan.cost, lead)
    end
    local most = M.surplus(M.joined(times, tows, best, dues), 0, each, kept.cost)
    for _, trip in ipairs(trips) do
        if trip.bound and stands(trip, trip.after) then
            best[trip.name] = trip
            local worth     = M.surplus(M.joined(times, tows, best, dues), 0, each, kept.cost)
            if worth < most then
                best[trip.name] = nil
            else
                sent[trip.post], most = true, worth
                left, want            = left - (flows[trip.name] or 0), want - trip.count
            end
        end
    end
    local bound, base, room, spare = best, sent, want, left
    for last, trip in ipairs(trips) do
        if trips[last + 1] == nil or trips[last + 1].after > trip.after then
            local tasks, taken = {}, {}
            want, left         = room, spare
            for name, task in pairs(bound) do
                tasks[name] = task
            end
            while want >= 1 do
                local pick = nil
                for index = 1, last do
                    local other = trips[index]
                    if other.bound == false and tasks[other.name] == nil and base[other.post] == nil and taken[other.post] == nil and
                        (pick == nil or other.count > pick.count) and stands(other, trip.after) then
                        pick = other
                    end
                end
                if pick == nil then
                    break
                end
                tasks[pick.name], taken[pick.post] = pick, true
                left, want                         = left - (flows[pick.name] or 0), want - pick.count
            end
            local worth = M.surplus(M.joined(times, tows, tasks, dues), 0, each, kept.cost)
            if worth > most then
                best, most = tasks, worth
            end
        end
    end
    local errands = {}
    for name, task in pairs(best) do
        errands[name] = kept.errands[name] or { post = task.post, at = crew.now, gap = task.gap }
        setmetatable(task, { __index = lead })
    end
    kept.errands = errands
    return best
end

function M.swept(crew)
    local scouted, since = crew.scouted or {}, crew.entered or 0
    for _, at in pairs(crew.lost) do
        since = math.max(since, at)
    end
    for index in ipairs(field.posts(crew.field)) do
        if scouted[index] == nil or scouted[index] < since then
            return false
        end
    end
    return true
end

function M.agreed(crew, member)
    for _, other in pairs(crew.members) do
        if other ~= member and state.present(other) and other.out ~= true and (other.told == nil or other.told.at < (crew.entered or 0)) then
            return false
        end
    end
    return true
end

function M.recall(member)
    for _, spell in ipairs(teleport.spells) do
        if spell.returns == true and member.spells[spell.name] ~= nil then
            if member.mp + (member.stash or 0) >= (spell.mp or 0) then
                return { kind = "cast", spell = spell.name, recall = true }
            elseif member.reserve ~= nil then
                return { kind = "drink", item = member.reserve }
            end
        end
    end
    for _, item in ipairs(teleport.items) do
        if item.returns == true and ((member.scrolls or {})[item.name] or 0) > 0 then
            return { kind = "drink", item = item.name, recall = true }
        end
    end
    return nil
end

function M.bound(crew)
    if field.leave(crew.field) ~= nil then
        return false
    end
    for _, member in pairs(crew.members) do
        if state.present(member) and member.out ~= true and M.recall(member) == nil then
            return true
        end
    end
    return false
end

function M.hauls(crew, member)
    return crew.toll == nil or crew.trek == nil or (member.haul or math.huge) > crew.toll * crew.trek
end

function M.service(crew)
    crew.leaving = nil
    if crew.lead == nil or crew.advance == true or M.bound(crew) or M.lost(crew) then
        return
    end
    local why, held = wanted(crew)
    if held then
        return
    end
    crew.leaving = why
    crew.parted  = why ~= nil and { why = why, since = crew.entered } or nil
end

function M.wage(crew)
    local hands = 0
    for _, member in pairs(crew.members) do
        hands = hands + (state.present(member) and 1 or 0)
    end
    return crew.toll ~= nil and hands > 0 and crew.toll / hands or nil
end

function M.measure(crew)
    crew.pressing = nil
    M.aim(crew)
    local since = crew.since or crew.now
    crew.toll   = crew.dropped > 0 and crew.now > since and crew.dropped * (1 + crew.exp) / (crew.now - since) or nil
    for _, member in pairs(crew.members) do
        member.held = 0
        for spell, expires in pairs(member.buffs) do
            local known = magic.spells[spell] or {}
            local own = known.delay ~= nil and (member.spells or {})[spell] ~= nil
            if expires > member.held and ((known.paralysis == true and own == false) or known.trigger == "COVER") then
                member.held = expires
            end
        end
    end
    crew.volley = crew.firing == true and crew.now or crew.volley
    local plain = crew.blast == nil and (crew.volley == nil or crew.now - crew.volley > 2 * crew.beat)
    if next(crew.mobs) ~= nil then
        crew.fought = (crew.fought or 0) + crew.now - (crew.looked or crew.now)
        crew.toil   = plain and (crew.toil or 0) + crew.now - (crew.looked or crew.now) or crew.toil
    end
    crew.looked = crew.now
    crew.harm   = crew.harm or 0
    local blow  = 0
    for _, mob in pairs(crew.mobs) do
        if mob.seen ~= nil and mob.hp < mob.seen then
            crew.harm   = crew.harm + mob.seen - mob.hp
            crew.toiled = plain and (crew.toiled or 0) + mob.seen - mob.hp or crew.toiled
        end
        mob.seen = mob.hp
        local still = 0
        if mob.marks ~= nil then
            for name, ends in pairs(mob.marks) do
                local spell = magic.spells[name]
                if ends > still and spell ~= nil and spell.paralysis == true then
                    still = ends
                end
            end
        end
        mob.still = still
        if (mob.damage or 0) > blow then
            blow = mob.damage
        end
        crew.tempo = (crew.tempo == nil or mob.period < crew.tempo) and mob.period or crew.tempo
    end
    crew.pressing = M.pressing(crew)
    local swell = 0
    for _, name in ipairs(crew.roster) do
        local healer, aura = crew.members[name], crew.orders[name].aura
        if aura ~= nil and healer.dead ~= true and (healer.buffs[aura.spell] or 0) > crew.now and aura.rate > swell then
            swell = aura.rate
        end
    end
    blow       = blow * (1000 + swell) // 1000
    crew.swell = swell
    crew.brunt = blow
    for name, member in pairs(crew.members) do
        local order   = crew.orders[name] or {}
        local near, far, fatal, foes = M.peak(crew, member)
        local pair                   = 2 * M.bear(crew, member, blow)
        order.blow                   = pair // 2
        order.reserve                = M.braces(crew, member, near, M.bear(crew, member, near) * combat.critical.factor)
        pair                         = M.braces(crew, member, blow, pair)
        local reserve                = order.reserve
        member.struck                = math.max(member.struck or 0, order.blow)
        local mend                   = 0
        local most                   = 0
        local living                 = 0
        local mends                  = false
        for _, other in ipairs(crew.menders) do
            local healer, plan = crew.members[other], crew.orders[other]
            mends              = mends or other == name
            if other ~= name and healer.elsewhere == nil and healer.dead ~= true then
                living = living + 1
            end
            if other ~= name and state.present(healer) and healer.mp >= plan.steady.mp and field.sees(crew.field, healer.x, healer.y, member.x, member.y) then
                local rate = plan.steady.hp / crew.beat
                mend       = mend + rate
                most       = rate > most and rate or most
            end
        end
        order.mend                   = mend - most
        order.cure                   = mend
        order.sustain                = -1
        order.bereft                 = living == 0 and mends == false and M.backed(crew, name)
        local pressed, awake, period = engine.beside(crew.pressing.native, member.x, member.y, crew.now)
        if period ~= nil and order.blow > 0 then
            order.sustain = math.floor(mend * period / order.blow) - 1
        end
        member.storm = M.storm(crew, member, order)
        if member.storm ~= nil then
            order.reserve = reserve + member.storm.burst
            order.cure    = math.max(0, mend - member.storm.flow)
            order.mend    = math.max(0, order.mend - member.storm.flow)
        end
        member.pelted = 0
        if order.strike == nil and order.steady ~= nil then
            member.pelted = M.pelting(crew, member)
            order.reserve = math.max(order.reserve, reserve + member.pelted)
        end
        local felt     = M.felt(crew, member, order, far, foes)
        local window   = crew.pace * crew.horizon
        local last     = window
        local shield   = order.guard ~= nil and math.max((member.buffs[order.guard.spell] or 0) - crew.now, 0) or 0
        member.pressed = pressed
        member.slack   = member.hp > order.reserve
        member.verge   = nil
        member.owed    = nil
        if pressed > 0 then
            local lasting = M.lasts(crew, member, felt, member.hp, member.facing)
            last          = shield + lasting
            member.verge  = last
            local strike  = order.strike
            local spend   = strike ~= nil and (member.ready[strike.spell] or 0) <= crew.now and member.mp >= strike.mp and math.floor(member.hp * strike.cost) or 0
            if spend == 0 then
                member.slack = lasting == math.huge
            else
                member.slack = M.stands(crew, member, order, member.hp - spend)
            end
        end
        if pressed == 0 then
            member.owed = M.owed(crew, member, felt, shield)
            if member.owed ~= nil then
                last         = member.owed.by - crew.now
                member.verge = last
            end
            local ends = member.storm ~= nil and select(4, M.weather(crew, member, member.hp, nil, crew.now, crew.now + window)) or math.huge
            if ends < math.huge then
                last         = math.min(last, shield + ends)
                member.verge = last
            end
        end
        local wards = order.steady ~= nil or order.guard ~= nil
        member.fend = wards and next(crew.mobs) ~= nil and M.fend(crew, member, felt) or nil
        member.due  = wards and M.due(crew, member, felt, pressed) or nil
        local fend  = member.fend
        local safe  = fend ~= nil and member.hp > fend.need
        if fend ~= nil and member.due ~= nil and fend.need < member.due.hp then
            member.due.hp = fend.need
        end
        if wards and name == crew.lead and crew.entry ~= nil and (member.due == nil or member.due.hp <= crew.entry) then
            member.due = { by = crew.now, hp = crew.entry + 1 }
        end
        local head = crew.members[crew.lead]
        local foot = name ~= crew.lead and member.foothold or nil
        if wards and foot ~= nil and member.hp <= foot and (head == nil or head.elsewhere ~= nil or head.hp > (crew.entry or 0)) and
            (member.due == nil or member.due.hp <= foot) then
            member.due = { by = crew.now, hp = foot + 1 }
        end
        if safe then
            member.owed, member.verge = nil, nil
        end
        local spent = safe == false and fatal ~= nil and shield == 0
        if spent then
            member.peril = awake > 0 and 0 or math.min(last, fatal - crew.now) * (1 - crew.bents[name].melee)
        elseif safe == false and last < window then
            member.peril = last
        elseif safe == false and wards and member.hp <= order.reserve then
            member.peril = window + shield
        elseif name == crew.lead then
            member.peril = window + 1
        else
            member.peril = window + 2 + member.hp / member.max_hp
        end
        if order.strike ~= nil then
            order.strike.floor = 2 * pair
        end
        order.brawl = nil
        local alone = M.backed(crew, name) == false and order.steady ~= nil and member.mp >= order.steady.mp
        if name == crew.lead and period ~= nil and (alone or (M.backed(crew, name) and order.bereft ~= true)) then
            local gains, count = M.flanks(crew, member), 0
            for _ in pairs(crew.mobs) do
                count = count + 1
            end
            local packed, extra = math.min(#gains + 1, count), 0
            for index = 1, packed - 1 do
                extra = extra + gains[index]
            end
            local gain   = (member.swing or 0) * extra / crew.swing
            local cost   = packed * order.blow / period * (order.strike ~= nil and order.strike.rate or 0)
            local cure   = alone and math.max(0, order.steady.hp / crew.beat - (member.storm ~= nil and member.storm.flow or 0)) or order.cure
            local crisis = pressed * order.blow / period > cure and member.peril < window
            order.brawl  = gain > cost and crisis == false
        end
    end
    crew.pressing = nil
end

function M.command(crew)
    M.revival(crew)
    M.leash(crew)
    crew.stranded = passed(crew, stranded(crew))
    M.scout(crew)
    M.pocket(crew)
    M.prey(crew)
    M.march(crew)
    M.service(crew)
    for name, order in pairs(crew.orders) do
        local drink, most = nil, 0
        for item, count in pairs(crew.members[name].stock or {}) do
            local each = (supplies[item] or {}).mp or 0
            if count > 0 and (each > most or (each == most and item < drink)) then
                drink, most = item, each
            end
        end
        order.drink = drink
        local bite, heal = nil, 0
        for item, count in pairs(order.steady == nil and #crew.menders == 0 and crew.members[name].larder or {}) do
            local each = math.min((supplies[item] or {}).hp or 0, crew.members[name].max_hp)
            if count > 0 and (each > heal or (each == heal and each > 0 and item < bite)) then
                bite, heal = item, each
            end
        end
        order.bite = bite ~= nil and { item = bite, hp = heal } or nil
    end
    crew.aura, crew.auror = nil, nil
    local ready = {}
    for _, name in ipairs(crew.roster) do
        local healer, aura = crew.members[name], crew.orders[name].aura
        if aura ~= nil and state.present(healer) then
            if (healer.buffs[aura.spell] or 0) > crew.now then
                crew.aura = name
            elseif (healer.ready[aura.spell] or 0) <= crew.now and healer.mp >= aura.mp then
                ready[#ready + 1] = name
            end
        end
    end
    crew.auror = ready[1]
    M.blast(crew)
    local first = ready[1] ~= nil and crew.orders[ready[1]].aura or nil
    crew.keeper = nil
    if first ~= nil and crew.saving ~= nil and crew.saving <= first.delay then
        crew.keeper = ready[1]
    end
    crew.auror = nil
    for _, name in ipairs(ready) do
        if crew.auror == nil and name ~= crew.keeper then
            crew.auror = name
        end
    end
    crew.firer, crew.aided = M.aide(crew, crew.members[crew.blaster or crew.lead or ""])
    crew.burst = M.turn(crew, "burst", crew.burst)
    crew.wave  = M.turn(crew, "wave", crew.wave)
    crew.command = next(crew.rising) ~= nil and "raise" or crew.leaving ~= nil and "service" or
        crew.advance == true and (crew.gate == true and "enter" or "cross") or "hunt"
end

local function profit(member, plan, heal, given, whole, spent)
    local steady, charge = plan.steady, plan.charge
    if charge == nil then
        return given - whole
    end
    local toll  = math.max(0, math.min(charge.cost, member.hp) - charge.floor)
    local price = (1 / charge.chance + toll / heal) / member.max_mp
    return given * (1 + steady.mp * price) - heal * (1 + spent * price)
end

function M.flock(crew, healer)
    local mates = {}
    for _, name in ipairs(crew.roster or {}) do
        local member = crew.members[name]
        if member ~= nil and member ~= healer and state.present(member) and field.sees(crew.field, healer.x, healer.y, member.x, member.y) then
            mates[#mates + 1] = member
        end
    end
    return mates, setmetatable({ crew = #mates }, { __index = healer })
end

function M.floods(crew, healer, plan, spell)
    local lead   = crew.members[plan.lead]
    local steady = plan.steady
    if spell == nil or steady == nil or lead == nil or lead == healer or state.present(lead) == false or state.present(healer) == false or
        (healer.ready[spell.spell] or 0) > crew.now or field.sees(crew.field, healer.x, healer.y, lead.x, lead.y) == false then
        return nil
    end
    local heal, magics = M.amount(steady.hp, healer), magic.spells[spell.spell]
    if magics.group ~= true then
        local whole = M.amount(magics.hp, healer)
        return profit(healer, plan, heal, math.min(lead.max_hp - lead.hp, whole), whole, M.amount(magics.mp, healer))
    end
    local mates, body  = M.flock(crew, healer)
    local given, whole = 0, 0
    for index, mate in ipairs(mates) do
        local share  = magics.share(body, index)
        given, whole = given + math.min(mate.max_hp - mate.hp, share), whole + share
    end
    return profit(healer, plan, heal, given, whole, M.amount(magics.mp, body))
end

function M.turn(crew, kind, holder)
    local function pays(name)
        local healer, plan = crew.members[name], crew.orders[name]
        return healer ~= nil and plan ~= nil and (M.floods(crew, healer, plan, plan[kind]) or -1) >= 0
    end
    if holder ~= nil and pays(holder) then
        return holder
    end
    local first = nil
    for _, name in ipairs(crew.roster) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer.dead ~= true and plan[kind] ~= nil and (healer.ready[plan[kind].spell] or 0) <= crew.now then
            if pays(name) then
                return name
            end
            first = first or name
        end
    end
    return first
end

function M.fetch(crew, member, order, scout)
    local lead = order.lead ~= nil and crew.members[order.lead] or nil
    local prey, near = nil, nil
    return function(pile)
        local trail = crew.trails[pile.oid]
        if trail == nil or trail.x ~= pile.x or trail.y ~= pile.y then
            trail                 = { x = pile.x, y = pile.y, steps = field.flow(crew.field, pile.x, pile.y) }
            crew.trails[pile.oid] = trail
        end
        local walk = trail.steps[member.y * crew.field.width + member.x]
        if near == nil then
            near = math.huge
            for _, mob in pairs(crew.mobs) do
                local gap = abs(mob.x - member.x) + abs(mob.y - member.y)
                if M.hunted(crew, mob) and (gap < near or (gap == near and mob.oid < prey.oid)) then
                    prey, near = mob, gap
                end
            end
        end
        if walk == nil or walk == 0 or prey == nil then
            return walk
        end
        local free  = crew.bents[member.name].free
        local bound = 1 - free
        local kept  = bound == 0 or
            (lead ~= nil and lead.dead ~= true and abs(lead.x - pile.x) * bound <= combat.sight.x and abs(lead.y - pile.y) * bound <= combat.sight.y and
                abs(lead.x - pile.x) + abs(lead.y - pile.y) > 1 and 2 * walk * crew.pace * bound < (lead.peril or 0) and
                field.sees(crew.field, pile.x, pile.y, lead.x, lead.y))
        if (scout ~= nil and near <= free) or kept == false then
            return nil
        end
        local sight = walk + free * (abs(pile.x - prey.x) + abs(pile.y - prey.y) - near)
        return (scout == nil or danger.holds(crew, scout(), member, pile.x, pile.y, crew.now + walk * crew.pace)) and sight or nil
    end
end

function M.walk(crew, member, pile)
    local trail = crew.trails[pile.oid]
    if trail == nil or trail.x ~= pile.x or trail.y ~= pile.y then
        trail                 = { x = pile.x, y = pile.y, steps = field.flow(crew.field, pile.x, pile.y) }
        crew.trails[pile.oid] = trail
    end
    return trail.steps[member.y * crew.field.width + member.x]
end

local function along(map, trail, x, y, left)
    for direction = 1, 4 do
        local tx, ty, key = field.walk(map, x, y, direction)
        if tx ~= nil and trail.steps[key] == left - 1 then
            return tx, ty
        end
    end
    return nil, nil
end

local function unarmed(crew, member, trail, left, pile, near)
    local map = crew.field
    local function apart(x, y)
        local least = nil
        for _, mob in pairs(crew.mobs) do
            if M.hunted(crew, mob) then
                local gap = abs(mob.x - x) + abs(mob.y - y) - 1
                if near == false then
                    gap = (abs(mob.x - x) <= combat.sight.x and abs(mob.y - y) <= combat.sight.y and field.sees(map, x, y, mob.x, mob.y)) and 0 or 1
                end
                least = least == nil and gap or math.min(least, gap)
            end
        end
        return least
    end
    local away = apart(member.x, member.y)
    if away == nil or (near == false and away > 0) then
        return 0
    end
    local x, y = member.x, member.y
    local idle = (near and apart(pile.x, pile.y) or 0) - away
    while left > 0 do
        local nx, ny = along(map, trail, x, y, left)
        if nx == nil then
            return idle + left
        end
        x, y, left = nx, ny, left - 1
        idle       = idle + (apart(x, y) == 0 and 0 or 1)
    end
    return math.max(idle, 0)
end

function M.idle(crew, member, pile)
    local trail = crew.trails ~= nil and crew.trails[pile.oid] or nil
    local left  = trail ~= nil and trail.steps[member.y * crew.field.width + member.x] or nil
    if left == nil or left > crew.horizon then
        return left
    end
    local bent = (crew.bents or {})[member.name]
    local near = bent ~= nil and bent.melee or 1
    return (near > 0 and near * unarmed(crew, member, trail, left, pile, true) or 0) + (near < 1 and (1 - near) * unarmed(crew, member, trail, left, pile, false) or 0)
end

function M.battered(crew, member, pile, view)
    local map, trail = crew.field, crew.trails[pile.oid]
    local left       = trail.steps[member.y * map.width + member.x]
    local x, y, at   = member.x, member.y, crew.now
    local blows      = 0
    for _ = 1, math.min(left, crew.horizon) do
        x, y = along(map, trail, x, y, left)
        if x == nil then
            break
        end
        left, at = left - 1, at + crew.pace
        blows    = blows + danger.blows(view, x, y, at, at + crew.pace)
    end
    return blows
end

function M.mend(crew, member)
    local order = crew.orders[member.name]
    local heal  = order ~= nil and order.steady ~= nil and order.steady.hp or 0
    for _, name in ipairs(crew.menders or {}) do
        local steady = crew.orders[name].steady
        if crew.members[name] ~= member and state.present(crew.members[name]) and steady ~= nil and steady.hp > heal then
            heal = steady.hp
        end
    end
    return heal
end

function M.gain(crew, member, order)
    local view = nil
    local function scout()
        view = view or danger.view(crew, member.name)
        return view
    end
    local fetch = M.fetch(crew, member, order)
    local foes  = false
    for _, mob in pairs(crew.mobs) do
        foes = foes or M.hunted(crew, mob)
    end
    return function(pile)
        local walk = M.walk(crew, member, pile)
        if walk == nil then
            return nil
        end
        local value = loot.value(crew, pile)
        local toll  = M.wage(crew) or value / combat.ground
        if foes == false then
            local way   = crew.advance == true and crew.onward ~= nil and field.onto(crew.field, crew.onward.map) or nil
            local width = crew.field.width
            local home  = way ~= nil and way.steps[member.y * width + member.x] or nil
            if home == nil then
                return value - toll * walk * crew.pace, walk
            end
            local back = way.steps[pile.y * width + pile.x]
            return back ~= nil and value - toll * (walk + back - home) * crew.pace or nil, walk
        end
        if fetch(pile) == nil or M.strays(crew, member, pile, member.task) then
            return nil
        end
        local spent = value - toll * M.idle(crew, member, pile) * crew.pace
        if spent <= 0 then
            return spent, walk
        end
        local blows = M.battered(crew, member, pile, scout())
        if blows == 0 then
            return spent, walk
        end
        local heal = M.mend(crew, member)
        if heal <= 0 or blows * order.blow >= member.hp then
            return nil
        end
        return spent - blows * toll * math.ceil(order.blow / heal) * crew.beat, walk
    end
end

function M.depart(crew, member, pile, fetch)
    local foes = false
    for _, mob in pairs(crew.mobs) do
        foes = foes or M.hunted(crew, mob)
    end
    if foes == false then
        return true
    end
    local cost = fetch(pile)
    return cost ~= nil and (cost == 0 or member.hp > crew.orders[member.name].blow)
end

function M.strays(crew, member, pile, task)
    if pile.own == true then
        return false
    end
    local trail = crew.trails[pile.oid]
    if trail == nil or trail.x ~= pile.x or trail.y ~= pile.y then
        trail                 = { x = pile.x, y = pile.y, steps = field.flow(crew.field, pile.x, pile.y) }
        crew.trails[pile.oid] = trail
    end
    local width = crew.field.width
    if (task == nil or task.oid ~= pile.oid) and (trail.steps[member.y * width + member.x] or math.huge) > combat.sight.x + combat.sight.y then
        return true
    end
    local far = function(mate)
        return mate ~= nil and mate ~= member and state.present(mate) and
            (abs(mate.x - pile.x) > combat.sight.x or abs(mate.y - pile.y) > combat.sight.y or (trail.steps[mate.y * width + mate.x] or math.huge) > combat.sight.x + combat.sight.y)
    end
    if crew.lead ~= member.name then
        return far(crew.lead ~= nil and crew.members[crew.lead] or nil)
    end
    for _, name in ipairs(crew.menders or {}) do
        if far(crew.members[name]) then
            return true
        end
    end
    return false
end

function M.pursue(crew, member, order, pile, fetch)
    local task = member.task
    member.task = nil
    if pile == nil then
        return nil
    end
    local left = M.walk(crew, member, pile)
    if left == nil then
        return nil
    end
    local head = crew.lead ~= nil and crew.members[crew.lead] or nil
    local over = crew.settled ~= nil or (head ~= nil and head ~= member and head.elsewhere ~= nil)
    if over and pile.own ~= true then
        return nil
    end
    local lead  = order.lead ~= nil and crew.members[order.lead] or nil
    local bound = 1 - crew.bents[member.name].free
    local apart = pile.own ~= true and lead ~= nil and state.present(lead) and
        (abs(lead.x - pile.x) * bound > combat.sight.x or abs(lead.y - pile.y) * bound > combat.sight.y)
    if apart then
        return nil
    end
    local foes = 0
    for _, mob in pairs(crew.mobs) do
        foes = foes + (M.hunted(crew, mob) and 1 or 0)
    end
    if foes > 0 and M.strays(crew, member, pile, task) then
        return nil
    end
    local balked = member.balked
    if task ~= nil and task.oid == pile.oid then
        if left < task.least then
            task.least, task.moved = left, crew.now
        end
        if pile.own ~= true and crew.now - task.moved > (task.steps + crew.horizon) * crew.pace then
            if foes == 0 then
                member.barred           = member.barred or {}
                member.barred[pile.oid] = true
            else
                member.balked = { oid = pile.oid, foes = foes }
            end
            return nil
        end
        member.task = task
        return pile
    end
    if balked ~= nil and balked.oid == pile.oid and balked.foes == foes and pile.own ~= true then
        return nil
    end
    member.balked = nil
    if pile.own == true and M.depart(crew, member, pile, fetch) == false then
        return nil
    end
    member.task = { oid = pile.oid, steps = left, least = left, moved = crew.now }
    return pile
end

function M.orders(crew)
    local live = {}
    for _, member in pairs(crew.members) do
        for _, pile in ipairs(member.piles or {}) do
            live[pile.oid] = true
        end
    end
    crew.trails = crew.trails or {}
    for oid in pairs(crew.trails) do
        if live[oid] == nil then
            crew.trails[oid] = nil
        end
    end
    local fetches = {}
    for name, order in pairs(crew.orders) do
        local view    = nil
        fetches[name] = M.fetch(crew, crew.members[name], order, function()
            view = view or danger.view(crew, name)
            return view
        end)
    end
    for name, member in pairs(crew.members) do
        local heard, order = (crew.heard or {})[name], crew.orders[name]
        local mine         = crew.self == nil or crew.self == name
        local why          = nil
        if member.dead == true and (member.away == true or crew.raisable == false) then
            why = "fallen"
        elseif heard ~= nil and heard.fled == true then
            why = "heard"
        elseif crew.raisable == false and mine and order ~= nil and M.flees(crew, member, order) then
            why = "peril"
        end
        crew.fled = crew.fled or (why ~= nil and { by = name, why = why, at = crew.now } or nil)
    end
    local own = crew.members[crew.self or ""]
    if own ~= nil and (own.dead == true or own.hp <= 0) then
        crew.fled = nil
    end
    for name, order in pairs(crew.orders) do
        local member  = crew.members[name]
        order.retreat = crew.fled ~= nil
        order.modes   = {}
        order.pile    = nil
        order.recall  = nil
        if state.present(member) and (order.retreat == true or (crew.leaving ~= nil and M.agreed(crew, member))) then
            order.recall = M.recall(member)
        end
        if state.present(member) then
            local mine     = member.piles ~= nil and loot.near(crew, member, M.gain(crew, member, order), member.task ~= nil and member.task.oid or nil) or nil
            member.claimed = mine
            local task     = M.pursue(crew, member, order, mine, fetches[name])
            order.pile     = loot.under(crew, member) or task
        else
            member.task = nil
        end
        order.grab = nil
        if state.present(member) and order.seize ~= nil then
            order.grab = loot.beside(crew, member, order.pile)
        end
        if order.retreat == true and order.recall == nil then
            order.modes[#order.modes + 1] = "retreat"
        end
        if order.pile ~= nil and member.task ~= nil and member.task.oid == order.pile.oid and (order.pile.x ~= member.x or order.pile.y ~= member.y) then
            order.modes[#order.modes + 1] = "gather"
        end
        if order.retreat ~= true and crew.leaving ~= nil and order.recall == nil then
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

local function severed(ways, width, steps, root, depth)
    local total = 0
    for _, level in pairs(steps) do
        total = total + (level <= depth and 1 or 0)
    end
    local loss = {}
    if total <= 1 then
        return loss
    end
    local disc, low, size, parent = { [root] = 1 }, { [root] = 1 }, { [root] = 1 }, {}
    local stack, turn, top, clock = { root }, { 0 }, 1, 1
    local shift, bits             = { -width, 1, width, -1 }, { 2, 4, 8, 16 }
    while top > 0 do
        local at   = stack[top]
        local side = turn[top] + 1
        turn[top]  = side
        if side <= 4 then
            local to = at + shift[side]
            if ways[at] & bits[side] ~= 0 and steps[to] ~= nil then
                if disc[to] == nil then
                    clock                                   = clock + 1
                    disc[to], low[to], size[to], parent[to] = clock, clock, steps[to] <= depth and 1 or 0, at
                    top                                     = top + 1
                    stack[top], turn[top]                   = to, 0
                elseif to ~= parent[at] and disc[to] < low[at] then
                    low[at] = disc[to]
                end
            end
        else
            top      = top - 1
            local up = parent[at]
            if up ~= nil then
                size[up] = size[up] + size[at]
                low[up]  = math.min(low[up], low[at])
                if up ~= root and low[at] >= disc[up] and size[at] > 0 then
                    loss[up] = (loss[up] or 0) + size[at] / (total - 1)
                end
            end
        end
    end
    return loss
end

function M.rooms(crew)
    crew.rooms = {}
    local lead = crew.members[crew.lead or ""]
    if lead == nil or state.present(lead) == false or next(crew.mobs) == nil then
        return
    end
    local map    = crew.field
    local width  = map.width
    local stands = {}
    for name, member in pairs(crew.members) do
        if member ~= lead and state.present(member) then
            stands[name] = member.y * width + member.x
        end
    end
    for name in pairs(stands) do
        local reach = (crew.orders[name] or {}).reach
        if reach ~= nil then
            local shut = {}
            for _, mob in pairs(crew.mobs) do
                shut[mob.y * width + mob.x] = true
            end
            for other, key in pairs(stands) do
                if other ~= name then
                    shut[key] = true
                end
            end
            local depth      = math.max(reach.x, reach.y)
            crew.rooms[name] = severed(map.sides, width, field.flow(map, lead.x, lead.y, depth + 1, nil, shut), lead.y * width + lead.x, depth)
        end
    end
end

function M.review(crew)
    if crew.assigned ~= true then
        M.assign(crew)
        crew.assigned = true
    end
    M.measure(crew)
    M.rooms(crew)
    M.command(crew)
    M.orders(crew)
end

return M
