local combat   = require("crew.data.combat")
local magic    = require("crew.data.spells")
local supplies = require("crew.data.items")
local danger   = require("crew.danger")
local field    = require("crew.field")
local hunting  = require("crew.data.hunting")
local loot     = require("crew.loot")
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
                table.insert(found.sweeps, { spell = name, mp = number(spell.mp), cone = spell.cone, land = spell.land, cost = spell.hp_cost, delay = spell.delay * 1000 })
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
                        drain = spell.drain,
                        physical =
                            spell.physical
                    })
            elseif spell.role == "STRIKE" and spell.cone == nil and spell.delay == nil and spell.hp_cost == 1 then
                found.doom = { spell = name, mp = number(spell.mp), rate = spell.damage_hp, spend = spell.hp }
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
                    found.aura = { spell = name, mp = number(spell.mp), rate = rate, reach = { x = spell.radius, y = spell.radius }, delay = spell.delay * 1000 }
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

function M.angles(crew, sweep)
    local map, hits = crew.field, {}
    for _, mob in pairs(crew.mobs) do
        for face = 1, 4 do
            local dx, dy = field.DX[face], field.DY[face]
            for _, tile in ipairs(sweep.cone) do
                local x, y = mob.x - dx * tile[1] + dy * tile[2], mob.y - dy * tile[1] - dx * tile[2]
                local lx, ly = x + dx * (sweep.land or 0), y + dy * (sweep.land or 0)
                local lands = sweep.land == nil or
                    (lx >= 0 and ly >= 0 and lx < map.width and ly < map.height and map.open[ly * map.width + lx] == true and crew.taken[ly * map.width + lx] == nil)
                if lands and x >= 0 and y >= 0 and x < map.width and y < map.height then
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

function M.angle(crew, sweep, x, y)
    local map, width, at = crew.field, crew.field.width, {}
    for _, mob in pairs(crew.mobs) do
        local key = mob.y * width + mob.x
        at[key]   = (at[key] or 0) + 1
    end
    local best = nil
    for face = 1, 4 do
        local dx, dy = field.DX[face], field.DY[face]
        local lx, ly = x + dx * (sweep.land or 0), y + dy * (sweep.land or 0)
        if sweep.land == nil or (lx >= 0 and ly >= 0 and lx < map.width and ly < map.height and map.open[ly * width + lx] == true and crew.taken[ly * width + lx] == nil) then
            local count = 0
            for _, tile in ipairs(sweep.cone) do
                local mx, my = x + dx * tile[1] - dy * tile[2], y + dy * tile[1] + dx * tile[2]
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
            lands[map.land[member.y * width + member.x] or false] = true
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

function M.bear(crew, member, damage)
    local defense = member.armor or member.defense or 0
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

function M.landing(map)
    if landings == nil then
        landings = {}
        for _, bundle in ipairs(hunting.bundles) do
            for _, floor in ipairs(bundle.floors) do
                local land = landings[floor.map] or {}
                for _, spawn in ipairs(floor.mobs or {}) do
                    local mob = hunting.mobs[spawn.id]
                    if mob ~= nil and (combat.attacks[mob.attack] or combat.attacks.NONE).seeks then
                        land.damage = math.max(land.damage or 0, mob.damage)
                        land.period = math.min(land.period or math.huge, mob.speed)
                    end
                end
                landings[floor.map] = land.damage ~= nil and land or nil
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

function M.stilled(crew, mob)
    for name, ends in pairs(mob.marks or {}) do
        if ends > crew.now and (magic.spells[name] or {}).paralysis == true then
            return true
        end
    end
    return M.pending(crew, mob, "마비")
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
                    if guarded and M.stilled(crew, mob) == false and field.sees(crew.field, healer.x, healer.y, mob.x, mob.y) then
                        at = at + beat
                    end
                end
            end
            local parched = plan.charge ~= nil and M.parched(healer, plan.charge, M.urge(crew, healer, plan.charge))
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

local due, every, rear, ends, health, soon, pace = {}, {}, {}, {}, {}, {}, {}

local function kin(name, other)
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
        if math.abs(mob.x - me.x) <= reach.x and math.abs(mob.y - me.y) <= reach.y and M.hexed(crew, mob, name) == false then
            M.casting(crew, me, mob, name)
        end
    end
    return { kind = "cast", spell = name }
end

function M.pending(crew, mob, name)
    for other, cast in pairs(mob.casts or {}) do
        if cast.at + crew.beat * 2 > crew.now and kin(name, other) then
            return true
        end
    end
    return false
end

function M.hexed(crew, mob, name)
    for other, ends in pairs(mob.marks or {}) do
        if ends > crew.now and kin(name, other) then
            return true
        end
    end
    return M.pending(crew, mob, name)
end

function M.nearest(crew, mob, member, gap)
    for _, other in pairs(crew.members) do
        if other ~= member and state.present(other) and abs(other.x - mob.x) + abs(other.y - mob.y) < gap then
            return false
        end
    end
    return true
end

function M.menace(crew, mob, member, scout)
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
                local resists         = mob.resists
                local count           = math.floor((ahead - 1 - first) / mob.period) + 1
                threats[#threats + 1] = {
                    mob    = mob,
                    first  = first,
                    count  = count,
                    gap    = gap,
                    chance = resists == nil and 1 or (1 - (resists.SPELL or 0)) * (1 - (resists.PARALYSIS or 0)),
                }
                left                  = left + count
            end
        end
    end
    local result = { need = 0, slack = math.huge, spare = math.huge }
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
                    local damage = M.harm(crew, mob, M.amount(nuke.damage, body), nuke.spell)
                    local casts  = damage > 0 and math.ceil(mob.hp / damage) or math.huge
                    if cost > 0 and mp >= cost * casts and (casts == 1 or bolt.once == false) then
                        local land       = free(nuke.spell) + casts * beat
                        local dry        = refuel ~= nil and mp - cost * casts < least
                        local took       = land - clock + (dry and refuel or 0)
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
                if threat.chance > 0 and abs(mob.x - member.x) <= snare.reach.x and abs(mob.y - member.y) <= snare.reach.y then
                    local count, due = spared(threat, land, land + snare.time)
                    got              = got + count * threat.chance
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
                if threat.chance > 0 and threat.count > 0 then
                    local took       = beat / threat.chance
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
                                    threat.chance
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
        if best == nil then
            break
        end
        local aimed = false
        for _, threat in ipairs(threats) do
            local mob  = threat.mob
            local hits = best.threat == threat or
                (best.kind == "guard") or
                (best.kind == "snare" and threat.chance > 0 and abs(mob.x - member.x) <= best.reach.x and abs(mob.y - member.y) <= best.reach.y)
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
    result.need = left * hit
    if left > 0 then
        result.spare = 0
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
        local scout = {}
        for _, mob in pairs(crew.mobs) do
            local gap = abs(mob.x - member.x) + abs(mob.y - member.y)
            if mob.aims == member.name or (mob.aims == nil and M.nearest(crew, mob, member, gap)) then
                local walk = danger.gap(crew, scout, mob, member)
                if walk ~= nil then
                    local first = math.max(mob.acted + mob.period, now, mob.still or 0) + (walk - 1) * mob.period
                    contact     = contact == nil and first or math.min(contact, first)
                end
            end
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

function M.lasts(crew, member, order, left, face, mend, apart, span)
    local now    = crew.now
    local window = crew.pace * crew.horizon
    local ahead  = span ~= nil and span.ahead or now + window
    local till   = span ~= nil and span.till or now + window
    local from   = span ~= nil and span.from or now
    local width  = crew.field.width
    local back   = face ~= nil and (member.y - field.DY[face]) * width + member.x - field.DX[face] or nil
    local hit    = order.blow * (1 + combat.critical.chance * (combat.critical.factor - 1))
    local plan   = crew.field
    local free   = 0
    local first  = now
    if mend ~= nil and ((span ~= nil and span.dire == true) or M.cornered(crew, member)) then
        first = now + window
        for _, flow in ipairs(mend) do
            first = math.min(first, flow.at)
        end
    end
    for step = 1, #field.DX do
        if field.walk(plan, member.x, member.y, step) ~= nil then
            free = free + 1
        end
    end
    local queue        = 2 * #field.DX
    local exposed      = back == nil
    local count        = 0
    local coming       = 0
    local mx, my, name = member.x, member.y, member.name
    for _, mob in pairs(crew.mobs) do
        local dx, dy = mob.x - mx, mob.y - my
        local gap    = (dx < 0 and -dx or dx) + (dy < 0 and -dy or dy)
        if gap == 1 then
            local at = count + 1
            count    = at
            if field.walk(plan, mx, my, field.toward(mx, my, mob.x, mob.y)) ~= nil then
                free = free - 1
            end
            while at > 1 and health[at - 1] > mob.hp do
                due[at], every[at], rear[at], health[at] = due[at - 1], every[at - 1], rear[at - 1], health[at - 1]
                at = at - 1
            end
            due[at], every[at], rear[at], health[at] = math.max(mob.acted + mob.period, now, mob.still or 0), mob.period, mob.y * width + mob.x == back, mob.hp
        else
            local aims = mob.aims
            if aims == nil or aims == name then
                local period = mob.period
                local acts   = math.max(mob.acted + period, mob.still or 0)
                local first  = (acts < now and now or acts) + (gap - 1) * period
                if first < ahead and (coming < queue or first < soon[coming]) and (aims ~= nil or apart ~= true or M.nearest(crew, mob, member, gap)) then
                    local at = coming < queue and coming + 1 or coming
                    coming   = at
                    while at > 1 and soon[at - 1] > first do
                        soon[at], pace[at] = soon[at - 1], pace[at - 1]
                        at = at - 1
                    end
                    soon[at], pace[at] = first, period
                end
            end
        end
    end
    local contact = coming > 0 and soon[1] or nil
    local lowest  = left
    local rate    = (crew.harm or 0) / math.max(crew.fought or 0, crew.pace)
    local spent   = 0
    for index = 1, count do
        spent       = spent + health[index]
        ends[index] = rate > 0 and now + spent / rate or math.huge
    end
    if exposed and count > 0 then
        rear[1], exposed = true, false
    end
    local next = 1
    local slots = count + free
    while count < slots and next <= coming do
        count        = count + 1
        due[count]   = soon[next]
        every[count] = pace[next]
        rear[count]  = exposed
        ends[count]  = math.huge
        exposed      = false
        next         = next + 1
    end
    while true do
        local pick = nil
        for index = 1, count do
            if due[index] < till and (pick == nil or due[index] < due[pick]) then
                pick = index
            end
        end
        if pick == nil then
            return math.huge, lowest, contact
        end
        if due[pick] >= ends[pick] then
            if next <= coming then
                due[pick]   = math.max(ends[pick], soon[next])
                every[pick] = pace[next]
                ends[pick]  = math.huge
                next        = next + 1
            else
                due[pick] = math.huge
            end
        else
            if mend ~= nil then
                for _, flow in ipairs(mend) do
                    while flow.at <= due[pick] do
                        left      = math.min(member.max_hp, left + flow.hp)
                        flow.left = flow.left ~= nil and flow.left - 1 or nil
                        flow.at   = flow.left ~= 0 and flow.at + flow.every or math.huge
                    end
                end
            end
            if due[pick] >= from then
                left   = left - (due[pick] < first and order.blow * combat.critical.factor or hit) * (rear[pick] and combat.behind or 1)
                lowest = math.min(lowest, left)
            end
            if left <= 0 then
                return due[pick] - now, left, contact
            end
            due[pick] = due[pick] + every[pick]
        end
    end
end

function M.stands(crew, member, order, left, face, mend, span)
    return M.lasts(crew, member, order, left, face or member.facing, mend, nil, span) == math.huge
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

function M.dares(crew, member, order, mob)
    local window = crew.pace * crew.horizon
    local blow   = order.blow * (1 + combat.critical.chance * (combat.critical.factor - 1))
    local kept   = math.min(window, (M.lasts(crew, member, order, member.hp, member.facing, M.relief(crew, member))))
    local hurt   = member.hp > blow and math.min(window, (M.lasts(crew, member, order, member.hp - blow, member.facing, M.relief(crew, member)))) or 0
    local wait   = mob.blocked == true and window or abs(math.max(mob.acted + mob.period, mob.still or 0) + (mob.lag or 0) - crew.now)
    local heal   = 0
    local dear   = nil
    for _, flow in ipairs(M.relief(crew, member)) do
        local healer = crew.orders[flow.by]
        local shot   = 0
        for _, nuke in ipairs(healer.assault == true and healer.nukes or {}) do
            shot = math.max(shot, (M.amount(nuke.damage, crew.members[flow.by])))
        end
        heal = heal + flow.hp / flow.every
        dear = math.min(dear or math.huge, shot / flow.hp)
    end
    local strike = order.strike
    local swing  = (member.swing or 0) / crew.swing
    local idle   = math.max(0, member.hp + heal * wait - member.max_hp)
    local lost   = math.max(0, blow - idle) * (strike ~= nil and strike.rate or dear or 0) + (kept - hurt) * (swing + (strike ~= nil and heal * strike.rate or 0))
    local waste  = wait * swing + (strike ~= nil and idle * strike.rate or 0)
    return ((mob.odds or {})[member.name] or 1) * lost <= waste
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
    return math.min(M.harm(crew, mob, M.amount(strike.damage, me), strike.spell, strike.mark), mob.hp)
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

local function armed(own)
    return own.strike ~= nil or own.spares ~= nil or own.sweeps ~= nil or own.leaps ~= nil or own.cloak ~= nil or own.keeps ~= nil or own.doom ~= nil
end

local function melee(member, own)
    return armed(own) or (member.swing or 0) >= hit(own)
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

function M.parched(member, charge, urge)
    local top  = member.max_mp or 0
    local toll = math.max(0, math.min(charge.cost, member.hp) - charge.floor)
    return top > 0 and (top - member.mp) * urge * member.hp > toll * top
end

function M.firepower(crew, member, own, fed, clock)
    local sight = math.max(combat.sight.x, combat.sight.y)
    local full  = { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp, weapon = member.weapon }
    local casts = {}
    local function add(damage, period, reach)
        casts[#casts + 1] = { damage = M.amount(damage, full), share = crew.beat / math.max(period, crew.beat), reach = math.max(1, reach) }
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
    if own.strike ~= nil then
        add(math.min(member.max_hp * own.strike.cost, fed * crew.beat) * own.strike.rate, crew.beat, 1)
    end
    if own.draw ~= nil then
        add(own.draw.damage, crew.beat, sight)
    end
    for _, nuke in ipairs(own.nukes or {}) do
        local reach = (nuke.shape == "cross" and 1) or (nuke.shape == "box" and math.max(nuke.box.x, nuke.box.y)) or sight
        if own.draw == nil or own.draw.spell ~= nuke.spell then
            add(nuke.damage, (M.amount(nuke.delay, full)) * 1000, reach)
        end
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
        left        = left - share
    end
    return total, near, close
end

function M.bent(crew, member, own, fed, fuel)
    local total, _, near = M.firepower(crew, member, own, fed, true)
    local full           = { hp = member.max_hp, mp = member.max_mp, max_hp = member.max_hp, max_mp = member.max_mp }
    local mend           = own.steady ~= nil and M.amount(own.steady.hp, full) / crew.beat * fuel or 0
    local whole          = total + mend
    local stand          = member.max_hp * 1000 / math.max(1, M.soak(1000, member.armor or member.defense or 0))
    local front          = (member.swing or 0) * (own.cloak ~= nil and own.cloak.rate or 1) * 1000 / crew.swing
    if own.strike ~= nil then
        front = front + member.max_hp * own.strike.cost * own.strike.rate * 1000 / crew.beat
    end
    return {
        melee = whole > 0 and near / whole or 0,
        ranged = whole > 0 and (total - near) / whole or 0,
        mend = whole > 0 and mend / whole or 0,
        stand = stand,
        front = stand * front,
        near = near,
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
        local own     = kits[name]
        local close   = melee(crew.members[name], own)
        local apart   = name ~= lead or close == false
        local strikes = armed(own) or (crew.members[name].swing or 0) > 0
        local wards   = {}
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
            legs = close and (strikes or own.steady == nil or name == lead) and "engage" or own.steady ~= nil and name ~= lead and "follow" or "range",
            close = close,
            reach = apart and { x = combat.sight.x - combat.adjacent, y = combat.sight.y - combat.adjacent } or nil,
            exposed = apart and (own.guard ~= nil and 1 - own.guard.time / (own.guard.time + crew.beat / own.guard.chance) or 1) or nil,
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
            hush = own.hush,
            seize = own.seize,
            poisons = own.poisons,
            stun = own.stun,
            snare = own.snare,
            nukes = own.nukes
        }
    end
    for _, name in ipairs(names) do
        local order = crew.orders[name]
        if order ~= nil then
            local top = 0
            for _, other in ipairs(names) do
                if other ~= name and powers[other].total > top then
                    top = powers[other].total
                end
            end
            order.assault = top <= 0 or powers[name].total / top > powers[name].score
        end
    end
    M.feed(crew, kits)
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
    if lead == nil or lead.dead == true or next(crew.mobs) == nil or plan == nil or plan.legs ~= "engage" then
        return
    end
    local map, taken = crew.field, crew.taken
    local near       = {}
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - lead.x) + abs(mob.y - lead.y) <= crew.horizon + 1 then
            for direction = 1, 4 do
                local tx, _, key = field.walk(map, mob.x, mob.y, direction)
                if tx ~= nil then
                    near[key] = true
                end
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

function M.perch(crew, member, order)
    local kept   = member.perch
    member.perch = nil
    if order.legs == "engage" or order.assault ~= true or order.nukes == nil or next(crew.mobs) == nil or (member.held or 0) > crew.now then
        return nil
    end
    local needle, bolts = nil, {}
    for _, nuke in ipairs(order.nukes) do
        local cost = M.amount(nuke.mp, member)
        if cost > 0 and member.mp >= cost then
            local damage = M.amount(nuke.damage, member)
            local ready  = member.ready[nuke.spell] or 0
            if nuke.shape == "cross" and ready <= crew.now and (needle == nil or damage > needle.damage) then
                needle = { spell = nuke.spell, damage = damage }
            elseif nuke.shape == "one" then
                bolts[#bolts + 1] = { spell = nuke.spell, damage = damage, ready = ready, delay = M.amount(nuke.delay, member) * 1000 }
            end
        end
    end
    if needle == nil then
        return nil
    end
    local map, width = crew.field, crew.field.width
    local lead       = crew.lead ~= nil and crew.members[crew.lead] or nil
    local blow       = (order.blow or 0) * combat.critical.factor
    local margin     = danger.margin(crew, member)
    local span       = crew.pace * crew.horizon
    local view, from = nil, nil
    local weigh      = function(x, y)
        local key    = y * width + x
        local holder = crew.taken[key]
        if map.open[key] ~= true or (holder ~= nil and holder ~= member) then
            return nil
        end
        if lead ~= nil and lead ~= member and state.present(lead) and (abs(lead.x - x) > combat.sight.x or abs(lead.y - y) > combat.sight.y) then
            return nil
        end
        local hits, plain, count, wake = 0, 0, 0, math.huge
        local rivals                   = {}
        for direction = 1, #field.DX do
            local mob = crew.taken[(y + field.DY[direction]) * width + x + field.DX[direction]]
            if mob ~= nil and crew.mobs[mob.oid] == mob and abs(mob.x - x) + abs(mob.y - y) == 1 then
                count = count + 1
                wake  = math.min(wake, math.max(mob.acted + mob.period, crew.now, mob.still or 0))
                if M.hunted(crew, mob) then
                    hits = hits + math.min(M.harm(crew, mob, needle.damage, needle.spell), mob.hp)
                    for at, bolt in ipairs(bolts) do
                        rivals[at] = math.max(rivals[at] or 0, math.min(M.harm(crew, mob, bolt.damage, bolt.spell), mob.hp))
                        if bolt.delay <= crew.beat and bolt.ready <= crew.now then
                            plain = math.max(plain, rivals[at])
                        end
                    end
                end
            end
        end
        if hits <= plain or blow >= member.hp then
            return nil
        end
        from        = from or field.flow(map, member.x, member.y, combat.sight.x + combat.sight.y)
        local steps = from[key]
        if steps == nil then
            return nil
        end
        local arrive      = crew.now + steps * crew.pace
        view              = view or danger.view(crew, member.name)
        local fine, limit = danger.holds(crew, view, member, x, y, arrive + crew.beat)
        limit             = math.min(limit or math.huge, wake - margin, arrive + span)
        if fine ~= true or limit < arrive + crew.beat then
            return nil
        end
        local free, gain = {}, 0
        for cast = 0, math.floor((limit - arrive) / crew.beat) - 1 do
            local at         = arrive + cast * crew.beat
            local best, most = nil, 0
            for index, bolt in ipairs(bolts) do
                if (free[index] or bolt.ready) <= at and (rivals[index] or 0) > most then
                    best, most = index, rivals[index]
                end
            end
            if best ~= nil then
                free[best] = at + math.max(bolts[best].delay, crew.beat)
            end
            gain = gain + math.max(hits - most, 0)
        end
        if gain <= 0 then
            return nil
        end
        return gain, steps
    end
    if kept ~= nil and weigh(kept.x, kept.y) ~= nil then
        member.perch = kept
        return kept
    end
    local best, most, least = nil, 0, nil
    local seen              = {}
    for _, mob in pairs(crew.mobs) do
        for direction = 1, #field.DX do
            local x, y = mob.x + field.DX[direction], mob.y + field.DY[direction]
            local key  = y * width + x
            if seen[key] == nil and M.hunted(crew, mob) and x >= 0 and y >= 0 and x < width and y < map.height then
                seen[key]         = true
                local gain, steps = weigh(x, y)
                if gain ~= nil and (gain > most or (gain == most and (steps < least or (steps == least and key < best.key)))) then
                    best, most, least = { x = x, y = y, key = key }, gain, steps
                end
            end
        end
    end
    member.perch = best
    return best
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
    crew.goal = best
end

function M.raisable(member, order)
    local raise, charge = order ~= nil and order.raise or nil, order ~= nil and order.charge or nil
    if raise == nil or member.away == true then
        return false
    end
    if member.mp >= raise.mp then
        return true
    end
    return member.dead ~= true and charge ~= nil and (member.mp >= charge.mp or member.dry == false or next(member.stock or {}) ~= nil)
end

function M.boxed(crew, member)
    if (member.held or 0) > crew.now then
        return true
    end
    local map = crew.field
    for direction = 1, #field.DX do
        local tx, _, key = field.walk(map, member.x, member.y, direction)
        local occupant   = tx ~= nil and crew.taken[key] or nil
        if tx ~= nil and (occupant == nil or crew.members[occupant.name] == occupant) then
            return false
        end
    end
    return true
end

function M.flees(crew, member, order)
    if state.present(member) == false or M.boxed(crew, member) == false then
        return false
    end
    local now, harm, left, awake = crew.now, 0, 0, 0
    local till, toll             = now + crew.beat + crew.margin, 0
    for _, mob in pairs(crew.mobs) do
        if field.beside(mob, member) and (mob.still or 0) <= now and M.targets(crew, mob, member) then
            local blow  = M.bear(crew, member, mob.damage or 0)
            local first = math.max(mob.acted + mob.period, now)
            harm        = harm + blow / mob.period
            toll        = toll + (first <= till and blow * ((till - first) // mob.period + 1) or 0)
            awake       = awake + 1
            left        = left + mob.hp
        end
    end
    local guard, stun, snare, steady = order.guard, order.stun, order.snare, order.steady
    local function castable(spell)
        return spell ~= nil and member.mp >= spell.mp and (member.ready[spell.spell] or 0) <= now
    end
    if awake == 0 or castable(guard) or castable(snare) or (awake == 1 and castable(stun)) then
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
    local relief = 0
    for _, name in ipairs(crew.menders) do
        local healer, plan = crew.members[name], crew.orders[name]
        if healer ~= member and state.present(healer) and (healer.mp >= plan.steady.mp or plan.charge ~= nil) then
            relief = relief + M.amount(plan.steady.hp, healer) / crew.beat
        end
    end
    local mend = steady ~= nil and M.amount(steady.hp, member) / crew.beat or 0
    if mend + relief >= harm or (crew.harm or 0) <= 0 then
        return false
    end
    return member.hp / (harm - relief) < left * math.max(crew.fought or 0, crew.pace) / crew.harm
end

local function ahead(one, other)
    for index = 1, #one do
        if one[index] ~= other[index] then
            return one[index] > other[index]
        end
    end
    return false
end

function M.revival(crew)
    local fallen  = {}
    crew.raisable = false
    for name, member in pairs(crew.members) do
        crew.raisable = crew.raisable or M.raisable(member, crew.orders[name])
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
        if own ~= nil and body.mp >= own.mp then
            rising[name] = name
        else
            local best, most = nil, nil
            for other, order in pairs(crew.orders) do
                local raiser = crew.members[other]
                if raiser.dead ~= true and M.raisable(raiser, order) then
                    local ease = { raises[other] == nil and 1 or 0, raiser.mp >= order.raise.mp and 1 or 0, raiser.peril or 0,
                        -(abs(raiser.x - body.x) + abs(raiser.y - body.y)) }
                    if best == nil or ahead(ease, most) or (ahead(most, ease) == false and other < best) then
                        best, most = other, ease
                    end
                end
            end
            if best ~= nil then
                rising[name], raises[best] = best, raises[best] or name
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
    local exposed = false
    for _, entry in ipairs(spawns[crew.map] or {}) do
        exposed = exposed or deadly[entry.id] == true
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
        if member.out ~= true and (member.dead == true or (kept == nil and (member.elsewhere ~= nil or (member.pressed or 0) > 0))) then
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
    local land  = crew.gate == true and M.landing(onward.map) or nil
    for name, member in pairs(crew.members) do
        if member.elsewhere == nil then
            local order         = crew.orders[name]
            local steps         = way.near[member.y * crew.field.width + member.x]
            local struck, tempo = member.struck or 0, crew.tempo
            if land ~= nil then
                struck, tempo = M.bear(crew, member, land.damage), land.period
            end
            local alone = tempo ~= nil and struck * #field.DX * (crew.pace * count // tempo + 1) or 0
            local quell = alone
            if name == crew.lead and tempo ~= nil and order.snare ~= nil and (member.ready[order.snare.spell] or 0) <= crew.now then
                quell = struck * #field.DX * crew.beat / tempo
            elseif name == crew.lead and tempo ~= nil and order.stun ~= nil then
                quell = struck * #field.DX * (#field.DX + 1) / 2 * crew.beat / tempo
            end
            local tended   = order.steady ~= nil and order.legs ~= "engage" and name ~= crew.lead
            local foot     = tempo ~= nil and struck * #field.DX * (crew.beat // tempo + 1) or 0
            local least    = math.min(name == crew.lead and alone or foot, name == crew.lead and quell or foot, member.max_hp - (fill or 0))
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

function M.lured(crew, mob, me, damage)
    if mob.aims == me.name or M.aggro(crew, mob.oid) == me.name then
        return false
    end
    local mine = ((mob.dealt or {})[me.name] or 0) + M.amount(damage, me, mob)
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

function M.aim(crew)
    local map     = crew.field
    local members = crew.members
    for _, mob in pairs(crew.mobs) do
        local dealt     = mob.dealt
        local top, most = nil, 0
        if dealt ~= nil then
            for name, member in pairs(members) do
                local amount = state.present(member) and dealt[name] or 0
                if amount > most or (amount == most and amount > 0 and name < top) then
                    top, most = name, amount
                end
            end
        end
        local odds, total = nil, 0
        local rivals      = 0
        if top ~= nil then
            odds = {}
            local lead = crew.members[top]
            local held = abs(lead.x - mob.x) + abs(lead.y - mob.y) == 1 and combat.switch.melee or combat.switch.ranged
            for name, amount in pairs(dealt) do
                local member = crew.members[name]
                if member ~= nil and state.present(member) and (name == top or most <= amount * held) then
                    odds[name] = amount
                    total      = total + amount
                    rivals     = name ~= top and rivals + 1 or rivals
                end
            end
        else
            if danger.comes(mob) then
                odds = {}
                for name, member in pairs(members) do
                    if state.present(member) then
                        odds[name] = 1 / math.max(1, abs(member.x - mob.x) + abs(member.y - mob.y))
                        total      = total + odds[name]
                    end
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
        local target = mob.aims and crew.members[mob.aims] or nil
        mob.blocked  = false
        if target ~= nil and abs(target.x - mob.x) + abs(target.y - mob.y) > 1 then
            mob.blocked = true
            for step = 1, #field.DX do
                local toward = (target.x - mob.x) * field.DX[step] + (target.y - mob.y) * field.DY[step] > 0
                if toward and field.walk(map, mob.x, mob.y, step) ~= nil and crew.taken[(mob.y + field.DY[step]) * map.width + mob.x + field.DX[step]] == nil then
                    mob.blocked = false
                end
            end
        end
    end
end

function M.drive(crew, lead, reach, way)
    local map    = crew.field
    local inside = {}
    for _, mob in pairs(crew.mobs) do
        if abs(mob.x - lead.x) <= reach.x and abs(mob.y - lead.y) <= reach.y then
            inside[#inside + 1] = mob
        end
    end
    local here              = way ~= nil and way.steps[lead.y * map.width + lead.x] or nil
    local best, ahead, most = nil, false, #inside
    local rise, top         = nil, #inside
    for direction = 1, 4 do
        local tx, ty, key = field.walk(map, lead.x, lead.y, direction)
        local kept        = tx ~= nil and crew.taken[key] == nil
        for _, mob in ipairs(inside) do
            kept = kept and abs(mob.x - tx) <= reach.x and abs(mob.y - ty) <= reach.y
        end
        local free = false
        for side = 1, 4 do
            local sx, sy, near = field.walk(map, tx or 0, ty or 0, side)
            free               = free or (kept and sx ~= nil and crew.taken[near] == nil and (sx ~= lead.x or sy ~= lead.y))
        end
        if kept and free then
            local count = 0
            for _, mob in pairs(crew.mobs) do
                count = count + ((abs(mob.x - tx) <= reach.x and abs(mob.y - ty) <= reach.y) and 1 or 0)
            end
            local forward = here ~= nil and (way.steps[key] or math.huge) < here
            if count > top then
                rise, top = direction, count
            end
            if (forward or count > #inside) and (best == nil or (forward and ahead == false) or (forward == ahead and count > most)) then
                best, ahead, most = direction, forward, count
            end
        end
    end
    return best, rise
end

local function fired(crew)
    for _, heard in pairs(crew.heard or {}) do
        if heard.firing == true then
            return true
        end
    end
    return false
end

function M.blast(crew)
    local now                      = crew.now
    local heard                    = crew.heard or {}
    local plan, owner, lead, order = nil, nil, nil, nil
    local support                  = 0
    local turned, locked           = 0, false
    crew.saving                    = nil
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
    local function rank(name)
        if (name == crew.blaster and crew.blast ~= nil) or (heard[name] or {}).herding == true then
            return 0
        end
        return 1
    end
    table.sort(names, function(a, b)
        if rank(a) ~= rank(b) then
            return rank(a) < rank(b)
        end
        return a < b
    end)
    crew.armed = crew.armed or {}
    for _, name in ipairs(names) do
        local member, own = crew.members[name], crew.orders[name]
        local surge       = own.surge or { mp = 0 }
        local primed      = surge.spell == nil or (member.buffs[surge.spell] or 0) > now or (member.ready[surge.spell] or 0) <= now
        for _, blast in ipairs(own.blasts) do
            local wait = (member.ready[blast.spell] or 0) - now
            local key  = name .. ":" .. blast.spell
            if crew.armed[key] == true and wait > 0 then
                crew.landed = now
            end
            crew.armed[key] = wait <= 0
            if state.present(member) and (blast.physical ~= true or swell or crew.aural == false) then
                crew.saving   = (crew.saving == nil or wait < crew.saving) and wait or crew.saving
                local begun   = crew.blast ~= nil and crew.blaster == name and crew.blast.spell == blast.spell
                local salve   = own.steady
                local turn    = member.ready[blast.spell] or 0
                local backing = own.cure + (salve ~= nil and member.mp >= salve.mp and salve.hp / crew.beat or 0)
                local aided   = blast.physical ~= true or crew.aural == false or crew.aura ~= nil or crew.auror ~= nil
                local fueled  = begun or member.mp >= blast.mp + surge.mp
                local backed  = (own.bereft ~= true or salve ~= nil) and backing > 0
                local calm    = crew.advance ~= true and crew.leaving == nil and next(crew.rising) == nil
                if wait <= 0 and primed and aided and fueled and backed and next(crew.mobs) ~= nil and calm and
                    (plan == nil or (owner ~= name and locked == false and turn < turned)) then
                    plan, owner, lead, order, support = blast, name, member, own, backing
                    turned, locked                    = turn, rank(name) == 0
                end
                pcall(function()
                    local said  = string.format("ready=%s primed=%s aided=%s fueled=%s backed=%s mobs=%s calm=%s", tostring(wait <= 0), tostring(primed), tostring(aided),
                        tostring(fueled),
                        tostring(backed), tostring(next(crew.mobs) ~= nil), tostring(calm))
                    crew.barred = crew.barred or {}
                    if crew.barred[key] ~= said then
                        crew.barred[key] = said
                        log("debug", string.format("[crew:blast] self=%s bot=%s spell=%s gate %s", tostring(crew.self), name, blast.spell, said))
                    end
                end)
            end
        end
    end
    if plan == nil then
        if crew.blast ~= nil then
            pcall(function() log("debug", string.format("[crew:blast] self=%s bot=%s spell=%s end=noplan", tostring(crew.self), tostring(crew.blaster), crew.blast.spell)) end)
        end
        crew.blast, crew.blaster, crew.firing = nil, nil, fired(crew)
        return
    end
    local kept = crew.blast
    if kept == nil or kept.spell ~= plan.spell or crew.blaster ~= owner then
        kept = { spell = plan.spell, mp = plan.mp, reach = plan.reach, since = now, physical = plan.physical, drain = plan.drain }
        kept.follow = crew.landed ~= nil and now - crew.landed <= crew.pace and crew.landed or nil
    end
    crew.blaster              = owner
    local held, loose, coming = 0, 0, {}
    local seen                = 0
    for _, mob in pairs(crew.mobs) do
        local dx, dy = abs(mob.x - lead.x), abs(mob.y - lead.y)
        if dx <= combat.sight.x and dy <= combat.sight.y then
            seen = seen + 1
        end
        if dx <= plan.reach.x and dy <= plan.reach.y then
            held = held + 1
        elseif M.aggro(crew, mob.oid) == owner and (mob.aims == nil or mob.aims == owner) then
            coming[#coming + 1] = math.max(dx - plan.reach.x, dy - plan.reach.y) * mob.period
        end
        if M.aggro(crew, mob.oid) == nil and dx <= combat.sight.x and dy <= combat.sight.y and field.sees(crew.field, lead.x, lead.y, mob.x, mob.y) then
            loose = loose + 1
        end
    end
    crew.scouted         = crew.scouted or {}
    local goal, age, gap = nil, nil, nil
    for index, post in ipairs(field.posts(crew.field)) do
        local apart = abs(post.x - lead.x) + abs(post.y - lead.y)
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
    local width   = crew.field.width
    local here    = lead.y * width + lead.x
    local arrived = way == nil and goal == nil and loose == 0
    if way ~= nil then
        arrived = (way.steps[here] or math.huge) <= 1
    end
    kept.way             = way
    kept.step, kept.rise = M.drive(crew, lead, plan.reach, way)
    local patience       = math.max(crew.beat, (lead.max_hp // 2) / support)
    local shut           = true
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
    local peaked  = way ~= nil and held > 0 and #coming == 0 and loose == 0 and kept.rise == nil
    if kept.follow ~= nil and now - kept.follow >= crew.pace then
        kept.fire   = held >= least or kept.fire
        kept.follow = nil
    end
    local fire = kept.follow == nil and (kept.fire == true or arrived or trapped or stalled or peaked or now - kept.since >= plan.delay)
    if (fire and held + (trapped and 0 or #coming) < least) or (fire == false and seen < least) then
        pcall(function()
            if crew.blast == nil then return end
            log("debug",
                string.format("[crew:blast] self=%s bot=%s spell=%s end=few held=%d coming=%d seen=%d least=%.0f fire=%s", tostring(crew.self), owner, plan.spell, held, #coming,
                    seen, least, tostring(fire)))
        end)
        crew.blast, crew.blaster, crew.firing = nil, nil, fired(crew)
        return
    end
    kept.held  = held
    kept.fire  = fire
    kept.heal  = nil
    local lack = lead.max_hp - lead.hp
    if kept.fire == true and held > 0 and lack > support * crew.beat then
        local harm = 0
        for _, mob in pairs(crew.mobs) do
            if field.beside(mob, lead) then
                harm = harm + order.blow / mob.period
            end
        end
        local net = support - harm
        if net > 0 then
            local strike      = order.strike
            local full        = { hp = lead.max_hp, mp = lead.mp, x = lead.x, y = lead.y }
            local most, dealt = 0, 0
            for _, mob in pairs(crew.mobs) do
                if abs(mob.x - lead.x) <= plan.reach.x and abs(mob.y - lead.y) <= plan.reach.y then
                    most  = most + M.amount(plan.damage, full, mob)
                    dealt = dealt + M.amount(plan.damage, lead, mob)
                end
            end
            local gain = net * (most - dealt) / lack
            local loss = support * (strike ~= nil and strike.rate or 0) + dealt / plan.delay
            kept.due   = kept.due or now + lack / net
            kept.heal  = gain > loss and now < kept.due
        end
    end
    pcall(function()
        local said = string.format("held=%d peak=%d coming=%d first=%.0f patience=%.0f ripe=%s fire=%s heal=%s trapped=%s stalled=%s loose=%d seen=%d least=%.0f", held, kept.peak,
            #coming,
            coming[1] or -1, patience, tostring(ripe), tostring(kept.fire), tostring(kept.heal), tostring(trapped), tostring(stalled), loose, seen, least)
        if kept.said ~= said then
            kept.said = said
            log("debug",
                string.format("[crew:blast] self=%s bot=%s spell=%s at=%.0f,%.0f hp=%.0f mp=%.0f age=%.0f %s", tostring(crew.self), lead.name, plan.spell, lead.x, lead.y, lead.hp,
                    lead.mp, now - kept.since, said))
        end
    end)
    kept.ripe   = ripe
    crew.blast  = kept
    crew.firing = kept.fire
    local told  = heard[owner]
    if told ~= nil then
        crew.firing = told.firing
    end
    if kept.fire ~= true then
        crew.goal = goal
    end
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
    if next(crew.mobs) ~= nil then
        crew.fought = (crew.fought or 0) + crew.now - (crew.looked or crew.now)
    end
    crew.looked = crew.now
    crew.harm   = crew.harm or 0
    local blow  = 0
    for _, mob in pairs(crew.mobs) do
        if mob.seen ~= nil and mob.hp < mob.seen then
            crew.harm = crew.harm + mob.seen - mob.hp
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
    local swell = 0
    for _, name in ipairs(crew.roster) do
        local healer, aura = crew.members[name], crew.orders[name].aura
        if aura ~= nil and healer.dead ~= true and (healer.buffs[aura.spell] or 0) > crew.now and aura.rate > swell then
            swell = aura.rate
        end
    end
    blow = blow * (1000 + swell) // 1000
    for name, member in pairs(crew.members) do
        local order   = crew.orders[name] or {}
        local reserve = 2 * M.bear(crew, member, blow)
        order.reserve = reserve
        order.blow    = reserve // 2
        order.swings  = order.strike ~= nil or order.cloak ~= nil or (order.close ~= false and (order.steady == nil or (member.swing or 0) > 0))
        member.struck = math.max(member.struck or 0, order.blow)
        local mend    = 0
        local most    = 0
        local living  = 0
        for _, other in ipairs(crew.menders) do
            local healer, plan = crew.members[other], crew.orders[other]
            if other ~= name and healer.elsewhere == nil and healer.dead ~= true then
                living = living + 1
            end
            if other ~= name and state.present(healer) and healer.mp >= plan.steady.mp and field.sees(crew.field, healer.x, healer.y, member.x, member.y) then
                local rate = plan.steady.hp / crew.beat
                mend       = mend + rate
                most       = rate > most and rate or most
            end
        end
        order.mend    = mend - most
        order.cure    = mend
        order.sustain = -1
        order.bereft  = living == 0 and M.backed(crew, name)
        local pressed = 0
        local awake   = 0
        local period  = nil
        for _, mob in pairs(crew.mobs) do
            if field.beside(mob, member) then
                pressed = pressed + 1
                awake   = awake + ((mob.still or 0) <= crew.now and 1 or 0)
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
        local shield   = order.guard ~= nil and math.max((member.buffs[order.guard.spell] or 0) - crew.now, 0) or 0
        member.pressed = pressed
        member.slack   = member.hp > reserve
        member.verge   = nil
        member.owed    = nil
        if pressed > 0 then
            local lasting = M.lasts(crew, member, order, member.hp, member.facing)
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
            member.owed = M.owed(crew, member, order, shield)
            if member.owed ~= nil then
                last         = member.owed.by - crew.now
                member.verge = last
            end
        end
        local wards = order.steady ~= nil or order.guard ~= nil
        member.fend = wards and next(crew.mobs) ~= nil and M.fend(crew, member, order) or nil
        member.due  = wards and M.due(crew, member, order, pressed) or nil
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
        if safe == false and member.hp <= order.blow and shield == 0 and (awake > 0 or (pressed == 0 and order.swings)) then
            member.peril = 0
        elseif safe == false and last < window then
            member.peril = last
        elseif safe == false and wards and member.hp <= reserve then
            member.peril = window + shield
        elseif name == crew.lead then
            member.peril = window + 1
        else
            member.peril = window + 2 + member.hp / member.max_hp
        end
        if order.strike ~= nil then
            order.strike.floor = 2 * reserve
        end
        order.brawl = nil
        if name == crew.lead and period ~= nil and M.backed(crew, name) and order.bereft ~= true then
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
            local crisis = pressed * order.blow / period > order.cure and member.peril < window
            order.brawl  = gain > cost and crisis == false
        end
    end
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
    crew.firer   = crew.keeper or crew.auror
    local holder = crew.burst ~= nil and crew.members[crew.burst] or nil
    local order  = holder ~= nil and crew.orders[crew.burst] or nil
    if holder == nil or holder.dead == true or order.burst == nil or (holder.ready[order.burst.spell] or 0) > crew.now then
        crew.burst = nil
        for _, name in ipairs(crew.roster) do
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

function M.idle(crew, member, pile)
    local map, order = crew.field, crew.orders[member.name]
    local trail      = crew.trails ~= nil and crew.trails[pile.oid] or nil
    local left       = trail ~= nil and trail.steps[member.y * map.width + member.x] or nil
    if left == nil or left > crew.horizon then
        return left
    end
    local swings = order == nil or order.swings == true
    local function apart(x, y)
        local least = nil
        for _, mob in pairs(crew.mobs) do
            if M.hunted(crew, mob) then
                local gap = abs(mob.x - x) + abs(mob.y - y) - 1
                if swings == false then
                    gap = (abs(mob.x - x) <= combat.sight.x and abs(mob.y - y) <= combat.sight.y and field.sees(map, x, y, mob.x, mob.y)) and 0 or 1
                end
                least = least == nil and gap or math.min(least, gap)
            end
        end
        return least
    end
    local function strikes(x, y)
        return apart(x, y) == 0
    end
    local away = apart(member.x, member.y)
    if away == nil or (swings == false and away > 0) then
        return 0
    end
    local x, y = member.x, member.y
    local idle = (swings and apart(pile.x, pile.y) or 0) - away
    while left > 0 do
        local nx, ny = along(map, trail, x, y, left)
        if nx == nil then
            return idle + left
        end
        x, y, left = nx, ny, left - 1
        idle       = idle + (strikes(x, y) and 0 or 1)
    end
    return math.max(idle, 0)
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
        if fetch(pile) == nil or M.strays(crew, member, pile) then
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

function M.strays(crew, member, pile)
    if pile.own == true then
        return false
    end
    local trail = crew.trails[pile.oid]
    if trail == nil or trail.x ~= pile.x or trail.y ~= pile.y then
        trail                 = { x = pile.x, y = pile.y, steps = field.flow(crew.field, pile.x, pile.y) }
        crew.trails[pile.oid] = trail
    end
    local width = crew.field.width
    if (trail.steps[member.y * width + member.x] or math.huge) > combat.sight.x + combat.sight.y then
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
    if foes > 0 and M.strays(crew, member, pile) then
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
        local perch = state.present(member) and (crew.self == nil or crew.self == name) and M.perch(crew, member, order) or nil
        if perch == nil then
            member.perch = nil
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
            if perch ~= nil then
                order.modes[#order.modes + 1] = "perch"
            end
            order.modes[#order.modes + 1] = order.legs
        end
        order.kind = member.dead == true and "rise" or order.modes[1]
    end
end

function M.stance(crew)
    local lead  = crew.lead ~= nil and crew.members[crew.lead] or nil
    local plan  = lead ~= nil and crew.orders[lead.name] or nil
    local key   = { tostring(crew.field), tostring(crew.tempo ~= nil) }
    local names = {}
    for name, member in pairs(crew.members) do
        names[#names + 1] = name
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local member = crew.members[name]
        key[#key + 1] = name .. (state.present(member) and "+" or "-")
    end
    key = table.concat(key, ",")
    if key == crew.stanced or plan == nil or crew.tempo == nil then
        return
    end
    crew.stanced = key
    local fuel   = plan.strike ~= nil and plan.strike.rate or 0
    local spare  = math.max(0, (plan.cure or 0) - plan.blow / crew.tempo)
    for _, name in ipairs(names) do
        local order, member = crew.orders[name], crew.members[name]
        if name ~= lead.name and order ~= nil and order.strike ~= nil and order.steady ~= nil and state.present(member) and melee(member, order) then
            local taken = order.blow / crew.tempo
            local cost  = math.max(0, taken - spare) * fuel
            order.legs  = crew.bents[name].near > cost and "engage" or "follow"
            spare       = order.legs == "engage" and math.max(0, spare - taken) or spare
        end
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
    M.stance(crew)
    M.rooms(crew)
    M.command(crew)
    M.orders(crew)
end

return M
