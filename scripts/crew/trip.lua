local combat   = require("crew.data.combat")
local errand   = require("crew.errand")
local hunting  = require("crew.data.hunting")
local items    = require("crew.data.items")
local job      = require("crew.data.job")
local list     = require("crew.orders")
local learning = require("crew.data.learning")
local state    = require("crew.state")
local teleport = require("crew.data.teleport")
local field    = require("crew.field")
local magic    = require("crew.data.spells")
local traffic  = require("crew.traffic")

local M = {}

M.given   = {}
M.queues  = {}
M.waits   = {
    gathered = function(brain, bot)
        return require("crew.online").gathered(brain, bot)
    end,
}
M.balked  = {}
M.towns   = {}
M.refused = {}
M.issued  = {}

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
        bounced = {},
        waited = {},
        spent = {},
        jumps = {}
    }
end

function M.jumps(known, mp, room, held, nation, pace, ghost)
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
    for _, item in ipairs(teleport.items) do
        if (held[item.name] or 0) > 0 then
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
        detour.spent = {}
        return "on"
    end
    if event.type == "JUMPED" then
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

local function leap(brain, bot, destination, detour)
    local seen  = brain:observe(bot)
    local known = {}
    for _, learned in ipairs(seen.spells or {}) do
        known[learned.name] = true
    end
    detour.leap, detour.side = nil, nil
    detour.jumps             = M.jumps(known, seen.mp or 0, (seen.max_mp or 0) - (seen.mp or 0), carried(bot), seen.nation, combat.walk, seen.ghost)
    if #detour.jumps == 0 then
        return
    end
    local here  = bot:position()
    local found = brain:leaps(bot, destination, detour, { map = bot:map(), x = here[1], y = here[2], level = seen.level })
    local best  = found ~= nil and M.leap(detour.jumps, found, detour.spent) or nil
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
    return { closed = closed or detour.closed, avoid = avoid or detour.avoid, perilous = detour.perilous, shunned = detour.shunned, bounced = detour.bounced }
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
        local wait  = patience(brain, bot, destination, detour, event)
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

function M.go(brain, bot, destination, danger, short)
    local detour     = M.detour(danger)
    local since      = brain:observe(bot).now
    destination.pace = M.pace
    while brain:active(bot) do
        if short ~= nil and short[bot:map()] == true then
            return true, { type = "ARRIVED" }
        end
        M.vacate(detour, brain:mobs(bot))
        leap(brain, bot, destination, detour)
        local event = brain:walk(bot, destination, detour)
        if event.type == "JUMPED" then
            log("debug", string.format("[crew:trip] bot=%s jumped by %s to map=%.0f %.0f,%.0f", bot:name(), tostring(event.detail), event.map, event.x, event.y))
        end
        local verdict = nil
        local met     = event.type == "OCCUPIED" and M.blocked(brain, bot, destination, detour, event, since)
        if met == "planned" then
            return false, { type = "UNTANGLED", map = event.map, x = event.x, y = event.y }
        elseif met == true then
            verdict = "on"
        elseif event.type == "NO_ROUTE" and #detour.closed > 0 and M.outwait(brain, bot, destination, detour) then
            verdict = "on"
        else
            verdict = M.react(detour, event, destination.x == event.x and destination.y == event.y)
        end
        if verdict == "arrived" then
            return true, event
        elseif verdict == "stop" then
            return false, event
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

local function plan(brain, bot, seen, tried)
    local servicing = brain:recall(bot, "servicing")
    local given     = M.given[bot:name()]
    local dropped   = given ~= nil and servicing ~= nil and given.at == servicing.at and given.items or {}
    local function open(source, name, npcs)
        local key = source .. ":" .. name
        return dropped[key] == nil and tried[key] == nil and #brain:npcs(bot, npcs) > 0
    end
    local learned = known(seen)
    local function stats(name)
        return brain:item(name)
    end
    local keep            = errand.keep(learning[seen.class], learned, seen.level or 0, seen.class == "NONE" and job.offering or nil)
    local wanted, visited = {}, {}
    for _, order in ipairs(errand.orders(learned, seen.max_mp or 0, function(name)
        return bot:item_count(name) or 0
    end, seen.money or 0, seen.capacity or 0, spares(brain, bot, seen))) do
        if open("buy", order.name, order.npcs) then
            wanted[#wanted + 1]                    = order
            visited[table.concat(order.npcs, ",")] = true
        end
    end
    local goods, beyond = {}, {}
    local refused       = M.refused[bot:name()] or {}
    for _, good in ipairs(errand.goods(brain:inventory(bot), keep, stats, errand.worn(brain:worn(bot), stats))) do
        if open("sell", good.name, good.npcs) then
            if visited[table.concat(good.npcs, ",")] == true or town(brain, bot, seen.level or 0, good.npcs) then
                goods[#goods + 1] = good
            elseif refused[good.name] == nil then
                beyond[#beyond + 1] = good
            end
        end
    end
    return errand.plan(goods, wanted), beyond
end

function M.unsupplied(servicing, floor, ghost, grouped, mobs, shops)
    return servicing == nil and floor ~= true and ghost ~= true and grouped == true and mobs == 0 and shops > 0
end

function M.lacking(brain, bot)
    local seen  = brain:observe(bot)
    local shops = 0
    local idle  = brain:recall(bot, "servicing") == nil and floors[bot:map()] ~= true and seen.ghost ~= true
    for _, order in ipairs(errand.orders(known(seen), seen.max_mp or 0, function(name)
        return bot:item_count(name) or 0
    end, seen.money or 0, seen.capacity or 0, idle and spares(brain, bot, seen) or nil)) do
        shops = shops + (#brain:npcs(bot, order.npcs) > 0 and 1 or 0)
    end
    return M.unsupplied(brain:recall(bot, "servicing"), floors[bot:map()], seen.ghost, #require("crew.online").names(seen.group) > 0, #brain:prey(bot), shops)
end

function M.due(brain, bot)
    if brain:recall(bot, "servicing") == nil or floors[bot:map()] == true or traffic.underway(brain, bot) then
        return false, false
    end
    local seen = brain:observe(bot)
    if seen.ghost == true or seen.dialog == true or #brain:prey(bot) > 0 then
        return false, false
    end
    local batch, beyond = plan(brain, bot, seen, {})
    require("crew.haul").note(brain, bot, seen, beyond, #batch == 0)
    return #batch > 0, #batch == 0
end

M.named   = { crew = "GROUP", part = "PART", traffic = "TRAFFIC", ferry = "BOARD" }
M.yielded = { INTERRUPTED = true, UNTANGLED = true }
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

local function synced(bot)
    pcall(function()
        bot:request(require("integration.response").internal_info, require("integration.protocol").self_info(), function()
            return true
        end, REPLY_WAIT)
    end)
end

local function told(brain, bot, dest, task)
    local last = require("crew.post").posted[bot:name()]
    if last == nil then
        return
    end
    local here             = bot:position()
    last.task, last.errand = task, dest
    last.world             = { map = bot:map(), x = here[1], y = here[2] }
    last.now               = brain:observe(bot).now
    brain:post(bot, last)
end

function M.wary(found, sale)
    if sale ~= true then
        return found
    end
    local shunned = { table.unpack(fields) }
    for _, map in ipairs(found ~= nil and found.shunned or {}) do
        shunned[#shunned + 1] = map
    end
    return { threats = found ~= nil and found.threats or nil, perilous = found ~= nil and found.perilous or nil, shunned = shunned }
end

local function wary(brain, bot, order)
    return M.wary(order.danger or (M.dangers ~= nil and M.dangers(brain, bot)) or nil, order.sale)
end

local acts = {}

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
    synced(bot)
    if string.find(brain:observe(bot).group or "", order.name, 1, true) ~= nil then
        return "done"
    end
    local ok, answer = pcall(function()
        return bot:request(require("integration.response").message, require("integration.protocol").group(order.name), function(packet)
            return packet.text ~= nil and string.find(packet.text, order.name, 1, true) ~= nil
        end, REPLY_WAIT)
    end)
    synced(bot)
    local answered = ok and answer ~= nil and answer ~= false
    local joined   = string.find(brain:observe(bot).group or "", order.name, 1, true) ~= nil
    log("debug", string.format("[crew:invite] bot=%s name=%s answered=%s grouped=%s", bot:name(), order.name, tostring(answered), tostring(joined)))
    if joined then
        return "done"
    else
        return "failed", answered and "REFUSED" or "UNANSWERED"
    end
end

function acts.await(brain, bot, order)
    synced(bot)
    if string.find(brain:observe(bot).group or "", order.name, 1, true) ~= nil then
        return "done"
    end
    local pact = brain:pact(bot)
    if pact == nil or pact.name ~= order.name then
        return "failed", "VOID"
    end
    return "waiting"
end

function acts.leave(brain, bot, order)
    pcall(function()
        bot:request(require("integration.response").message, require("integration.protocol").group(bot:name()), function(packet)
            return packet.text ~= nil
        end, REPLY_WAIT)
    end)
    synced(bot)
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

function acts.say(_, bot, order)
    local held = bot:item_count(order.item) or 0
    bot:chat(order.text)
    synced(bot)
    if ((bot:item_count(order.item) or 0) - held) * order.change > 0 then
        return "done"
    end
    return "failed", "UNCHANGED"
end

function acts.talk(brain, bot, order)
    local here = bot:position()
    local spot = M.shop(brain:npcs(bot, order.npcs), bot:map(), here[1], here[2])
    local npc  = spot ~= nil and brain:npc(bot, spot.name) or nil
    if npc == nil then
        return "failed", "NO_NPC"
    end
    local talked = brain:talk(bot, M.click(npc.oid), order.answers or {})
    if talked ~= "DONE" and talked ~= "UNANSWERED" then
        return "failed", talked
    end
    local seen = brain:observe(bot)
    for key, value in pairs(order.expect or {}) do
        if seen[key] ~= value then
            return "failed", "UNCHANGED"
        end
    end
    return "done"
end

function acts.give(brain, bot, order)
    local post       = require("crew.post")
    local deal       = require("integration.lib.trade")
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
    brain:remember(bot, "trading", true)
    local sent = deal.request(bot, ally.oid, deal.dialog_oid(ally.oid)) ~= nil and deal.up_item_upload(bot, ally.oid, slot) ~= nil
    post.share(brain, bot, "gift", sent and { to = order.to, at = brain:observe(bot).now } or nil)
    post.share(brain, bot, "shared", shared)
    sent = sent and deal.lock(bot, ally.oid, deal.type_is("close")) ~= nil
    post.share(brain, bot, "gift", nil)
    brain:remember(bot, "trading", nil)
    synced(bot)
    local given = (bot:item_count(order.item) or 0) < held
    log("debug", string.format("[crew:share] bot=%s gives %s to %s sent=%s given=%s", bot:name(), order.item, order.to, tostring(sent), tostring(given)))
    if given then
        return "done"
    else
        return "failed", "UNTRADED"
    end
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
        local sent = deal.request(bot, ally.oid, deal.dialog_oid(ally.oid)) ~= nil
        for _, item in ipairs(sent and order.items or {}) do
            local left = item.count
            for _, held in ipairs(brain:inventory(bot)) do
                if left > 0 and held.name == item.name then
                    local reply = deal.up_item(bot, ally.oid, held.slot, function(packet)
                        return packet.type == "bundle" or packet.type == "upload"
                    end)
                    local count = reply ~= nil and (reply.type == "upload" and 1 or math.min(left, held.count)) or 0
                    if reply ~= nil and reply.type == "bundle" and deal.item_count(bot, ally.oid, count) == nil then
                        count = 0
                    end
                    left, put = left - count, put + count
                end
            end
        end
        post.share(brain, bot, "gift", put > 0 and { to = order.to, at = brain:observe(bot).now } or nil)
        closed = put > 0 and deal.lock(bot, ally.oid, deal.type_is("close")) ~= nil
        if sent and closed == false then
            bot:send(require("integration.protocol").trade("CANCEL", 0, {}))
        end
        post.share(brain, bot, "gift", nil)
        brain:remember(bot, "trading", nil)
        synced(bot)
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
    local closed = deal.lock(bot, ally.oid, deal.type_is("close"))
    synced(bot)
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
        log("debug", string.format("[crew:trip] bot=%s order=%s %s result=%s reason=%s map=%.0f", bot:name(), order.kind,
            tostring(order.text or order.task or order.till or order.source), result, tostring(reason or "-"), bot:map()))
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

function issuers.revive()
    local npcs = combat.shrine.npcs
    return {
        { kind = "walk", npcs = npcs, task = "REVIVE", source = "revive" },
        { kind = "talk", npcs = npcs, answers = { 1, 1, 1, 1 }, expect = { ghost = false }, source = "revive", needs = { 1 } },
    }, "all"
end

function issuers.haul(_, _, decision)
    return { { kind = "walk", maps = { decision.gate }, danger = { shunned = fields }, source = "haul" } }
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
    return { { kind = "give", to = deal.to, item = deal.item, lost = deal.lost, source = "share" } }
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
        batch[2] = { kind = "say", text = string.format("%s 1개 줘", route.ticket), item = route.ticket, change = 1, source = "ferry", needs = { 1 } }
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
        local ended = M.perform(brain, bot, queue) == "idle"
        for _, order in ipairs(list.view(queue)) do
            if order.kind == "say" then
                local key = order.source .. ":" .. order.item
                if order.state == "failed" or order.state == "skipped" then
                    local given = M.given[name]
                    if given == nil or servicing == nil or given.at ~= servicing.at then
                        given         = { at = servicing ~= nil and servicing.at or nil, items = {} }
                        M.given[name] = given
                    end
                    given.items[key] = true
                    if order.source == "sell" and order.state == "failed" then
                        M.refused[name]             = M.refused[name] or {}
                        M.refused[name][order.item] = true
                    end
                end
                if order.state ~= "waiting" and order.state ~= "stopped" then
                    tried[key] = true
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
