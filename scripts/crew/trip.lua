local balance  = require("crew.data.balance")
local combat   = require("crew.data.combat")
local counter  = require("crew.counter")
local errand   = require("crew.errand")
local hunting  = require("crew.data.hunting")
local items    = require("crew.data.items")
local job      = require("crew.data.job")
local list     = require("crew.orders")
local state    = require("crew.state")
local teleport = require("crew.data.teleport")
local field    = require("crew.field")
local bankers  = require("crew.data.market").bankers
local menders  = require("crew.data.market").menders
local magic    = require("crew.data.spells")
local tactics  = require("crew.tactics")
local hands    = require("crew.hands")
local passages = require("crew.data.passage")
local road     = require("crew.road")
local traffic  = require("crew.traffic")

local M = {}

M.given  = {}
M.traded = {}
M.queues = {}
M.waits  = {
    gathered = function(brain, bot)
        return require("crew.online").gathered(brain, bot)
    end,
}
M.balked = {}
M.towns  = {}
M.issued = {}

function M.click(oid)
    return require("integration.protocol").click(oid)
end
M.pace = state.new().pace

local floors, fields = {}, {}
for _, bundle in ipairs(hunting.bundles) do
    for _, floor in ipairs(bundle.floors) do
        if floors[floor.map] == nil then
            floors[floor.map]   = true
            fields[#fields + 1] = floor.map
        end
    end
end
M.floors = floors
M.fields = fields

function M.detour(danger)
    danger = danger or {}
    return {
        closed = {},
        avoid = {},
        threats = danger.threats or {},
        braved = {},
        perilous = danger.perilous or {},
        shunned = danger.shunned or {},
        passages = danger.passages == true,
        refused = 0,
        threatens = danger.menaces or {},
        menaces = {},
        bounced = {},
        waited = {},
        spent = {},
        idle = {},
        absent = {},
        fatal = {},
        jumps = {},
        sight = combat.sight
    }
end

function M.jumps(known, mp, room, held, nation, pace, ghost, last)
    local cost  = math.ceil(combat.transfer / pace)
    local found = {}
    held        = ghost == true and {} or held
    for _, spell in ipairs(teleport.spells) do
        local short = (spell.mp or 0) - mp
        local fuel  = nil
        for name, count in pairs(short > 0 and held or {}) do
            local item = items[name]
            if count > 0 and type(item) == "table" and (item.hp or 0) <= 0 and math.min(item.mp or 0, room) >= short and (fuel == nil or name < fuel) then
                fuel = name
            end
        end
        if (spell.ghost == true) == (ghost == true) and known[spell.name] ~= nil and (short <= 0 or fuel ~= nil) then
            found[#found + 1] = {
                spell = spell.name,
                via = spell.via,
                to = spell.returns and teleport.returns[nation] or spell.to,
                inputs = spell.inputs,
                cost = cost,
                fuel = fuel
            }
        end
    end
    local kept = last == true and 0 or 1
    for _, spell in ipairs(teleport.spells) do
        if spell.returns == true and known[spell.name] ~= nil then
            kept = 0
        end
    end
    for _, item in ipairs(teleport.items) do
        if (held[item.name] or 0) > (item.returns == true and kept or 0) then
            found[#found + 1] = { item = item.name, via = item.via, to = item.returns and teleport.returns[nation] or item.to, inputs = item.inputs, cost = cost }
        end
    end
    return found
end

function M.leap(jumps, found, spent)
    local best = nil
    for _, option in ipairs(found.options or {}) do
        local jump = jumps[option.index]
        if jump ~= nil and spent[jump.spell or jump.item] == nil and (found.walk == nil or option.cost < found.walk) and (best == nil or option.cost < best.cost) then
            best = option
        end
    end
    return best
end

function M.react(detour, event, final)
    if event.type == "ARRIVED" then
        return "arrived"
    end
    if event.type == "HOPPED" then
        detour.spent, detour.idle, detour.absent = {}, {}, {}
        return "on"
    end
    if event.type == "JUMPED" then
        detour.landed = event.detail
        return "on"
    end
    if event.type == "HURT" then
        return "on"
    end
    if event.type == "LEAP_FAILED" then
        detour.spent[event.detail] = true
        return "on"
    end
    if event.type == "OCCUPIED" then
        local key = string.format("%d:%d:%d", event.map, event.x, event.y)
        for _, tile in ipairs(detour.avoid) do
            if tile.map == event.map and tile.x == event.x and tile.y == event.y then
                if detour.waited[key] == true then
                    return "stop"
                end
                detour.waited[key] = true
                detour.avoid       = {}
                return "wait"
            end
        end
        table.insert(detour.avoid, { map = event.map, x = event.x, y = event.y, oid = event.detail == "MOB" and event.oid or nil })
        return "on"
    end
    if event.type == "BOUNCED" and detour.bounced[event.dest] == nil then
        detour.bounced[event.dest] = true
        table.insert(detour.shunned, event.dest)
        return "on"
    end
    if event.type == "DENIED" or (event.type == "BLOCKED" and final == false) then
        table.insert(detour.closed, { map = event.map, x = event.x, y = event.y })
        return "on"
    end
    return "stop"
end

local function carried(bot)
    local held = {}
    for name, item in pairs(items) do
        if type(item) == "table" and (item.mp or 0) > 0 then
            held[name] = bot:item_count(name) or 0
        end
    end
    for _, item in ipairs(teleport.items) do
        held[item.name] = bot:item_count(item.name) or 0
    end
    return held
end

function M.commute(brain, bot, crew)
    local seen  = brain:observe(bot)
    local known = {}
    for _, learned in ipairs(seen.spells or {}) do
        known[learned.name] = true
    end
    local mine  = require("crew.post").posted[bot:name()]
    local here  = bot:position()
    local tolls = {}
    local step  = ((seen.pace or {}).step or combat.walk) / 1000
    for id, mob in pairs(crew ~= nil and hunting.mobs or {}) do
        tolls[id] = require("crew.yield").toll(crew, mob, step)
    end
    return brain:distances(bot,
        {
            closed = {},
            avoid = {},
            perilous = {},
            shunned = {},
            passages = mine ~= nil and mine.self.passes == true,
            tolls = tolls,
            jumps = M.jumps(known, seen.mp or 0, (seen.max_mp or 0) - (seen.mp or 0), carried(bot), seen.nation,
                combat.walk, seen.ghost)
        },
        { map = bot:map(), x = here[1], y = here[2], level = seen.level })
end

function M.ways(brain, bot, members, perils)
    local found = {}
    for index, member in ipairs(members) do
        local self, world, known = member.self, member.world, {}
        for _, learned in ipairs(member.spells or {}) do
            known[learned.name] = true
        end
        local perilous = perils[index] or {}
        local jumps    = M.jumps(known, self.max_mp or 0, 0, {}, self.nation, combat.walk, self.ghost)
        if self.means == true and self.ghost ~= true then
            jumps[#jumps + 1] = { via = "RANDOM", to = teleport.returns[self.nation], cost = math.ceil(combat.transfer / combat.walk) }
        end
        local key = { world.map, brain:region(world.map, world.x, world.y), self.level, tostring(self.nation), tostring(self.means), tostring(self.passes), table.concat(perilous, ",") }
        for _, jump in ipairs(jumps) do
            key[#key + 1] = jump.spell
        end
        local sign  = table.concat(key, "|")
        found[sign] = found[sign] or
            brain:distances(bot, { closed = {}, avoid = {}, perilous = perilous, shunned = {}, passages = self.passes == true, tolls = {}, jumps = jumps },
                { map = world.map, x = world.x, y = world.y, level = self.level })
    end
    return found
end

local function leap(brain, bot, destination, detour)
    local seen  = brain:observe(bot)
    local known = {}
    for _, learned in ipairs(seen.spells or {}) do
        known[learned.name] = true
    end
    local landed             = detour.landed
    detour.landed            = nil
    detour.leap, detour.side = nil, nil
    detour.jumps             = M.jumps(known, seen.mp or 0, (seen.max_mp or 0) - (seen.mp or 0), carried(bot), seen.nation, combat.walk, seen.ghost)
    if #detour.jumps == 0 then
        return
    end
    local here  = bot:position()
    local found = brain:leaps(bot, destination, detour, { map = bot:map(), x = here[1], y = here[2], level = seen.level })
    if landed ~= nil and found ~= nil and found.walk == nil then
        detour.spent[landed] = true
    end
    local best = found ~= nil and M.leap(detour.jumps, found, detour.spent) or nil
    if best == nil then
        return
    end
    local jump               = detour.jumps[best.index]
    detour.leap, detour.side = best.index, best.side
    if jump.fuel ~= nil then
        brain:use(bot, jump.fuel)
    end
end

function M.vacate(detour, mobs)
    local standing = {}
    for _, mob in ipairs(mobs) do
        standing[mob.oid] = mob
    end
    for _, field in ipairs({ "avoid", "closed" }) do
        local kept = {}
        for _, tile in ipairs(detour[field]) do
            local mob = tile.oid ~= nil and standing[tile.oid] or nil
            if tile.oid == nil or (mob ~= nil and mob.x == tile.x and mob.y == tile.y) then
                kept[#kept + 1] = tile
            end
        end
        detour[field] = kept
    end
end

local function trial(detour, closed, avoid)
    return { closed = closed or detour.closed, avoid = avoid or detour.avoid, perilous = detour.perilous, shunned = detour.shunned, bounced = detour.bounced, passages = detour.passages }
end

local function turned(brain, bot, destination, detour, event)
    if event.detail ~= "CHARACTER" or destination.x ~= nil or event.gx == nil or brain:warp_at(event.map, event.gx, event.gy) ~= true then
        return false
    end
    local gate   = { map = event.map, x = event.gx, y = event.gy, by = event.oid }
    local closed = { gate }
    for _, other in ipairs(detour.closed) do
        if other.map == gate.map and other.x == gate.x and other.y == gate.y then
            return false
        end
        closed[#closed + 1] = other
    end
    if brain:route(bot, destination, trial(detour, closed)) == nil then
        return false
    end
    table.insert(detour.closed, gate)
    return true
end

local function round(brain, bot, destination, detour, event)
    local avoid = { { map = event.map, x = event.x, y = event.y } }
    for _, tile in ipairs(detour.avoid) do
        if tile.map == event.map and tile.x == event.x and tile.y == event.y then
            return false
        end
        avoid[#avoid + 1] = tile
    end
    return brain:route(bot, destination, trial(detour, nil, avoid)) ~= nil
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
    local closed = { { map = event.map, x = event.gx, y = event.gy } }
    for _, gate in ipairs(detour.closed) do
        closed[#closed + 1] = gate
    end
    local base  = brain:route(bot, destination, detour)
    local other = brain:route(bot, destination, trial(detour, closed))
    if base == nil then
        return 0
    elseif other == nil then
        return base.cost * M.pace
    else
        return math.max(0, other.cost - base.cost) * M.pace
    end
end

function M.vault(brain, bot, destination, detour, event)
    local slot = nil
    for _, learned in ipairs(brain:observe(bot).spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "AMBUSH" then
            slot = learned.slot
        end
    end
    if slot == nil then
        return false
    end
    local here     = bot:position()
    local tried    = string.format("%d:%d:%d:%d:%d", event.map, here[1], here[2], event.x, event.y)
    detour.vaulted = detour.vaulted or {}
    if detour.vaulted[tried] == true then
        return false
    end
    local face = field.toward(here[1], here[2], event.x, event.y)
    local grid = brain:grid(event.map)
    local gx   = destination.map == event.map and destination.x or event.gx
    local gy   = destination.map == event.map and destination.y or event.gy
    if grid == nil or gx == nil or math.abs(event.x - here[1]) + math.abs(event.y - here[2]) ~= 1 then
        return false
    end
    local taken = {}
    for _, mob in ipairs(brain:mobs(bot)) do
        taken[mob.x .. "," .. mob.y] = true
    end
    for _, tile in ipairs(brain:occupied(bot)) do
        taken[tile.x .. "," .. tile.y] = true
    end
    for _, turn in ipairs({ 0, 3, 1 }) do
        local side   = (face - 1 + turn) % #field.DX + 1
        local tx, ty = event.x + field.DX[side], event.y + field.DY[side]
        local index  = ty * grid.width + tx + 1
        if tx >= 0 and ty >= 0 and tx < grid.width and ty < grid.height and grid.blocked:byte(index) == 0 and taken[tx .. "," .. ty] == nil then
            if grid.warped:byte(index) ~= 0 or math.abs(gx - tx) + math.abs(gy - ty) >= math.abs(gx - here[1]) + math.abs(gy - here[2]) then
                return false
            end
            detour.vaulted[tried] = true
            brain:face(bot, event.x, event.y)
            brain:cast(bot, slot)
            log("debug", string.format("[crew:trip] bot=%s vaults %.0f at map=%.0f %.0f,%.0f to %.0f,%.0f", bot:name(), event.oid or 0, event.map, event.x, event.y, tx, ty))
            return true
        end
    end
    return false
end

function M.blocked(brain, bot, destination, detour, event, since)
    if M.vault(brain, bot, destination, detour, event) then
        return true
    elseif turned(brain, bot, destination, detour, event) then
        log("debug", string.format("[crew:trip] bot=%s turns from warp %.0f,%.0f at map=%.0f", bot:name(), event.gx, event.gy, event.map))
        return true
    elseif round(brain, bot, destination, detour, event) then
        return false
    elseif event.detail == "CHARACTER" and destination.traffic == nil and traffic.untangle(brain, bot, destination, event, since) then
        return "planned"
    else
        local wait = patience(brain, bot, destination, detour, event)
        if wait > 0 and M.refuge(brain, bot, destination, detour, wait) then
            return "flees"
        end
        local moved = wait > 0 and brain:watch(bot, event.oid, wait) == true
        log("debug", string.format("[crew:trip] bot=%s blocked by %s %.0f at map=%.0f %.0f,%.0f wait=%.0fms moved=%s", bot:name(), tostring(event.detail), event.oid or 0, event.map,
            event.x, event.y, wait, tostring(moved)))
        return moved
    end
end

function M.outwait(brain, bot, destination, detour)
    for index, gate in ipairs(detour.closed) do
        if gate.by ~= nil then
            local closed = {}
            for other, kept in ipairs(detour.closed) do
                if other ~= index then
                    closed[#closed + 1] = kept
                end
            end
            local route = brain:route(bot, destination, trial(detour, closed))
            local wait  = route ~= nil and route.cost * M.pace or 0
            if wait > 0 and brain:watch(bot, gate.by, wait) == true then
                table.remove(detour.closed, index)
                return true
            end
        end
    end
    return false
end

function M.salve(seen, owned)
    if seen.ghost == true or (seen.max_hp or 0) <= 0 then
        return nil
    end
    local best  = nil
    local cycle = math.max((seen.pace or {}).step or combat.walk, M.pace) + M.pace
    local least = tactics.regained(seen.max_hp, cycle)
    for _, learned in ipairs(seen.spells or {}) do
        local spell = magic.spells[learned.name]
        local mp    = spell ~= nil and (type(spell.mp) == "function" and spell.mp(seen) or spell.mp) or nil
        if spell ~= nil and spell.role == "HEAL" and type(spell.hp) == "number" and type(mp) == "number" and spell.hp > least and mp <= (seen.mp or 0) and (best == nil or spell.hp > best.hp) then
            best = { spell = learned.name, slot = learned.slot, hp = math.min(spell.hp, seen.max_hp) }
        end
    end
    if best ~= nil then
        return best
    end
    for name, item in pairs(items) do
        if (item.hp or 0) > least and (item.mp or 0) <= 0 and owned(name) > 0 and (best == nil or item.hp > best.hp) then
            best = { item = name, hp = math.min(item.hp, seen.max_hp) }
        end
    end
    return best
end

local function salve(brain, bot)
    local found = M.salve(brain:observe(bot), function(name)
        return bot:item_count(name) or 0
    end)
    return found, found ~= nil and brain:observe(bot).max_hp - found.hp or 0
end

function M.menaces(threatens, seen, cure)
    local step   = math.max((seen.pace or {}).step or combat.walk, M.pace)
    local mended = (seen.max_hp or 0) * balance.recovery.hp.rate / balance.recovery.hp.every
    if cure ~= nil and (cure.hp or 0) > 0 then
        mended = math.max(mended, cure.hp / M.pace)
    end
    local found = {}
    for id, threat in pairs(threatens) do
        if mended > 0 and threat.period > 0 then
            found[id] = { lag = threat.period / step, cost = threat.hit / mended / threat.period }
        end
    end
    return found
end

function M.unit(seen, cure)
    return math.max(seen.max_hp * balance.recovery.hp.rate / balance.recovery.hp.every * M.pace, cure ~= nil and cure.hp or 0)
end

local function ahead(brain, bot, seen, destination, detour, unit)
    local here = bot:position()
    if detour.road == nil or detour.road.map ~= bot:map() then
        local function cost(tolls)
            local found = brain:distances(bot,
                { closed = detour.closed, avoid = {}, perilous = detour.perilous, shunned = detour.shunned, passages = detour.passages, tolls = tolls, jumps = detour.jumps },
                { map = bot:map(), x = here[1], y = here[2], level = seen.level }) or {}
            local least = nil
            for _, map in ipairs(destination.maps or { destination.map }) do
                least = found[map] ~= nil and math.min(least or math.huge, found[map]) or least
            end
            return least or 0
        end
        local plain = cost({})
        detour.road = { map = bot:map(), harm = math.max(0, cost(road.tolls(unit)) - plain) * unit, time = math.max(plain, 1) * M.pace }
    end
    return detour.road
end

local function doomed(brain, bot, destination, detour, seen, mobs, at, face, wait)
    local span = M.pace + ((seen.pace or {}).step or combat.walk) + (wait or 0)
    local risk = road.fall(seen, mobs, at, face, span)
    return risk > 0 and risk * ahead(brain, bot, seen, destination, detour, M.unit(seen, nil)).time / span >= 1
end

local function sipped(bot)
    local best = nil
    for name, item in pairs(items) do
        if type(item) == "table" and (item.mp or 0) > 0 and (item.hp or 0) <= 0 and (bot:item_count(name) or 0) > 0 and (best == nil or name < best) then
            best = name
        end
    end
    return best
end

local function mender(spells, mp)
    local best = nil
    for _, learned in ipairs(spells or {}) do
        local spell = magic.spells[learned.name]
        if spell ~= nil and spell.role == "HEAL" and spell.type == "TARGET" and type(spell.hp) == "number" and type(spell.mp) == "number" and spell.mp <= mp and
            (best == nil or spell.hp > best.hp) then
            best = { spell = learned.name, slot = learned.slot, hp = spell.hp, mp = spell.mp }
        end
    end
    return best
end

local function company(brain, bot, seen)
    local found  = {}
    local listed = require("crew.online").names(seen.group)
    for _, entry in ipairs(#listed > 0 and brain:roster(bot, listed) or {}) do
        local profile = type(entry.profile) == "table" and entry.profile or {}
        local own     = type(profile.self) == "table" and profile.self or {}
        if entry.name ~= bot:name() and own.ghost ~= true and (own.max_hp or 0) > 0 then
            local ally        = brain:ally(bot, entry.name)
            found[#found + 1] = {
                name = entry.name,
                oid = ally ~= nil and ally.oid or nil,
                x = ally ~= nil and ally.x or nil,
                y = ally ~= nil and ally.y or nil,
                percent = ally ~= nil and ally.percent or nil,
                hp = ally ~= nil and ally.percent < 100 and own.max_hp * ally.percent // 100 or own.hp or 0,
                max_hp = own.max_hp,
                mp = own.mp or 0,
                max_mp = own.max_mp or 0,
                defense = own.defense,
                buffs = profile.buffs,
                buff_left = profile.buff_left,
                spells = profile.spells
            }
        end
    end
    return found
end

local function need(body, harm)
    return harm > 0 and math.floor(math.min(road.harm(body, harm), body.max_hp - 1)) or 0
end

local function lack(body, heal, reserve)
    return math.max(reserve, body.max_hp - heal.hp)
end

function M.nurse(mates, cure, absent)
    local best, most = nil, cure
    for _, mate in ipairs(mates) do
        local heal = mate.oid ~= nil and mate.hp > 0 and absent[mate.name] == nil and mender(mate.spells, mate.mp) or nil
        if heal ~= nil and heal.hp > most then
            best, most = mate, heal.hp
        end
    end
    return best
end

function M.patient(seen, me, mates, harm, idle, absent, grid)
    local heal = mender(seen.spells, seen.mp or 0)
    if heal == nil or M.nurse(mates, heal.hp, absent) ~= nil then
        return nil
    end
    local crew    = state.new(grid)
    crew.now      = seen.now or 0
    crew.menders  = {}
    local by      = {}
    local healer  = {
        name = me.name,
        x = me.x,
        y = me.y,
        hp = seen.hp,
        max_hp = seen.max_hp,
        mp = seen.mp or 0,
        defense = seen.defense,
        buffs = seen.buffs,
        buff_left = seen.buff_left,
        spells = seen.spells
    }
    local waiting = false
    for _, body in ipairs({ healer, table.unpack(mates) }) do
        local reserve = need(body, harm)
        if body == healer or (body.oid ~= nil and body.hp > 0 and idle[body.name] ~= body.percent and body.hp <= lack(body, heal, reserve)) then
            local member             = state.member(crew, body.name)
            member.x, member.y       = body.x, body.y
            member.hp, member.max_hp = body.hp, body.max_hp
            member.mp, member.max_mp = body.mp, body.max_mp or body.mp
            member.stock             = {}
            member.peril             = body.hp <= reserve and 0 or math.huge
            for _, learned in ipairs(body.spells or {}) do
                member.spells[learned.name] = learned.slot
            end
            local plan             = tactics.kit(member)
            plan.reserve           = reserve
            crew.orders[body.name] = plan
            by[body.name]          = body
            waiting                  = waiting or body ~= healer
        end
    end
    if waiting == false then
        return nil
    end
    local order  = crew.orders[me.name]
    order.steady = heal
    local pick   = hands.salve(crew, crew.members[me.name], order)
    local body   = pick ~= nil and pick.target ~= me.name and by[pick.target] or nil
    return body ~= nil and { spell = heal.spell, slot = heal.slot, gain = heal.hp, mate = body } or nil
end

function M.wards(seen, mates, harm, idle, absent)
    local found, heal = {}, mender(seen.spells, seen.mp or 0)
    local tends       = heal ~= nil and M.nurse(mates, heal.hp, absent) == nil
    for _, mate in ipairs(tends and mates or {}) do
        local limit = lack(mate, heal, need(mate, harm))
        if limit > 0 and mate.hp > limit then
            found[mate.name] = limit * 100 // mate.max_hp
        elseif mate.oid == nil and mate.hp > 0 then
            found[mate.name] = idle[mate.name] == nil and 100 or nil
        end
    end
    return found
end

local function report(brain, bot)
    local last = require("crew.post").posted[bot:name()]
    if last == nil then
        return
    end
    local here = bot:position()
    local seen = brain:observe(bot)
    last.world = { map = bot:map(), x = here[1], y = here[2] }
    last.now   = seen.now
    if last.self ~= nil then
        last.self.hp, last.self.mp, last.self.ghost = seen.hp, seen.mp, seen.ghost
    end
    brain:post(bot, last)
end

function M.trails(at, mate, gate)
    local nears = gate ~= nil and math.abs(gate.x - at[1]) + math.abs(gate.y - at[2]) <= 1
    return nears == false and math.abs(mate.x - at[1]) < combat.sight.x and math.abs(mate.y - at[2]) < combat.sight.y
end

local function stride(brain, bot, destination, detour, seen, cure, mate)
    local at    = bot:position()
    local route = detour.leap == nil and brain:route(bot, destination, detour) or nil
    if route == nil or M.trails(at, mate, (route.path or {})[1]) == false then
        return false
    end
    detour.menaces    = M.menaces(detour.threatens, seen, cure)
    detour.fatal      = M.fatal(brain, bot, destination, detour)
    destination.steps = 1
    brain:walk(bot, destination, detour)
    destination.steps = nil
    local now         = bot:position()
    return now[1] ~= at[1] or now[2] ~= at[2]
end

local function tend(brain, bot, destination, detour, cure, hurt)
    while brain:active(bot) do
        local seen = brain:observe(bot)
        if seen.ghost == true or (seen.max_hp or 0) <= 0 then
            return
        end
        local mobs = brain:mobs(bot)
        if doomed(brain, bot, destination, detour, seen, mobs, bot:position(), seen.facing ~= nil and seen.facing + 1 or nil) then
            return
        end
        local rest  = M.unit(seen, nil)
        local far   = { harm = 0, time = M.pace }
        local mates = company(brain, bot, seen)
        if road.menaced(mobs) or road.parched(seen) or cure ~= nil and seen.hp + cure.hp <= seen.max_hp or #mates > 0 then
            far = ahead(brain, bot, seen, destination, detour, M.unit(seen, cure))
        end
        local act = road.refuel(seen, mobs, bot:position(), M.pace, far, sipped(bot), detour.idle) or
            road.tend(seen, mobs, bot:position(), M.pace, cure, rest, hurt, far, detour.idle)
        local own   = act ~= nil and cure ~= nil and act.spell == cure.spell and act.item == cure.item
        local nurse = own and M.nurse(mates, cure.hp, detour.absent) or nil
        if nurse ~= nil then
            act = seen.hp <= need(seen, far.harm) and { nurse = nurse.name, gain = 0 } or nil
        end
        local at      = bot:position()
        local patient = #mates > 0 and road.siege(seen, mobs, at, M.pace) < (mender(seen.spells, seen.mp or 0) or { hp = 0 }).hp and
            M.patient(seen, { name = bot:name(), x = at[1], y = at[2] }, mates, far.harm, detour.idle, detour.absent, brain:grid(bot:map())) or nil
        if patient ~= nil and (act == nil or own or act.nurse ~= nil) then
            act = patient
        end
        if act == nil then
            return
        end
        log("debug", string.format("[crew:trip] bot=%s tends hp=%.0f mp=%.0f at map=%.0f by %s gain=%.0f ahead=%.0f to=%s", bot:name(), seen.hp, seen.mp or 0, bot:map(),
            act.spell or act.item or act.nurse, act.gain, far.harm, act.mate ~= nil and act.mate.name or "-"))
        if act.mate ~= nil then
            brain:cast(bot, act.slot, act.mate.oid, act.mate.x, act.mate.y)
        elseif act.nurse ~= nil then
            bot:sleep(math.max((seen.pace or {}).step or combat.walk, M.pace))
        elseif act.spell ~= nil then
            brain:cast(bot, act.slot)
        else
            brain:use(bot, act.item)
        end
        if act.mate == nil or stride(brain, bot, destination, detour, seen, cure, act.mate) == false then
            bot:sleep(M.pace)
        end
        local after = brain:observe(bot)
        if act.nurse ~= nil then
            detour.absent[act.nurse] = after.hp <= seen.hp or nil
        elseif act.mate ~= nil then
            local ally                 = brain:ally(bot, act.mate.name)
            detour.idle[act.mate.name] = ally ~= nil and ally.percent == act.mate.percent and ally.percent or nil
        elseif after.hp == seen.hp and after.mp == seen.mp then
            detour.idle[act.spell or act.item] = true
        end
        report(brain, bot)
        hurt = false
        cure = salve(brain, bot)
    end
end

local function exits(bot, detour, seen)
    local known, held = {}, carried(bot)
    for _, spell in ipairs(teleport.spells) do
        for _, learned in ipairs(spell.returns == true and detour.spent[spell.name] == nil and seen.spells or {}) do
            known[learned.name] = learned.name == spell.name or nil
        end
    end
    for _, item in ipairs(teleport.items) do
        if item.returns ~= true or detour.spent[item.name] ~= nil then
            held[item.name] = nil
        end
    end
    return M.jumps(known, seen.mp or 0, (seen.max_mp or 0) - (seen.mp or 0), held, seen.nation, combat.walk, false, true)
end

local function depart(brain, bot, detour)
    local jumps = exits(bot, detour, brain:observe(bot))
    if #jumps == 0 then
        return false
    end
    detour.jumps, detour.leap, detour.side = jumps, 1, nil
    if jumps[1].fuel ~= nil then
        brain:use(bot, jumps[1].fuel)
    end
    return true
end

function M.refuge(brain, bot, destination, detour, wait)
    local seen = brain:observe(bot)
    return doomed(brain, bot, destination, detour, seen, brain:mobs(bot), bot:position(), seen.facing ~= nil and seen.facing + 1 or nil, wait) and
        depart(brain, bot, detour)
end

function M.fatal(brain, bot, destination, detour)
    local seen, mobs, here = brain:observe(bot), brain:mobs(bot), bot:position()
    local found            = {}
    for face = 1, #field.DX do
        local at = { here[1] + field.DX[face], here[2] + field.DY[face] }
        if at[1] >= 0 and at[2] >= 0 and doomed(brain, bot, destination, detour, seen, mobs, at, face) then
            found[#found + 1] = { map = bot:map(), x = at[1], y = at[2] }
        end
    end
    return #found > 0 and #exits(bot, detour, seen) > 0 and found or {}
end

local function serviced(brain, bot)
    local servicing = brain:recall(bot, "servicing")
    return servicing ~= nil and servicing.at or nil
end

function M.shut(brain, bot)
    local kept = brain:recall(bot, "shut")
    return kept ~= nil and kept.at == serviced(brain, bot)
end

function M.passage(brain, bot, detour, event)
    local road = nil
    for _, entry in ipairs(passages) do
        road = entry.map == event.map and road == nil and entry or road
    end
    local npc = road ~= nil and brain:npc(bot, road.name) or nil
    if road ~= nil and npc == nil then
        brain:sync(bot, M.reply)
        npc = brain:npc(bot, road.name)
    end
    local talked = npc ~= nil and brain:talk(bot, M.click(npc.oid), road.answers) or "NO_NPC"
    if talked == "TRANSFERRED" then
        return "stop", { type = "TRANSFERRED", map = event.map, x = event.x, y = event.y }
    end
    brain:sync(bot, M.reply)
    local known = bot:map() == event.map
    for _, map in ipairs(road ~= nil and road.to or {}) do
        known = known or map == bot:map()
    end
    log("debug", string.format("[crew:passage] bot=%s from=%.0f to=%.0f talked=%s known=%s", bot:name(), event.map, bot:map(), tostring(talked), tostring(known)))
    if bot:map() ~= event.map and known then
        return "on", event
    end
    detour.refused = detour.refused + 1
    if known == false or detour.refused > 1 then
        detour.passages = false
        brain:remember(bot, "shut", { at = serviced(brain, bot) })
    end
    return "on", event
end

local function fled(brain, bot, event)
    log("debug", string.format("[crew:trip] bot=%s flees by %s hp=%.0f to map=%.0f", bot:name(), tostring(event.detail), brain:observe(bot).hp or 0, event.map))
    return { type = "FLED", map = event.map, x = event.x, y = event.y }
end

local function flee(brain, bot, destination, detour)
    local event = brain:walk(bot, destination, detour)
    if event.type == "JUMPED" then
        return fled(brain, bot, event), nil
    end
    return nil, M.react(detour, event, destination.x == event.x and destination.y == event.y)
end

function M.go(brain, bot, destination, danger, short, fleeing)
    local detour     = M.detour(danger)
    local since      = brain:observe(bot).now
    local came, at   = nil, bot:map()
    local peak       = brain:observe(bot).hp or 0
    local hurt       = false
    destination.pace = M.pace
    while brain:active(bot) do
        if short ~= nil and short[bot:map()] == true then
            return true, { type = "ARRIVED" }
        end
        if bot:map() ~= at then
            came, at = at, bot:map()
            report(brain, bot)
        end
        M.vacate(detour, brain:mobs(bot))
        leap(brain, bot, destination, detour)
        local cure
        cure, detour.wound = salve(brain, bot)
        tend(brain, bot, destination, detour, cure, hurt)
        local seen     = brain:observe(bot)
        detour.wound   = math.max(detour.wound, seen.ghost ~= true and road.brink(seen, bot:map()) or 0)
        detour.menaces = M.menaces(detour.threatens, seen, cure)
        local mates    = company(brain, bot, seen)
        local harm     = #mates > 0 and ahead(brain, bot, seen, destination, detour, M.unit(seen, cure)).harm or 0
        detour.wards   = M.wards(seen, mates, harm, detour.idle, detour.absent)
        if cure ~= nil and M.nurse(mates, cure.hp, detour.absent) ~= nil then
            detour.wound = math.floor(math.max(need(seen, harm), road.brink(seen, bot:map()), math.min(detour.wound, seen.hp - 1)))
        end
        detour.fatal   = M.fatal(brain, bot, destination, detour)
        local event    = brain:walk(bot, destination, detour)
        local hp       = brain:observe(bot).hp or 0
        local struck   = hp < peak
        peak           = math.max(peak, hp)
        hurt           = event.type == "HURT"
        if cure == nil and struck then
            local seen  = brain:observe(bot)
            local heals = {}
            for _, learned in ipairs(seen.spells or {}) do
                local spell = magic.spells[learned.name]
                if spell ~= nil and spell.role == "HEAL" then
                    heals[#heals + 1] = string.format("%s:%s", learned.name, tostring(type(spell.mp) == "function" and spell.mp(seen) or spell.mp))
                end
            end
            log("debug",
                string.format("[crew:trip] bot=%s struck unmended hp=%.0f/%.0f mp=%.0f/%.0f ghost=%s heals=%s at map=%.0f event=%s", bot:name(), hp, seen.max_hp or 0, seen.mp or 0,
                    seen.max_mp or 0, tostring(seen.ghost), table.concat(heals, ","), bot:map(), tostring(event.type)))
        end
        if event.type == "JUMPED" then
            log("debug", string.format("[crew:trip] bot=%s jumped by %s to map=%.0f %.0f,%.0f", bot:name(), tostring(event.detail), event.map, event.x, event.y))
        end
        if event.type == "FELL" then
            log("debug", string.format("[crew:trip] bot=%s fell on the way at map=%.0f %.0f,%.0f peak=%.0f", bot:name(), event.map, event.x, event.y, peak))
        end
        local verdict = nil
        local met     = event.type == "OCCUPIED" and M.blocked(brain, bot, destination, detour, event, since)
        if met == "planned" then
            return false, { type = "UNTANGLED", map = event.map, x = event.x, y = event.y }
        elseif met == "flees" or (event.type == "DOOMED" and depart(brain, bot, detour)) then
            local gone
            gone, verdict = flee(brain, bot, destination, detour)
            if gone ~= nil then
                return false, gone
            end
        elseif met == true or event.type == "DOOMED" then
            verdict = "on"
        elseif event.type == "PASSAGE" then
            verdict, event = M.passage(brain, bot, detour, event)
        elseif event.type == "NO_ROUTE" and #detour.closed > 0 and M.outwait(brain, bot, destination, detour) then
            verdict = "on"
        else
            verdict = M.react(detour, event, destination.x == event.x and destination.y == event.y)
        end
        if fleeing == nil and struck and came ~= nil and event.type == "OCCUPIED" and event.detail == "MOB" and (verdict == "wait" or verdict == "stop") then
            log("debug", string.format("[crew:trip] bot=%s flees blocked map=%.0f %.0f,%.0f hp=%.0f to map=%.0f", bot:name(), event.map, event.x, event.y, hp, came))
            M.go(brain, bot, { maps = { came } }, danger, nil, true)
            return false, { type = "FLED", map = event.map, x = event.x, y = event.y }
        end
        if verdict == "arrived" then
            return true, event
        elseif verdict == "stop" then
            return false, event
        elseif verdict == "wait" and M.refuge(brain, bot, destination, detour, M.pace) then
            local gone = flee(brain, bot, destination, detour)
            if gone ~= nil then
                return false, gone
            end
        elseif verdict == "wait" then
            bot:sleep(M.pace)
        end
    end
    return false, { type = "INTERRUPTED" }
end

function M.shop(spots, map, x, y)
    local maps, kept    = {}, {}
    local nearest, best = nil, nil
    for _, spot in ipairs(spots) do
        if kept[spot.map] == nil then
            kept[spot.map]  = spot
            maps[#maps + 1] = spot.map
        end
        local apart = math.abs(spot.x - x) + math.abs(spot.y - y)
        if spot.map == map and (best == nil or apart < best) then
            nearest, best = spot, apart
        end
    end
    if nearest ~= nil and math.abs(nearest.x - x) <= combat.sight.x and math.abs(nearest.y - y) <= combat.sight.y then
        return nearest, nil
    elseif nearest ~= nil then
        return nil, { map = nearest.map, x = nearest.x, y = nearest.y, range = math.min(combat.sight.x, combat.sight.y) }
    elseif #maps > 0 then
        return nil, { maps = maps, spots = kept }
    end
    return nil, nil
end

function M.walks(brain, bot, destination, gates, first)
    local name = bot:name()
    local map  = bot:map()
    if M.balked[name] ~= map then
        M.balked[name] = nil
    end
    local maps = destination.maps
    if maps == nil or #maps ~= 1 or maps[1] ~= first or #gates == 0 or floors[map] == true or M.balked[name] == map then
        return false
    end
    for _, gate in ipairs(gates) do
        if gate == map then
            return false
        end
    end
    return brain:observe(bot).ghost ~= true
end

local function known(seen)
    local found = {}
    for _, learned in ipairs(seen.spells or {}) do
        found[learned.name] = true
    end
    return found
end

local grounds = {}
for _, bundle in ipairs(hunting.bundles) do
    grounds[bundle.name] = bundle
end

local function thirsting(bot, seen, learned)
    local course = require("crew.online").plans[bot:name()]
    local bundle = course ~= nil and grounds[course.name] or nil
    if bundle == nil or (course.lap or 0) <= 0 then
        return nil
    end
    return {
        course = course,
        bundle = bundle,
        self = { max_mp = seen.max_mp or 0, max_hp = seen.max_hp or 0, int = seen.int or 0, spells = learned },
        beat = state.new().beat,
        free = (seen.capacity or 0) - (seen.bag or 0)
    }
end

local function brewing(thirst, seen, saving)
    if thirst == nil then
        return nil
    end
    local course = thirst.course
    return function(money, owned)
        local room = thirst.free - require("crew.loot").kinds(thirst.bundle, owned)
        local bare = errand.fuel(seen.max_mp or 0, owned) > 0 and math.min(thirst.free, 1) or 0
        return errand.brew(thirst.self, course.lap, course.money or 0, course.commute or 0, thirst.beat, money, math.max(0, money - saving), math.max(room, bare), owned)
    end
end

local function dregs(thirst, owned)
    if thirst == nil then
        return nil, 0
    end
    local short = require("crew.loot").kinds(thirst.bundle, owned) - thirst.free
    return errand.dregs(thirst.self, thirst.course.lap, thirst.beat, short, owned), short
end

local function town(brain, bot, level, npcs)
    local name, map = bot:name(), bot:map()
    local known     = M.towns[name]
    if known == nil or known.map ~= map or known.level ~= level then
        known         = { map = map, level = level, found = {} }
        M.towns[name] = known
    end
    local key   = table.concat(npcs, ",")
    local found = known.found[key]
    if found == nil then
        local maps = {}
        for _, spot in ipairs(brain:npcs(bot, npcs)) do
            found           = found or spot.map == map
            maps[#maps + 1] = spot.map
        end
        found            = found or (#maps > 0 and brain:route(bot, { maps = maps }, M.detour({ shunned = fields })) ~= nil)
        known.found[key] = found
    end
    return found
end

local function spares(brain, bot, seen)
    local share  = require("crew.share")
    local name   = bot:name()
    local mine   = require("crew.post").posted[name]
    local listed = require("crew.online").names(seen.group)
    if mine == nil or #listed == 0 then
        return {}
    end
    local team = { mine }
    for _, entry in ipairs(brain:roster(bot, listed)) do
        if entry.name ~= name and type(entry.profile) == "table" and entry.profile.self ~= nil then
            team[#team + 1] = entry.profile
        end
    end
    return share.buys(name, team, math.max(0, #share.bottles(brain:inventory(bot)) - 1))
end

local function fare(brain, bot, seen, learned)
    local mended = false
    for name in pairs(learned) do
        mended = mended or (magic.spells[name] or {}).role == "HEAL"
    end
    for name in pairs(require("crew.lesson").coming(brain, bot, seen)) do
        mended = mended or (magic.spells[name] or {}).role == "HEAL"
    end
    for _, entry in ipairs(brain:roster(bot, require("crew.online").names(seen.group))) do
        for _, held in ipairs(type(entry.profile) == "table" and entry.name ~= bot:name() and entry.profile.spells or {}) do
            mended = mended or (magic.spells[held.name] or {}).role == "HEAL"
        end
    end
    if mended then
        return nil, 0, false, 0, nil
    else
        local here = bot:position()
        local walks = {}
        local function far(npcs)
            local key = table.concat(npcs, ",")
            if walks[key] == nil then
                local spot, dest = M.shop(brain:npcs(bot, npcs), bot:map(), here[1], here[2])
                local route      = spot == nil and dest ~= nil and brain:route(bot, dest, nil) or nil
                walks[key]       = spot ~= nil and math.abs(spot.x - here[1]) + math.abs(spot.y - here[2]) or (route ~= nil and (route.cost or 0)) or false
            end
            return walks[key]
        end
        local function sold(npcs)
            return far(npcs) ~= false
        end
        local worth = brain:recall(bot, "worth")
        local function fee(npcs)
            return type(worth) == "number" and (far(npcs) or 0) * M.pace * worth or 0
        end
        local servicing = brain:recall(bot, "servicing")
        local chosen    = servicing ~= nil and servicing.fare or nil
        if chosen == nil then
            local found, heal = errand.fare(seen.max_hp or 0, (seen.money or 0) + errand.takings(brain:inventory(bot)), sold,
                (require("crew.online").plans[bot:name()] or {}).toll or 0, fee)
            chosen            = { name = found, heal = heal }
            if servicing ~= nil then
                servicing.fare = chosen
                brain:remember(bot, "servicing", servicing)
            end
        end
        local toll = (require("crew.online").plans[bot:name()] or {}).toll or 0
        return chosen.name, chosen.name ~= nil and math.ceil(toll / chosen.heal) or 0, true, toll, chosen.name
    end
end

local function kept(brain, bot, seen, learned)
    local keep                            = errand.keep(require("crew.lesson").lessons(require("crew.lesson").school(seen.class, bot:name()), seen.beast), learned, seen.level or 0,
        seen.class == "NONE" and job.offering or nil)
    local food, ration, eats, toll, stock = fare(brain, bot, seen, learned)
    for name, count in pairs(eats and errand.larder(brain:inventory(bot), stock, toll) or {}) do
        keep[name] = (keep[name] or 0) + count
    end
    return keep, food, ration
end

function M.kept(brain, bot, seen)
    return (kept(brain, bot, seen, known(seen)))
end

local function worn(brain, bot, servicing, wear)
    local kept = brain:recall(bot, "wearing") or {}
    if servicing ~= nil and kept.at ~= servicing.at then
        local base = {}
        for name, left in pairs(wear) do
            base[name] = left
        end
        kept = { at = servicing.at, past = kept.base or {}, base = base }
        brain:remember(bot, "wearing", kept)
    end
    return kept.past or {}
end

function M.holds(brain, bot, name)
    local count = bot:item_count(name) or 0
    for _, slot in ipairs(brain:worn(bot)) do
        count = count + (slot.names[1] == name and 1 or 0)
    end
    return count
end

local function plan(brain, bot, seen, tried)
    local servicing = brain:recall(bot, "servicing")
    local given     = M.given[bot:name()]
    local dropped   = given ~= nil and servicing ~= nil and given.at == servicing.at and given.items or {}
    local traded    = M.traded[bot:name()]
    local done      = traded ~= nil and servicing ~= nil and traded.at == servicing.at and traded.items or {}
    local function open(source, name, npcs)
        local key  = source .. ":" .. name
        local owed = math.max(tonumber(done[key]) or 0, tonumber(tried[key]) or 0)
        local shut = source == "buy" and M.holds(brain, bot, name) < owed or source ~= "buy" and (done[key] ~= nil or tried[key] ~= nil)
        return dropped[key] == nil and shut == false and #brain:npcs(bot, npcs) > 0
    end
    local learned = known(seen)
    local function stats(name)
        return brain:item(name)
    end
    local keep, food, ration = kept(brain, bot, seen, learned)
    local wanted, visited    = {}, {}
    local awaited            = require("crew.lesson").awaited(bot)
    local function owned(name)
        return (bot:item_count(name) or 0) + (awaited[name] or 0)
    end
    local thirst         = thirsting(bot, seen, learned)
    local valued         = require("crew.lesson").value(brain, bot)
    local spare, short   = dregs(thirst, owned)
    local stock, takings = errand.goods(brain:inventory(bot), keep, stats, errand.worn(brain:worn(bot), stats, valued), spare, valued), 0
    for _, good in ipairs(stock) do
        if (good.packs == nil or short > 0) and open("sell", good.name, good.npcs) and town(brain, bot, seen.level or 0, good.npcs) then
            takings = takings + good.value
        end
    end
    local heard  = tonumber(brain:recall(bot, "bank"))
    local saved  = open("bank", "draw", bankers) and heard or 0
    local saving = require("crew.lesson").saving(brain, bot, seen)
    local cash   = (seen.money or 0) + takings
    local guard  = (errand.means(learned, owned, seen.mp or 0) == false and errand.guard(learned) or 0) + errand.fuel(seen.max_mp or 0, owned)
    local purse  = math.max(0, cash + saved - saving, math.min(cash + saved, guard))
    local brew   = brewing(thirst, seen, saving)
    local needed = errand.orders(learned, seen.max_mp or 0, owned, cash + saved, seen.capacity or 0, spares(brain, bot, seen), food, ration, true, brew)
    purse        = math.max(0, purse - errand.spent(needed))
    local mend   = nil
    if open("repair", "all", menders) then
        local cost, due = errand.mends(seen.wear or {}, worn(brain, bot, servicing, seen.wear or {}), stats)
        if cost > 0 then
            log("debug", string.format("[crew:mend] bot=%s cost=%.0f due=%s purse=%.0f", bot:name(), cost, tostring(due), purse))
        end
        if cost > 0 and cost <= purse and (due or town(brain, bot, seen.level or 0, menders)) then
            mend  = { npcs = menders, cost = cost }
            purse = purse - cost
        end
    end
    local packed      = setmetatable({ bag = (seen.bag or 0) + errand.slots(needed, owned) }, { __index = seen })
    local lacks, fees = require("crew.lesson").wants(brain, bot, packed, takings + saved - errand.spent(needed))
    purse             = purse - errand.spent(lacks) - fees
    local extras      = errand.extras(learned, owned, purse, needed)
    local spend       = errand.spent(extras) + errand.spent(lacks) + fees + (mend ~= nil and mend.cost or 0)
    local bank        = nil
    if open("bank", "draw", bankers) or open("bank", "deposit", bankers) then
        local draw = heard ~= nil and math.min(saved, math.max(0, spend + saving - cash, guard - cash)) or
            math.max(0, errand.spent(errand.orders(learned, seen.max_mp or 0, owned, math.huge, seen.capacity or 0, nil, food, ration, true, brew)) + saving - cash)
        local kit  = errand.spent(errand.orders(learned, seen.max_mp or 0, function()
            return 0
        end, cash + math.max(saved, draw), seen.capacity or 0, nil, food, ration, true, brew))
        bank       = {
            npcs = bankers,
            draw = open("bank", "draw", bankers) and draw or 0,
            keep = open("bank", "deposit", bankers) and cash + draw - spend > kit + saving and kit + saving + fees or nil
        }
    end
    for _, order in ipairs(extras) do
        if open("buy", order.name, order.npcs) then
            wanted[#wanted + 1]                    = order
            visited[table.concat(order.npcs, ",")] = true
        end
    end
    for _, order in ipairs(lacks) do
        if open("buy", order.name, order.npcs) then
            wanted[#wanted + 1]                    = order
            visited[table.concat(order.npcs, ",")] = true
        end
    end
    local goods = {}
    for _, good in ipairs(stock) do
        if open("sell", good.name, good.npcs) and (visited[table.concat(good.npcs, ",")] == true or ((good.packs == nil or short > 0) and town(brain, bot, seen.level or 0, good.npcs))) then
            goods[#goods + 1] = good
        end
    end
    return errand.plan(goods, wanted, bank, mend)
end

local function seekers(brain, bot)
    local count = 0
    for _, sight in ipairs(brain:prey(bot)) do
        local kind = sight.id ~= nil and hunting.mobs[sight.id] or nil
        if kind == nil or (combat.attacks[kind.attack] or combat.attacks.NONE).seeks then
            count = count + 1
        end
    end
    return count
end

function M.unsupplied(servicing, floor, ghost, grouped, mobs, shops)
    return servicing == nil and floor ~= true and ghost ~= true and grouped == true and mobs == 0 and shops > 0
end

function M.lacking(brain, bot)
    local seen         = brain:observe(bot)
    local shops        = 0
    local idle         = brain:recall(bot, "servicing") == nil and floors[bot:map()] ~= true and seen.ghost ~= true
    local food, ration = fare(brain, bot, seen, known(seen))
    for _, order in ipairs(errand.orders(known(seen), seen.max_mp or 0, function(name)
        return bot:item_count(name) or 0
    end, (seen.money or 0) + (tonumber(brain:recall(bot, "bank")) or 0), seen.capacity or 0, idle and spares(brain, bot, seen) or nil, food, ration)) do
        shops = shops + (#brain:npcs(bot, order.npcs) > 0 and 1 or 0)
    end
    return M.unsupplied(brain:recall(bot, "servicing"), floors[bot:map()], seen.ghost,
        #require("crew.online").names(seen.group) > 0 or require("crew.online").plans[bot:name()] ~= nil, seekers(brain, bot), shops)
end

function M.due(brain, bot)
    if brain:recall(bot, "servicing") == nil or floors[bot:map()] == true or traffic.underway(brain, bot) then
        return false, false
    end
    local seen = brain:observe(bot)
    if seen.ghost == true or seen.dialog == true or seekers(brain, bot) > 0 then
        return false, false
    end
    local batch = plan(brain, bot, seen, {})
    return #batch > 0, #batch == 0
end

M.named   = { crew = "GROUP", part = "PART", traffic = "TRAFFIC", ferry = "BOARD" }
M.yielded = { INTERRUPTED = true, TRANSFERRED = true, UNTANGLED = true, COURTED = true, FELL = true }
M.dropped = { BUFF = true, REST = true, OUTFIT = true, RECOVER = true }

function M.musters(node, task, here, gate, balked)
    if node ~= "hunt/ready/muster" or M.dropped[task] ~= true then
        return nil
    elseif gate == here then
        return "gate"
    elseif balked ~= here then
        return "walk"
    else
        return nil
    end
end

function M.failed(name, source)
    local found = M.queues[name]
    for _, order in ipairs(found ~= nil and list.view(found) or {}) do
        if order.source == source and order.state == "failed" then
            M.queues[name] = nil
            return true
        end
    end
    return false
end

local REPLY_WAIT   = 3000
M.reply            = REPLY_WAIT
local DIALOG_CLOSE = 0xFFFFFFFD

local function synced(brain, bot)
    brain:sync(bot, REPLY_WAIT)
end

local function told(brain, bot, dest, task)
    local last = require("crew.post").posted[bot:name()]
    if last == nil then
        return
    end
    last.task, last.errand = task, dest
    report(brain, bot)
end

function M.wary(found, sale, reclaim)
    if sale ~= true then
        if found ~= nil and reclaim == true then
            return setmetatable({ passages = found.passages == true or found.reclaims == true }, { __index = found })
        end
        return found
    end
    local shunned = { table.unpack(fields) }
    for _, map in ipairs(found ~= nil and found.shunned or {}) do
        shunned[#shunned + 1] = map
    end
    return { threats = found ~= nil and found.threats or nil, perilous = found ~= nil and found.perilous or nil, menaces = found ~= nil and found.menaces or nil, shunned = shunned }
end

local function wary(brain, bot, order)
    return M.wary(order.danger or (M.dangers ~= nil and M.dangers(brain, bot)) or nil, order.sale, order.source == "reclaim")
end

local acts = {}
M.acts     = acts

function acts.walk(brain, bot, order)
    if order.spot ~= nil then
        local spot           = order.spot
        local arrived, event = M.go(brain, bot, { map = spot.map, x = spot.x, y = spot.y, range = spot.range or 0, traffic = order.plan }, wary(brain, bot, order))
        order.event          = event
        if arrived then
            return "done"
        else
            return M.yielded[event.type] == true and "stopped" or "failed", event.type
        end
    end
    if order.maps ~= nil then
        local arrived, event = M.go(brain, bot, { maps = order.maps }, wary(brain, bot, order), order.short)
        order.event          = event
        if arrived then
            return "done"
        end
        return M.yielded[event.type] == true and "stopped" or "failed", event.type
    end
    for _ = 1, 3 do
        local here       = bot:position()
        local spot, dest = M.shop(brain:npcs(bot, order.npcs), bot:map(), here[1], here[2])
        if spot ~= nil then
            return "done"
        elseif dest == nil then
            return "failed", "NO_SHOP"
        end
        told(brain, bot, dest, order.task)
        local arrived, event = M.go(brain, bot, dest, wary(brain, bot, order))
        if arrived == false then
            return M.yielded[event.type] == true and "stopped" or "failed", event.type
        end
    end
    return "failed", "FAR"
end

function acts.pick(brain, bot, order)
    local here = bot:position()
    if order.keep ~= nil then
        errand.glean(brain, bot, here[1], here[2], order.keep)
        return "done"
    end
    for _, item in ipairs(brain:items(bot)) do
        if item.x == here[1] and item.y == here[2] and (brain:active(bot) == false or brain:loot(bot) == false) then
            break
        end
    end
    if order.source == "reclaim" then
        brain:bury(bot, "RECOVER")
    end
    return "done"
end

function acts.wear(brain, bot, order)
    if errand.wear(brain, bot, order.item) then
        return "done"
    else
        return "failed", "REFUSED"
    end
end

function acts.invite(brain, bot, order)
    synced(brain, bot)
    if string.find(brain:observe(bot).group or "", order.name, 1, true) ~= nil then
        return "done"
    end
    local heard      = {}
    local ok, answer = pcall(function()
        return bot:request(require("integration.response").message, require("integration.protocol").group(order.name), function(packet)
            heard[#heard + 1] = packet.text
            return packet.text ~= nil and string.find(packet.text, order.name, 1, true) ~= nil
        end, REPLY_WAIT)
    end)
    synced(brain, bot)
    local answered = ok and answer ~= nil and answer ~= false
    local joined   = string.find(brain:observe(bot).group or "", order.name, 1, true) ~= nil
    log("debug", string.format("[crew:invite] bot=%s name=%s answered=%s grouped=%s heard=%s", bot:name(), order.name, tostring(answered), tostring(joined),
        table.concat(heard, "|")))
    if joined then
        return "done"
    else
        return "failed", answered and "REFUSED" or "UNANSWERED"
    end
end

function acts.await(brain, bot, order)
    synced(brain, bot)
    if string.find(brain:observe(bot).group or "", order.name, 1, true) ~= nil then
        return "done"
    end
    local pact = brain:pact(bot)
    if pact == nil or pact.name ~= order.name then
        return "failed", "VOID"
    end
    return "waiting"
end

function acts.allow(brain, bot, order)
    for _ = 1, 2 do
        synced(brain, bot)
        if brain:observe(bot).grouping == true then
            return "done"
        end
        pcall(function()
            bot:request(require("integration.response").message, require("integration.protocol").update_option("GROUP", false), function(packet)
                return packet.type == "STATE" and packet.text ~= nil
            end, REPLY_WAIT)
        end)
    end
    synced(brain, bot)
    if brain:observe(bot).grouping == true then
        return "done"
    end
    return "failed", "REFUSED"
end

function acts.leave(brain, bot, order)
    pcall(function()
        bot:request(require("integration.response").message, require("integration.protocol").group(bot:name()), function(packet)
            return packet.text ~= nil
        end, REPLY_WAIT)
    end)
    synced(brain, bot)
    local seen = brain:observe(bot)
    for _, name in ipairs(order.names or {}) do
        if string.find(seen.group or "", name, 1, true) ~= nil then
            return "failed", "REFUSED"
        end
    end
    brain:remember(bot, "left", { names = order.names, at = seen.now, waited = order.waited })
    return "done"
end

function acts.hold(brain, bot, order)
    return M.waits[order.till](brain, bot) and "done" or "waiting"
end

local function facing(brain, bot, npcs)
    local here = bot:position()
    local spot = M.shop(brain:npcs(bot, npcs), bot:map(), here[1], here[2])
    local npc  = spot ~= nil and brain:npc(bot, spot.name) or nil
    if spot ~= nil and npc == nil then
        synced(brain, bot)
        npc = brain:npc(bot, spot.name)
    end
    return npc, spot
end

function acts.trade(brain, bot, order)
    local npc, spot = facing(brain, bot, order.npcs)
    if npc == nil then
        return "failed", "NO_NPC"
    end
    local held   = bot:item_count(order.item) or 0
    local talks  = order.change > 0 and { counter.buy(spot.name, order.item, order.count) } or counter.sales(brain:inventory(bot), order.item, order.count)
    local talked = nil
    for _, answers in ipairs(talks) do
        talked = brain:talk(bot, M.click(npc.oid), answers)
        if talked ~= "UNANSWERED" then
            break
        end
    end
    if ((bot:item_count(order.item) or 0) - held) * order.change > 0 then
        return "done"
    end
    return "failed", (talked == nil or talked == "UNANSWERED") and "UNCHANGED" or talked
end

function acts.repair(brain, bot, order)
    local npc = facing(brain, bot, order.npcs)
    if npc == nil then
        return "failed", "NO_NPC"
    end
    local before = brain:observe(bot).money or 0
    brain:talk(bot, M.click(npc.oid), counter.mend())
    if (brain:observe(bot).money or 0) < before then
        brain:mend(bot)
        local kept = brain:recall(bot, "wearing") or {}
        kept.base  = {}
        brain:remember(bot, "wearing", kept)
        return "done"
    end
    return "failed", "UNCHANGED"
end

function acts.bank(brain, bot, order)
    local npc = facing(brain, bot, order.npcs)
    if npc == nil then
        return "failed", "NO_NPC"
    end
    local talked    = brain:talk(bot, M.click(npc.oid), counter.draw())
    local _, dialog = bot:last_dialog()
    local saved     = counter.balance(talked, dialog)
    brain:remember(bot, "bank", saved)
    if saved == nil then
        return "failed", "UNHEARD"
    end
    local before = brain:observe(bot).money or 0
    local amount = order.draw ~= nil and math.min(order.draw, saved) or math.max(0, before - order.keep)
    if amount <= 0 then
        return "done"
    end
    brain:talk(bot, M.click(npc.oid), order.draw ~= nil and counter.draw(amount) or counter.leave(amount))
    local after = brain:observe(bot).money or 0
    if after == before then
        return "failed", "UNCHANGED"
    end
    brain:remember(bot, "bank", saved + before - after)
    return "done"
end

function acts.thank(brain, bot, order)
    if (brain:observe(bot).hp or math.huge) > order.limit then
        return "done"
    end
    bot:chat(order.text)
    synced(brain, bot)
    if (brain:observe(bot).hp or 0) > order.limit then
        return "done"
    end
    return "failed", "UNCHANGED"
end

function acts.talk(brain, bot, order)
    local npc = facing(brain, bot, order.npcs)
    if npc == nil then
        return "failed", "NO_NPC"
    end
    local talked = brain:talk(bot, M.click(npc.oid), order.answers or {})
    if talked ~= "DONE" and talked ~= "UNANSWERED" then
        return "failed", talked
    end
    if order.knows ~= nil then
        synced(brain, bot)
    end
    local seen = brain:observe(bot)
    for key, value in pairs(order.expect or {}) do
        if seen[key] ~= value then
            return "failed", "UNCHANGED"
        end
    end
    local learned = order.knows == nil
    for _, spell in ipairs(seen.spells or {}) do
        learned = learned or spell.name == order.knows
    end
    return learned and "done" or "failed", learned == false and "UNCHANGED" or nil
end

function acts.eat(brain, bot, order)
    local held = bot:item_count(order.item) or 0
    brain:use(bot, order.item)
    synced(brain, bot)
    if (bot:item_count(order.item) or 0) < held then
        return "done"
    end
    return "failed", "UNCHANGED"
end

function acts.read(brain, bot, order)
    local slot = bot:item_slot(order.item)
    local held = bot:item_count(order.item) or 0
    if slot == nil or slot == 0xFF or held == 0 then
        return "failed", "NO_ITEM"
    end
    local talked = brain:talk(bot, require("integration.protocol").item_active(slot), order.answers or {})
    synced(brain, bot)
    if talked == "TRANSFERRED" or order.open == true or (bot:item_count(order.item) or 0) < held then
        return "done"
    end
    local seen = brain:observe(bot)
    log("debug",
        string.format("[crew:read] bot=%s item=%s talked=%s bag=%.0f/%.0f level=%.0f", bot:name(), tostring(order.item), tostring(talked), seen.bag or -1, seen.capacity or -1,
            seen.level or -1))
    return "failed", talked == "DONE" and "UNCHANGED" or talked
end

function acts.mark(brain, bot, order)
    require("crew.lesson").mark(brain, bot, order.step)
    return "done"
end

function acts.give(brain, bot, order)
    local post           = require("crew.post")
    local deal           = require("integration.lib.trade")
    local reach          = require("crew.share").reach
    local arrived, event = M.go(brain, bot, { map = order.spot.map, x = order.spot.x, y = order.spot.y, range = reach }, wary(brain, bot, order))
    if arrived == false and M.yielded[event.type] == true then
        return "stopped", event.type
    end
    local ally       = brain:ally(bot, order.to)
    local shared     = brain:recall(bot, "shared") or {}
    local slot       = bot:item_slot(order.item)
    local held       = bot:item_count(order.item) or 0
    shared[order.to] = order.lost
    brain:remember(bot, "shared", shared)
    if ally == nil or held == 0 then
        post.share(brain, bot, "shared", shared)
        return "failed", "UNSEEN"
    end
    local spot = bot:position()
    if (ally.x - spot[1]) ^ 2 + (ally.y - spot[2]) ^ 2 > reach ^ 2 then
        post.share(brain, bot, "shared", shared)
        return "failed", "FAR"
    end
    brain:remember(bot, "trading", true)
    local sent = deal.request(bot, ally.oid, deal.dialog_oid(ally.oid)) ~= nil and deal.up_item_upload(bot, ally.oid, slot) ~= nil
    post.share(brain, bot, "gift", sent and { to = order.to, at = brain:observe(bot).now } or nil)
    post.share(brain, bot, "shared", shared)
    sent = sent and deal.lock(bot, ally.oid, deal.type_is("close")) ~= nil
    post.share(brain, bot, "gift", nil)
    brain:remember(bot, "trading", nil)
    synced(brain, bot)
    local given = (bot:item_count(order.item) or 0) < held
    log("debug", string.format("[crew:share] bot=%s gives %s to %s sent=%s given=%s", bot:name(), order.item, order.to, tostring(sent), tostring(given)))
    if given then
        return "done"
    else
        return "failed", "UNTRADED"
    end
end

local function asked(ask, ...)
    local ok, reply = pcall(ask, ...)
    return ok and reply or nil
end

function acts.hand(brain, bot, order)
    local post  = require("crew.post")
    local deal  = require("integration.lib.trade")
    local ally  = brain:ally(bot, order.to)
    local dealt = brain:recall(bot, "dealt")
    if type(dealt) ~= "table" or dealt.at ~= order.at then
        dealt = { at = order.at, done = {} }
    end
    dealt.done[tostring(order.index)] = true
    local put, closed = 0, false
    if ally ~= nil then
        brain:remember(bot, "trading", true)
        local sent = asked(deal.request, bot, ally.oid, deal.dialog_oid(ally.oid)) ~= nil
        for _, item in ipairs(sent and order.items or {}) do
            local left = item.count
            for _, held in ipairs(brain:inventory(bot)) do
                if left > 0 and held.name == item.name then
                    local reply = asked(deal.up_item, bot, ally.oid, held.slot, function(packet)
                        return packet.type == "bundle" or packet.type == "upload"
                    end)
                    local count = reply ~= nil and (reply.type == "upload" and 1 or math.min(left, held.count)) or 0
                    if reply ~= nil and reply.type == "bundle" and asked(deal.item_count, bot, ally.oid, count) == nil then
                        count = 0
                    end
                    left, put = left - count, put + count
                end
            end
        end
        post.share(brain, bot, "gift", put > 0 and { to = order.to, at = brain:observe(bot).now } or nil)
        closed = put > 0 and asked(deal.lock, bot, ally.oid, deal.type_is("close")) ~= nil
        if sent and closed == false then
            bot:send(require("integration.protocol").trade("CANCEL", 0, {}))
        end
        post.share(brain, bot, "gift", nil)
        brain:remember(bot, "trading", nil)
        synced(brain, bot)
    end
    post.share(brain, bot, "dealt", dealt)
    log("debug", string.format("[crew:split] bot=%s hands %d kinds to %s put=%.0f closed=%s", bot:name(), #order.items, order.to, put, tostring(closed)))
    if closed then
        return "done"
    end
    return "failed", ally == nil and "UNSEEN" or "UNTRADED"
end

function acts.close(_, bot)
    bot:send(M.click(DIALOG_CLOSE))
    return "done"
end

function acts.cancel(brain, bot)
    bot:send(require("integration.protocol").trade("CANCEL", 0, {}))
    require("crew.post").share(brain, bot, "gift", nil)
    brain:remember(bot, "trading", nil)
    return "done"
end

function acts.take(brain, bot, order)
    local deal = require("integration.lib.trade")
    local ally = brain:ally(bot, order.from)
    if ally == nil then
        return "failed", "UNSEEN"
    end
    local closed = asked(deal.lock, bot, ally.oid, deal.type_is("close"))
    synced(brain, bot)
    log("debug", string.format("[crew:share] bot=%s takes from %s closed=%s", bot:name(), order.from, tostring(closed ~= nil)))
    if closed ~= nil then
        return "done"
    else
        return "failed", "UNTRADED"
    end
end

function M.perform(brain, bot, queue)
    while brain:active(bot) do
        local order = list.next(queue)
        if order == nil then
            return "idle"
        end
        local result, reason = acts[order.kind](brain, bot, order)
        list.finish(queue, order.id, result, reason)
        if result == "waiting" then
            return "held"
        end
        log("debug", string.format("[crew:trip] bot=%s order=%s %s result=%s reason=%s map=%.0f money=%.0f to=%s", bot:name(), order.kind,
            tostring(order.item or order.text or order.task or order.till or order.knows or order.source), result, tostring(reason or "-"), bot:map(), brain:observe(bot).money or 0,
            result == "failed" and table.concat(order.npcs or {}, ",") or "-"))
        if result == "stopped" then
            return "stopped"
        end
    end
    return "stopped"
end

local function queue(name)
    local found = M.queues[name]
    if found == nil or list.idle(found) then
        found          = list.new()
        M.queues[name] = found
    end
    return found
end

local function pending(found, source, kind)
    for _, order in ipairs(list.view(found)) do
        if order.source == source and order.kind == kind and order.state == "waiting" then
            return order
        end
    end
    return nil
end

function M.gate(brain, bot, first, gates, danger)
    local short = {}
    for _, gate in ipairs(gates) do
        short[gate] = true
    end
    local name = bot:name()
    list.cancel(queue(name), { source = "enter" }, "bot")
    local found = queue(name)
    local ids   = list.put(found, {
        { kind = "walk", maps = { first }, short = short, danger = danger, source = "enter" },
        { kind = "hold", till = "gathered", source = "enter", needs = { 1 } },
    }, "back", "bot")
    M.perform(brain, bot, found)
    local walk = nil
    for _, order in ipairs(list.view(found)) do
        walk = walk or (order.id == ids[1] and order or nil)
    end
    local arrived = walk.state == "done"
    if arrived == false then
        M.balked[name] = bot:map()
    end
    return arrived, walk.event
end

function M.await(brain, bot, till, source)
    local found = queue(bot:name())
    if pending(found, source, "hold") == nil then
        list.cancel(found, { source = source }, "bot")
        found = queue(bot:name())
        list.put(found, { { kind = "hold", till = till, source = source } }, "back", "bot")
    end
    return M.perform(brain, bot, found) == "held"
end

local issuers = {}

function issuers.lesson(_, _, decision)
    local step = decision.step
    if step.kind == "greet" then
        local tutorial = require("crew.data.tutorial")
        return {
            { kind = "walk", npcs = tutorial.guide, task = "LESSON", source = "lesson" },
            { kind = "talk", npcs = tutorial.guide, answers = {}, source = "lesson", needs = { 1 } },
            { kind = "mark", step = step, source = "lesson", needs = { 2 } },
        }
    elseif step.kind == "learn" then
        local master = { step.npc or job.masters[step.class] }
        return {
            { kind = "walk", npcs = master, task = "LESSON", source = "lesson" },
            { kind = "talk", npcs = master, answers = step.picks or { 2, step.spell, "예" }, knows = step.spell, source = "lesson", needs = { 1 } },
        }
    elseif step.kind == "art" then
        local art   = step.art
        local batch = {
            { kind = "walk", npcs = art.start.npcs, task = "LESSON", source = "lesson" },
            { kind = "talk", npcs = art.start.npcs, answers = art.start.answers, source = "lesson", needs = { 1 } },
        }
        if step.buy then
            batch[#batch + 1] = { kind = "walk", npcs = art.seller, task = "LESSON", source = "lesson", needs = { #batch } }
            batch[#batch + 1] = { kind = "trade", npcs = art.seller, item = art.item, count = 1, change = 1, source = "lesson", needs = { #batch } }
        end
        batch[#batch + 1] = { kind = "walk", npcs = art.trial.npcs, task = "LESSON", source = "lesson", needs = { #batch } }
        batch[#batch + 1] = { kind = "talk", npcs = art.trial.npcs, answers = art.trial.answers, source = "lesson", needs = { #batch } }
        batch[#batch + 1] = { kind = "talk", npcs = art.trial.npcs, answers = {}, knows = art.spell, source = "lesson", needs = { #batch } }
        return batch
    elseif step.kind == "enroll" then
        local master = { job.masters[step.class] }
        return {
            { kind = "walk", npcs = master, task = "LESSON", source = "lesson" },
            { kind = "talk", npcs = master, answers = job.oath, expect = { class = step.class }, source = "lesson", needs = { 1 } },
            { kind = "mark", step = step, source = "lesson", needs = { 2 } },
        }
    else
        local batch = {}
        for _ = 1, step.eat ~= nil and step.eat.count or 0 do
            batch[#batch + 1] = { kind = "eat", item = step.eat.name, source = "lesson" }
        end
        batch[#batch + 1] = { kind = "read", item = step.item, answers = step.answers, open = step.open, source = "lesson" }
        batch[#batch + 1] = { kind = "mark", step = step, source = "lesson", needs = { #batch } }
        return batch
    end
end

function issuers.revive()
    local npcs = combat.shrine.npcs
    return {
        { kind = "walk", npcs = npcs, task = "REVIVE", source = "revive" },
        { kind = "talk", npcs = npcs, answers = { 1, 1, 1, 1 }, expect = { ghost = false }, source = "revive", needs = { 1 } },
        { kind = "thank", text = combat.shrine.words, limit = combat.shrine.limit, source = "revive", needs = { 1, 2 } },
    }, "all"
end

function issuers.reclaim(_, _, decision)
    return {
        { kind = "walk", spot = decision.fallen, source = "reclaim" },
        { kind = "pick", source = "reclaim", needs = { 1 } },
    }
end

function issuers.equip(_, _, decision)
    return { { kind = "wear", item = decision.wear, source = "equip" } }
end

function issuers.crew(_, _, decision)
    return { { kind = "invite", name = decision.name, source = "crew" } }
end

function issuers.join(_, _, decision)
    return { { kind = "await", name = decision.name, source = "join" } }
end

function issuers.share(_, _, decision)
    local deal = decision.deal
    return { { kind = "give", to = deal.to, item = deal.item, lost = deal.lost, spot = deal.spot, source = "share" } }
end

function issuers.hand(_, _, decision)
    local deal = decision.deal
    return { { kind = "hand", to = deal.to, items = deal.items, index = decision.index, at = decision.at, source = "hand" } }
end

function issuers.meet(_, _, decision)
    return { { kind = "walk", spot = decision.spot, source = "meet" } }
end

function issuers.close()
    return { { kind = "close", source = "close" } }
end

function issuers.unshare()
    return { { kind = "cancel", source = "unshare" } }
end

function issuers.accept(_, _, decision)
    return { { kind = "take", from = decision.from, source = "accept" } }
end

function issuers.grouping()
    return { { kind = "allow", source = "grouping" } }
end

function issuers.part(_, _, decision)
    return { { kind = "leave", names = decision.names, waited = decision.waited, source = "part" } }
end

function M.shrines(node, unraised, here, issue)
    return node == "revive/shrine" and unraised == here and issue ~= "revive"
end

function issuers.traffic(_, bot, decision)
    return { { kind = "walk", spot = { map = bot:map(), x = decision.dest.x, y = decision.dest.y }, plan = decision.dest.traffic, source = "traffic" } }
end

function M.voyage(route, map, ticketed)
    if map == route.cabin.map then
        return { { kind = "talk", npcs = { route.boatman }, answers = {}, expect = { map = route.land.map }, source = "ferry" } }
    end
    local batch = {}
    if ticketed == false then
        batch[1] = { kind = "walk", npcs = { route.seller }, task = "BOARD", source = "ferry" }
        batch[2] = { kind = "trade", npcs = { route.seller }, item = route.ticket, count = 1, change = 1, source = "ferry", needs = { 1 } }
    end
    local bought = #batch > 0 and { #batch } or nil
    batch[#batch + 1] = { kind = "walk", npcs = { route.sailor }, task = "BOARD", source = "ferry", needs = bought }
    batch[#batch + 1] = { kind = "talk", npcs = { route.sailor }, answers = route.board_menu, expect = { map = route.cabin.map }, source = "ferry", needs = { #batch } }
    return batch
end

function issuers.ferry(_, bot, decision)
    local route = decision.route
    return M.voyage(route, bot:map(), (bot:item_count(route.ticket) or 0) > 0)
end

function issuers.glean(_, _, decision)
    return { { kind = "walk", spot = decision.spot, source = "glean" }, { kind = "pick", keep = decision.keep, source = "glean", needs = { 1 } } }
end

function issuers.muster(_, _, decision)
    if decision.spot ~= nil then
        return { { kind = "walk", spot = decision.spot, source = "muster" } }
    end
    return { { kind = "walk", maps = { decision.first }, short = decision.short, source = "muster" } }
end

function M.issue(brain, bot, decision)
    local name   = bot:name()
    local wanted = decision ~= nil and decision.issue or nil
    local found  = queue(name)
    local open   = false
    for _, order in ipairs(list.view(found)) do
        if order.issued == true and (order.state == "waiting" or order.state == "running" or order.state == "stopped") then
            if order.source == wanted then
                open = true
            else
                list.cancel(found, { source = order.source }, "bot")
            end
        end
    end
    if issuers[wanted] == nil then
        return false
    end
    if open == false then
        local batch, clear = issuers[wanted](brain, bot, decision)
        if clear ~= nil then
            list.cancel(found, clear, "bot")
        end
        for _, order in ipairs(batch) do
            order.issued = true
        end
        list.put(queue(name), batch, "front", "bot", wanted)
    end
    M.issued[name] = true
    return true
end

local function issued(brain, bot)
    local found = queue(bot:name())
    local ended = M.perform(brain, bot, found)
    local why   = nil
    for _, order in ipairs(list.view(found)) do
        if order.issued == true and order.state == "failed" then
            why = why or order.reason
        end
    end
    if ended == "stopped" then
        return false, why or "INTERRUPTED"
    end
    return why == nil, why or "DONE"
end

function M.run(brain, bot)
    local name = bot:name()
    if M.issued[name] == true then
        M.issued[name] = nil
        return issued(brain, bot)
    end
    local servicing = brain:recall(bot, "servicing")
    local tried     = {}
    local why       = nil
    while brain:active(bot) do
        local batch = plan(brain, bot, brain:observe(bot), tried)
        if #batch == 0 then
            return why == nil, why or "DONE"
        end
        local queue = list.new()
        list.put(queue, batch, "back", "bot")
        local held = {}
        for _, order in ipairs(list.view(queue)) do
            if order.kind == "trade" and order.source == "buy" and held[order.item] == nil then
                held[order.item] = M.holds(brain, bot, order.item)
            end
        end
        local ended = M.perform(brain, bot, queue) == "idle"
        for _, order in ipairs(list.view(queue)) do
            if order.kind == "trade" or order.kind == "bank" or order.kind == "repair" then
                local key = order.kind == "bank" and "bank:" .. order.source or order.kind == "repair" and "repair:all" or order.source .. ":" .. order.item
                if order.state == "failed" or order.state == "skipped" then
                    local given = M.given[name]
                    if given == nil or servicing == nil or given.at ~= servicing.at then
                        given         = { at = servicing ~= nil and servicing.at or nil, items = {} }
                        M.given[name] = given
                    end
                    given.items[key] = true
                end
                if order.state ~= "waiting" and order.state ~= "stopped" then
                    if order.source == "buy" then
                        held[order.item] = held[order.item] + order.count
                    end
                    tried[key] = order.source == "buy" and held[order.item] or true
                    local traded = M.traded[name]
                    if traded == nil or servicing == nil or traded.at ~= servicing.at then
                        traded         = { at = servicing ~= nil and servicing.at or nil, items = {} }
                        M.traded[name] = traded
                    end
                    traded.items[key] = tried[key]
                end
            end
            if order.state == "failed" then
                why = why or order.reason
            end
        end
        if ended == false then
            return false, why or "INTERRUPTED"
        end
    end
    return false, "INTERRUPTED"
end

return M
