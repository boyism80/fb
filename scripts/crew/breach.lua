local field   = require("crew.field")
local tactics = nil
local huge    = math.huge
local abs     = math.abs

local M       = {}

local function dice(seed)
    local state = seed % 2147483647 + 1
    return function()
        state = state * 48271 % 2147483647
        return state / 2147483647
    end
end

local function warded(crew, lead)
    local buffs = {}
    for spell, ends in pairs(lead.buffs) do
        buffs[spell] = ends
        for _, member in pairs(crew.members) do
            if ends > crew.now and crew.boons[spell] ~= nil and require("crew.state").present(member) and member.spells[spell] ~= nil then
                buffs[spell] = huge
            end
        end
    end
    return setmetatable({ buffs = buffs }, { __index = lead })
end

local function crush(scene, holds, key)
    local sum = 0
    for direction = 1, 4 do
        local tx, _, to = field.walk(scene.map, key % scene.width, key // scene.width, direction)
        sum             = tx ~= nil and holds[to] ~= nil and sum + holds[to].damage or sum
    end
    return sum
end

local function guard(crew, lead, order, least)
    local low, high = 0, lead.max_hp
    while high - low > least do
        local level = (low + high) / 2
        if tactics.stands(crew, lead, order, level, lead.facing, tactics.relief(crew, lead), { dire = true }) then
            high = level
        else
            low = level
        end
    end
    return high
end

function M.scene(crew, lead, order, trail)
    tactics     = tactics or require("crew.tactics")
    local map   = crew.field
    local width = map.width
    local ward  = warded(crew, lead)
    local scene = {
        map = map,
        width = width,
        steps = trail.steps,
        goals = {},
        roomy = {},
        still = trail.still == true,
        start = lead.y * width + lead.x,
        hp = lead.hp,
        most = lead.max_hp,
        mp = lead.mp,
        swing = lead.swing or 0,
        rest = crew.swing,
        beat = crew.beat,
        pace = crew.pace,
        sight = require("crew.data.combat").sight,
        heal = 0,
        free = math.max(0, (lead.casting or 0) - crew.now),
        mobs = {},
        walls = {},
        blows = {},
    }
    for _, key in ipairs(trail.goals or {}) do
        scene.goals[key] = true
    end
    for key in pairs(trail.still ~= true and tactics.room(map, lead.x, lead.y) < 1 and trail.steps or {}) do
        scene.roomy[key] = tactics.room(map, key % width, key // width) == 1 or nil
    end
    for _, flow in ipairs(tactics.relief(crew, lead)) do
        scene.heal = scene.heal + flow.hp / flow.every
    end
    for _, member in pairs(crew.members) do
        if member ~= lead and require("crew.state").present(member) and tactics.boxed(crew, member) then
            scene.walls[member.y * width + member.x] = true
        end
    end
    local strike, doom = order.bereft ~= true and order.strike or nil, order.bereft ~= true and order.doom or nil
    if strike ~= nil and lead.mp >= strike.mp then
        scene.blows[#scene.blows + 1] = { cost = strike.cost, rate = strike.cost * strike.rate, spell = strike.spell, mark = strike.mark }
    end
    if doom ~= nil and lead.mp >= doom.mp then
        scene.blows[#scene.blows + 1] = { cost = doom.spend(lead) / math.max(1, lead.hp), rate = doom.cost * doom.rate, spell = doom.spell, kills = true }
    end
    for _, mob in pairs(crew.mobs) do
        local hits = {}
        for index, blow in ipairs(scene.blows) do
            hits[index] = blow.rate * tactics.harm(crew, mob, 1000, blow.spell, blow.mark) / 1000
        end
        scene.mobs[#scene.mobs + 1] = {
            oid = mob.oid,
            key = mob.y * width + mob.x,
            hp = mob.hp,
            due = math.max(0, mob.acted + mob.period - crew.now, (mob.still or 0) - crew.now),
            period = mob.period,
            damage = tactics.bear(crew, ward, (mob.damage or 0) * (1000 + (crew.swell or 0)) // 1000),
            hits = hits,
            swing = tactics.harm(crew, mob, lead.swing or 0),
        }
    end
    table.sort(scene.mobs, function(left, right) return tostring(left.oid) < tostring(right.oid) end)
    local holds = {}
    for _, mob in ipairs(scene.mobs) do
        holds[mob.key] = mob
    end
    local crushed = crush(scene, holds, scene.start)
    scene.guard   = crushed > 0 and #scene.blows > 0 and guard(crew, lead, order, crushed) / crushed or 1
    return scene
end

local function strain(scene, mob, hp, harm)
    local best = mob.swing / math.max(1, scene.rest)
    for index in ipairs(scene.blows) do
        best = math.max(best, math.min(mob.hp, mob.hits[index] * hp) / scene.beat)
    end
    return best > 0 and mob.hp / best or huge
end

local function route(scene, me, holds, hp)
    local map, width       = scene.map, scene.width
    local costs, prev, done = { [me] = 0 }, {}, {}
    local heap, size       = { me }, 1
    local function less(left, right)
        return costs[left] < costs[right] or (costs[left] == costs[right] and left < right)
    end
    while size > 0 do
        local key  = heap[1]
        heap[1]    = heap[size]
        heap[size] = nil
        size       = size - 1
        local at   = 1
        while true do
            local least = at
            for child = at * 2, at * 2 + 1 do
                if child <= size and less(heap[child], heap[least]) then
                    least = child
                end
            end
            if least == at then
                break
            end
            heap[at], heap[least], at = heap[least], heap[at], least
        end
        if done[key] == nil then
            done[key] = true
            if scene.goals[key] or scene.roomy[key] then
                local path, goal = {}, key
                while key ~= me do
                    path[#path + 1] = key
                    key             = prev[key]
                end
                return path, goal, costs[goal]
            end
            for direction = 1, 4 do
                local tx, _, to = field.walk(map, key % width, key // width, direction)
                if tx ~= nil and done[to] == nil and scene.walls[to] == nil and scene.steps[to] ~= nil then
                    local mob  = holds[to]
                    local cost = costs[key] + scene.pace + (mob ~= nil and scene.goals[to] == nil and strain(scene, mob, hp) or 0)
                    if cost < huge and (costs[to] == nil or cost < costs[to]) then
                        costs[to], prev[to] = cost, key
                        size                = size + 1
                        heap[size]          = to
                        local spot          = size
                        while spot > 1 and less(heap[spot], heap[spot // 2]) do
                            heap[spot], heap[spot // 2], spot = heap[spot // 2], heap[spot], spot // 2
                        end
                    end
                end
            end
        end
    end
    return nil
end

function M.trial(scene, roll, limit)
    local width       = scene.width
    local holds, mobs = {}, {}
    for index, mob in ipairs(scene.mobs) do
        mobs[index]    = { key = mob.key, hp = mob.hp, due = mob.due, period = mob.period, damage = mob.damage, hits = mob.hits, swing = mob.swing }
        holds[mob.key] = mobs[index]
        mobs[index].oid = mob.oid
    end
    local now, me, hp    = 0, scene.start, scene.hp
    local free, swung    = scene.free, 0
    local felled, first  = 0, nil
    local cut            = nil
    local path           = route(scene, me, holds, hp)
    local mapped         = true
    while now < limit do
        if scene.goals[me] or scene.roomy[me] or path == nil then
            break
        end
        if free <= now then
            local to  = path[#path]
            local mob = to ~= nil and holds[to] or nil
            if mob ~= nil and scene.goals[to] then
                return { at = me, after = now, hp = hp, felled = felled, first = first, cut = cut }
            elseif mob ~= nil and mapped == false then
                path   = route(scene, me, holds, hp)
                mapped = true
            elseif mob ~= nil then
                first       = first or mob.oid
                local worst = crush(scene, holds, me)
                local pick, most = nil, 0
                for index, blow in ipairs(scene.blows) do
                    local hit = math.min(mob.hp, mob.hits[index] * hp)
                    if hit > most and hp * (1 - blow.cost) > (blow.kills and hit >= mob.hp and worst - mob.damage or worst) * scene.guard then
                        pick, most = blow, hit
                    end
                end
                if swung <= now then
                    mob.hp, swung = mob.hp - mob.swing, now + scene.rest
                end
                if pick ~= nil then
                    mob.hp, hp = mob.hp - most, hp * (1 - pick.cost)
                end
                free = now + scene.beat
                if mob.hp <= 0 then
                    holds[mob.key], mob.gone, felled, mapped = nil, true, felled + 1, false
                    cut                                      = cut or free
                end
            elseif to ~= nil then
                me, path[#path], mapped = to, nil, false
                free                    = now + scene.pace
            end
        end
        local after = free > now and free or now + 1
        for _, mob in ipairs(mobs) do
            if mob.gone == nil and mob.due <= now then
                mob.due      = now + mob.period
                local x, y   = mob.key % width, mob.key // width
                local dx, dy = me % width - x, me // width - y
                local ax, ay = abs(dx), abs(dy)
                if ax + ay == 1 then
                    hp = hp - mob.damage
                elseif scene.still == false and ax <= scene.sight.x and ay <= scene.sight.y then
                    local level   = dx ~= 0 and (dx > 0 and 2 or 4) or nil
                    local plumb   = dy ~= 0 and (dy > 0 and 3 or 1) or nil
                    local lead    = ax >= ay and level or plumb
                    local spare   = lead == level and plumb or level
                    local moved   = false
                    local rolled  = roll() * 4 // 1 + 1
                    local options = { lead or rolled, spare or rolled, rolled }
                    for _, direction in ipairs(options) do
                        local tx, _, key = field.walk(scene.map, x, y, direction)
                        if moved == false and tx ~= nil and holds[key] == nil and key ~= me and scene.walls[key] == nil then
                            holds[mob.key], mob.key, holds[key], moved = nil, key, mob, true
                        end
                    end
                end
            end
            after = mob.gone == nil and math.min(after, math.max(mob.due, now + 1)) or after
        end
        if hp <= 0 then
            return { after = now, hp = 0, felled = felled, first = first, dead = true }
        end
        hp  = math.min(scene.most, hp + scene.heal * (after - now))
        now = after
    end
    if scene.goals[me] or scene.roomy[me] then
        return { at = me, after = now, hp = hp, felled = felled, first = first, cut = cut }
    end
    return { at = me, after = math.min(now, limit), hp = hp, felled = felled, first = first, cut = cut, lost = true }
end

local function press(scene, key)
    local sum, open = 0, 0
    for _, mob in ipairs(scene.mobs) do
        sum = sum + mob.damage / math.max(1, mob.period)
    end
    for direction = 1, 4 do
        local tx, _, to = field.walk(scene.map, key % scene.width, key // scene.width, direction)
        open            = tx ~= nil and scene.walls[to] == nil and open + 1 or open
    end
    return sum / math.max(1, #scene.mobs) * math.min(open, #scene.mobs)
end

function M.worth(scene, trial, view)
    if trial.dead then
        return -view.cost * trial.after
    end
    local each  = view.each * (scene.still and 1 or tactics.room(scene.map, trial.at % scene.width, trial.at // scene.width))
    local best  = view.held * each * view.scale(trial.hp) - view.cost * trial.after
    local delay = math.max(0, trial.after - view.far)
    local flow  = scene.heal - press(scene, trial.at)
    local moves = trial.stays ~= true and trial.lost ~= true
    local times = {}
    for _, after in ipairs(view.sure) do
        times[#times + 1] = math.max(after, trial.after)
    end
    for index, after in pairs(view.fetched) do
        times[#times + 1] = math.max(moves and view.led[index] ~= nil and math.min(after, view.led[index] + delay) or after, trial.after)
    end
    for index, after in pairs(moves and view.led or {}) do
        times[#times + 1] = view.fetched[index] == nil and math.max(after + delay, trial.after) or nil
    end
    for _, after in ipairs(moves and view.freed or {}) do
        times[#times + 1] = trial.after + after
    end
    table.sort(times)
    for count = 1, math.min(#times, view.room) do
        local after = times[count]
        local hp    = math.min(scene.most, trial.hp + flow * (after - trial.after))
        if hp <= 0 then
            break
        end
        best = math.max(best, (view.held + count) * each * view.scale(hp) - view.cost * after)
    end
    return best
end

function M.stay(scene, hp, view)
    return M.worth(scene, { at = scene.start, after = 0, hp = hp, stays = true }, view)
end

local function hopes(scene, view)
    local ring = {}
    for _, mob in ipairs(scene.mobs) do
        for direction = 1, 4 do
            local tx, _, key = field.walk(scene.map, scene.start % scene.width, scene.start // scene.width, direction)
            ring[mob.key]    = tx ~= nil and key == mob.key and mob or ring[mob.key]
        end
    end
    local path, goal, after = route(scene, scene.start, ring, scene.most)
    return path ~= nil and M.worth(scene, { at = goal, after = after, hp = scene.most }, view) or -huge
end

local function pays(error, apart, count, cost)
    local free, ratio = count - 1, 1 / math.sqrt(math.pi)
    for known = 1, free - 1 do
        ratio = known / 2 / ratio
    end
    local more = 1
    while more * cost < error do
        local shift = error * math.sqrt(more / (count + more))
        if free == 1 or shift * ratio * math.sqrt(free / math.pi) / (free - 1) * (1 + (apart / shift) ^ 2 / free) ^ ((1 - free) / 2) > more * cost then
            return true
        end
        more = more * 2
    end
    return false
end

function M.weigh(crew, lead, order, trail, view)
    local scene = M.scene(crew, lead, order, trail)
    local stay  = M.stay(scene, scene.hp, view)
    local reach = (view.held + view.room) * view.each * view.scale(scene.most)
    local limit = view.cost > 0 and (reach - stay) / view.cost or 0
    local seed  = crew.now // 1 + scene.start
    local sum, square, count, spent = 0, 0, 0, 0
    local firsts, best = {}, nil
    local through, blood, felled = 0, 0, 0
    local cut                    = 0
    if limit <= 0 or #scene.mobs == 0 or hopes(scene, view) <= stay then
        return { worth = stay, stay = stay, count = 0, scene = scene }
    end
    while true do
        count       = count + 1
        local trial = M.trial(scene, dice(seed + count * 7919), limit)
        local worth = M.worth(scene, trial, view)
        sum, square = sum + worth, square + worth * worth
        spent       = spent + trial.after
        felled      = felled + trial.felled
        through     = through + ((trial.lost or trial.dead) and 0 or 1)
        blood       = blood + trial.hp / scene.most
        cut         = cut + (trial.cut or trial.after)
        if trial.first ~= nil then
            firsts[trial.first] = (firsts[trial.first] or 0) + 1
            best                = (best == nil or firsts[trial.first] > firsts[best]) and trial.first or best
        end
        if scene.still then
            break
        end
        if count > 1 then
            local mean  = sum / count
            local error = math.sqrt(math.max(0, square / count - mean * mean) / (count - 1))
            if pays(error, abs(mean - stay), count, view.cost * scene.beat) == false then
                break
            end
        end
    end
    return { worth = sum / count, stay = stay, count = count, oid = best, through = through / count, after = spent / count, hp = blood / count, felled = felled / count, cut = cut / count, scene = scene }
end

return M
