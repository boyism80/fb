local growth   = require("crew.data.growth")
local hunting  = require("crew.data.hunting")
local job      = require("crew.data.job")
local learning = require("crew.data.learning")
local shops    = require("crew.data.market").shops
local tutorial = require("crew.data.tutorial")

local M = {}

function M.gains()
    return true
end

function M.dress()
    return {}
end

function M.value()
    return function()
        return 0
    end
end

local function stages(class, beast, level, spell, cost, horizon)
    local last, lessons = horizon, {}
    for _, entry in ipairs(M.lessons(class, beast)) do
        if entry.name == spell and entry.level > level and (last == nil or entry.level < last) then
            last = entry.level
        end
    end
    local levels = growth[class] or {}
    last         = last or #levels
    local marks  = { level }
    for _, entry in ipairs(M.lessons(class, beast)) do
        if entry.money <= cost and entry.name ~= spell then
            lessons[#lessons + 1] = entry
            if entry.level > level and entry.level < last and marks[#marks] ~= entry.level then
                marks[#marks + 1] = entry.level
            end
        end
    end
    table.sort(marks)
    marks[#marks + 1] = last
    return marks, lessons, levels
end

function M.spared(class, beast, level, money, spell, cost, rate, horizon)
    local marks, lessons, levels = stages(class, beast, level, spell, cost, horizon)
    local wage                   = rate(nil, level, nil, money)
    if wage == nil or wage.money <= 0 then
        return nil
    end
    local earn = wage.money * wage.lap
    local wait = math.max(0, cost - money) / wage.money
    local sum = 0
    for index = 1, #marks - 1 do
        local from, to = marks[index], marks[index + 1]
        if levels[from] == nil or levels[to] == nil or to <= from then
            break
        end
        local known = {}
        for _, entry in ipairs(lessons) do
            if entry.level <= from then
                known[#known + 1] = entry.name
            end
        end
        local plain = rate(nil, from, known, money + earn)
        local with  = rate(spell, from, known, math.max(0, money - cost) + earn)
        plain, with = plain ~= nil and plain.rate or nil, with ~= nil and with.rate or nil
        if plain == nil or with == nil or plain <= 0 then
            return nil
        end
        local span = (levels[to].exp - levels[from].exp) / plain
        local left = math.max(0, span - wait)
        wait       = math.max(0, wait - span)
        sum        = sum + left * (1 - plain / math.max(with, plain))
        if with < plain then
            break
        end
    end
    return sum
end

function M.kit(brain, bot, seen)
    local death = brain:death(bot)
    local kept  = brain:recall(bot, "kit")
    if kept ~= nil and death ~= nil and (death.left or 0) > 0 then
        return kept
    end
    local wear  = seen.wear or {}
    local base  = (brain:recall(bot, "wearing") or {}).base or {}
    local found = require("crew.errand").kit(brain:worn(bot), brain:inventory(bot), function(name)
        return brain:item(name)
    end, function(name)
        local left = wear[name]
        return ((brain:item(name) or {}).repair or 0) == 0 and left ~= nil and left <= math.max(0, (base[name] or 100) - left)
    end, M.value(brain, bot))
    brain:remember(bot, "kit", found)
    return found
end

function M.judge(brain, bot)
    local seen = brain:observe(bot)
    if brain:recall(bot, "grows") ~= true or seen.ghost == true then
        return
    end
    local kit, names = M.kit(brain, bot, seen), {}
    for kind, name in pairs(kit) do
        names[#names + 1] = kind .. "=" .. name
    end
    for index, slot in ipairs(brain:worn(bot)) do
        names[#names + 1] = index .. "=" .. tostring(slot.names[1])
    end
    table.sort(names)
    local kept  = brain:recall(bot, "pledge") or {}
    local stamp = string.format("%d:%d:%s", seen.level or 0, #(seen.spells or {}), table.concat(names, ","))
    if kept.stamp == stamp then
        return
    end
    kept.stamp = stamp
    for _, art in ipairs(tutorial.arts) do
        if kept[art.spell] == nil then
            kept[art.spell] = M.gains(brain, bot, art.spell, art.price)
        end
    end
    kept.paid = {}
    for _, entry in ipairs(M.open(seen)) do
        if entry.money > 0 then
            kept.paid[entry.name] = M.gains(brain, bot, entry.name, entry.money, entry.npc ~= nil and { entry.npc } or nil)
        end
    end
    kept.gear = M.dress(brain, bot, kit)
    brain:remember(bot, "pledge", kept)
end

function M.spares()
    return true
end

local floors = {}
for _, bundle in ipairs(hunting.bundles) do
    for _, floor in ipairs(bundle.floors) do
        if floor.name:sub(- #tutorial.floor) == tutorial.floor then
            floors[floor.map] = true
        end
    end
end
M.floors = floors

function M.calling(name)
    local strikers, menders = 0, 0
    for _, weight in pairs(job.attackers) do
        strikers = strikers + weight
    end
    for _, weight in pairs(job.healers) do
        menders = menders + weight
    end
    local shares, total = {}, 0
    for index, class in ipairs(job.scroll) do
        local share   = (job.attackers[class] or 0) * job.party.attackers * menders + (job.healers[class] or 0) * job.party.healers * strikers
        shares[index] = share
        total         = total + share
    end
    local sum = 0
    for at = 1, #name do
        sum = sum + name:byte(at)
    end
    local left = sum % total
    for index, class in ipairs(job.scroll) do
        if left < shares[index] then
            return class, index
        end
        left = left - shares[index]
    end
    return job.scroll[1], 1
end

function M.school(class, name)
    if class ~= "NONE" then
        return class
    end
    return (M.calling(name))
end

local function known(seen)
    local found = {}
    for _, learned in ipairs(seen.spells or {}) do
        found[learned.name] = true
    end
    return found
end

local courses = {}

function M.lessons(class, beast)
    local key   = string.format("%s:%d", tostring(class), beast)
    local found = courses[key]
    if found == nil then
        found = {}
        for _, entry in ipairs(learning[class] or {}) do
            found[#found + 1] = {
                name = entry.names[#entry.names > 1 and beast + 1 or 1],
                level = entry.level,
                money = entry.money,
                materials = entry.materials,
                npc = entry.npc,
                picks =
                    entry.picks
            }
        end
        courses[key] = found
    end
    return found
end

function M.open(seen)
    local learned, found = known(seen), {}
    for _, entry in ipairs(M.lessons(seen.class, seen.beast)) do
        if learned[entry.name] == nil and entry.level <= (seen.level or 0) then
            found[#found + 1] = entry
        end
    end
    return found
end

local function worth(value)
    return value == true and math.huge or type(value) == "number" and value or nil
end

local function pledged(brain, bot, spell)
    return (worth((brain:recall(bot, "pledge") or {})[spell]) or 0) > 0
end

function M.ledger(brain, bot, seen)
    local learned, early, late = known(seen), {}, {}
    local missed               = (brain:recall(bot, "lesson") or {}).missed or {}
    local kept, bought         = brain:recall(bot, "pledge") or {}, {}
    local paid                 = kept.paid or {}
    for _, entry in ipairs(M.open(seen)) do
        if entry.money == 0 or paid[entry.name] == nil or worth(paid[entry.name]) >= 0 then
            local list      = entry.level < job.level and entry.money == 0 and early or late
            list[#list + 1] = { kind = "learn", entry = entry }
        end
    end
    for _, art in ipairs(tutorial.arts) do
        local held = (bot:item_count(art.item) or 0) > 0
        local key  = string.format("art:%s:%d:%s", art.spell, seen.level or 0, tostring(held))
        if learned[art.spell] == nil and missed[key] == nil and pledged(brain, bot, art.spell) then
            bought[#bought + 1] = { kind = "art", art = art, held = held, key = key, worth = worth(kept[art.spell]) }
        end
    end
    for _, pick in ipairs(kept.gear or {}) do
        if (bot:item_count(pick.name) or 0) == 0 then
            bought[#bought + 1] = { kind = "gear", pick = pick, worth = pick.worth }
        end
    end
    table.sort(bought, function(one, other)
        return one.worth > other.worth
    end)
    for _, line in ipairs(bought) do
        early[#early + 1] = line
    end
    for _, line in ipairs(late) do
        early[#early + 1] = line
    end
    return early
end

local function afforded(brain, bot, seen, takings)
    local found, stock = {}, {}
    if brain:recall(bot, "grows") ~= true then
        return found
    end
    local money  = math.max(0, (seen.money or 0) + (takings or 0))
    local free   = (seen.capacity or 0) - (seen.bag or 0)
    local bought = {}
    for _, line in ipairs(M.ledger(brain, bot, seen)) do
        local entry = line.kind == "learn" and line.entry or line.kind == "gear" and { name = line.pick.name, money = 0, materials = { [line.pick.name] = 1 } } or
            { money = line.held and 0 or line.art.price, materials = {} }
        local cost, lacks, used, slots = entry.money, {}, {}, 0
        for name, count in pairs(entry.materials) do
            stock[name] = stock[name] or bot:item_count(name) or 0
            used[name]  = math.min(count, stock[name])
            local short = count - used[name]
            local shop  = shops[name] or (line.kind == "gear" and { price = line.pick.price, capacity = 1, npcs = line.pick.npcs } or nil)
            if short > 0 then
                local room        = shop ~= nil and shop.capacity - (bot:item_count(name) or 0) - (bought[name] or 0) or 0
                cost              = shop ~= nil and short <= room and cost + short * shop.price or math.huge
                slots             = slots + (((bot:item_count(name) or 0) + (bought[name] or 0)) == 0 and 1 or 0)
                lacks[#lacks + 1] = {
                    name = name,
                    count = short,
                    price = shop ~= nil and shop.price or 0,
                    capacity = shop ~= nil and shop.capacity or 0,
                    npcs = shop ~= nil and
                        shop.npcs or {}
                }
            end
        end
        if cost <= money and slots <= free and (line.kind == "learn" or line.kind == "gear") then
            money             = money - cost
            free              = free - slots
            found[#found + 1] = { name = entry.name, lacks = lacks, fee = entry.money }
            for name, count in pairs(used) do
                stock[name] = stock[name] - count
            end
            for _, lack in ipairs(lacks) do
                bought[lack.name] = (bought[lack.name] or 0) + lack.count
            end
        elseif line.kind == "art" or line.kind == "gear" then
            money = cost <= money and money - cost or 0
        end
    end
    return found
end

function M.wants(brain, bot, seen, takings)
    local found, merged, fees = {}, {}, 0
    for _, lesson in ipairs(afforded(brain, bot, seen, takings)) do
        fees = fees + lesson.fee
        for _, lack in ipairs(lesson.lacks) do
            local kept = merged[lack.name]
            if kept == nil then
                kept              = { name = lack.name, count = 0, price = lack.price, capacity = lack.capacity, npcs = lack.npcs }
                merged[lack.name] = kept
                found[#found + 1] = kept
            end
            kept.count = kept.count + lack.count
        end
    end
    return found, fees
end

function M.farmed(brain, bot, seen)
    local found = {}
    if brain:recall(bot, "grows") ~= true then
        return found
    end
    for _, entry in ipairs(M.open(seen)) do
        for name, count in pairs(entry.materials) do
            local short = count - (bot:item_count(name) or 0)
            if shops[name] == nil and short > 0 then
                found[name] = math.max(found[name] or 0, short)
            end
        end
    end
    return found
end

function M.coming(brain, bot, seen)
    local found = {}
    for _, lesson in ipairs(afforded(brain, bot, seen)) do
        found[lesson.name] = true
    end
    return found
end

local function study(brain, bot, seen, memo)
    local level, money = seen.level or 0, seen.money or 0
    local missed       = memo.missed or {}
    for _, line in ipairs(M.ledger(brain, bot, seen)) do
        if line.kind == "art" then
            local price = line.held and 0 or line.art.price
            if money >= price then
                return { kind = "art", art = line.art, buy = line.held == false, key = line.key, lasting = true }
            end
            money = 0
        elseif line.kind == "gear" then
            money = money >= line.pick.price and money - line.pick.price or 0
        else
            local entry   = line.entry
            local stocked = entry.money <= money
            for name, count in pairs(entry.materials) do
                stocked = stocked and (bot:item_count(name) or 0) >= count
            end
            local key = string.format("learn:%s:%d", entry.name, level)
            if stocked and missed[key] == nil then
                return { kind = "learn", class = seen.class, spell = entry.name, npc = entry.npc, picks = entry.picks, key = key, lasting = true }
            end
        end
    end
    return nil
end

local function slain(name)
    local found = {}
    for id, count in pairs(require("crew.online").slain[name] or {}) do
        found[id] = count
    end
    return found
end

local function met(brain, bot, seen, rule, memo)
    local ready = true
    if rule.eat ~= nil then
        ready = ready and (bot:item_count(rule.eat.name) or 0) >= rule.eat.count
    end
    if rule.wield ~= nil then
        local worn = false
        for _, slot in ipairs(brain:worn(bot)) do
            for _, name in ipairs(slot.names) do
                worn = worn or name == rule.wield
            end
        end
        ready = ready and worn
    end
    if rule.floor == true then
        ready = ready and floors[bot:map()] == true
    end
    if rule.kills ~= nil then
        local now, base = slain(bot:name()), memo.base or {}
        for id, goal in pairs(rule.kills) do
            ready = ready and (now[id] or 0) - (base[id] or 0) >= goal
        end
    end
    if rule.level ~= nil then
        ready = ready and (seen.level or 0) >= rule.level
    end
    if rule.calling == true then
        ready = ready and (seen.level or 0) >= job.level and (bot:item_count(job.offering.name) or 0) >= job.offering.count
    end
    return ready
end

function M.awaited(bot)
    local found, held = {}, false
    for _, scroll in ipairs(tutorial.scrolls) do
        held = held or (bot:item_count(scroll.item) or 0) > 0
        for name, count in pairs(held and scroll.gives or {}) do
            found[name] = (found[name] or 0) + count
        end
    end
    return found
end

function M.saving(brain, bot, seen)
    if brain:recall(bot, "grows") ~= true then
        return 0
    end
    local most = 0
    for _, line in ipairs(M.ledger(brain, bot, seen)) do
        if line.kind == "art" and line.held == false and M.spares(brain, bot, line.art.price) then
            most = math.max(most, line.art.price)
        elseif line.kind == "gear" and M.spares(brain, bot, line.pick.price) then
            most = math.max(most, line.pick.price)
        end
    end
    return most
end

function M.due(brain, bot)
    local seen = brain:observe(bot)
    if seen.ghost == true or brain:recall(bot, "grows") ~= true then
        return nil
    end
    local held = nil
    for _, scroll in ipairs(tutorial.scrolls) do
        if held == nil and (bot:item_count(scroll.item) or 0) > 0 then
            held = scroll
        end
    end
    local memo         = brain:recall(bot, "lesson") or {}
    local class, index = M.calling(bot:name())
    local map, level   = bot:map(), seen.level or 0
    local step         = nil
    if held ~= nil then
        local ready     = met(brain, bot, seen, held, memo)
        local servicing = brain:recall(bot, "servicing")
        local key       = string.format("%s:%d:%s:%s", held.item, level, tostring(ready), tostring(held.kills ~= nil and servicing ~= nil and servicing.at))
        if memo.opened ~= held.item then
            step = { kind = "scroll", item = held.item, open = true, key = "open:" .. key, answers = held.calling == true and { index } or held.answers }
        elseif ready or (held.kills ~= nil and servicing ~= nil) then
            step = { kind = "scroll", item = held.item, key = key, eat = held.eat, answers = held.calling == true and { index } or held.answers }
        end
    end
    if step ~= nil and memo.tried == step.key then
        step = nil
    end
    if step == nil and seen.class == "NONE" and level >= job.level and (bot:item_count(job.offering.name) or 0) >= job.offering.count then
        step = { kind = "enroll", class = class, key = string.format("enroll:%d:%d", level, map) }
    end
    if step == nil and held == nil and seen.class == "NONE" and brain:npc(bot, tutorial.guide[1]) ~= nil then
        step = { kind = "greet", key = string.format("greet:%d", map) }
    end
    if step ~= nil and memo.tried == step.key then
        step = nil
    end
    if step == nil and seen.class ~= "NONE" and require("crew.trip").floors[map] ~= true then
        step = study(brain, bot, seen, memo)
    end
    return step
end

function M.ready(brain, bot, seen)
    if seen.ghost == true or brain:recall(bot, "grows") ~= true then
        return nil
    end
    local memo = brain:recall(bot, "lesson") or {}
    if seen.class == "NONE" then
        local enrolls = (seen.level or 0) >= job.level and (bot:item_count(job.offering.name) or 0) >= job.offering.count
        local calling = enrolls and string.format("enroll:%d", seen.level or 0) or nil
        return calling ~= memo.left and calling or nil
    end
    local step = study(brain, bot, seen, memo)
    local key  = step ~= nil and step.key or nil
    if key == nil then
        local lack = M.wants(brain, bot, seen)[1]
        key        = lack ~= nil and string.format("buy:%s:%d", lack.name, seen.level or 0) or nil
    end
    if key == memo.left then
        return nil
    end
    return key
end

function M.depart(brain, bot)
    local key = M.ready(brain, bot, brain:observe(bot))
    if key ~= nil then
        M.left(brain, bot, key)
    end
end

function M.left(brain, bot, key)
    local memo = brain:recall(bot, "lesson") or {}
    memo.left  = key
    brain:remember(bot, "lesson", memo)
end

function M.mark(brain, bot, step, failed)
    local memo = brain:recall(bot, "lesson") or {}
    if step.open == true and failed ~= true then
        memo.opened = step.item
        memo.base   = slain(bot:name())
    end
    if step.lasting == true and failed == true then
        memo.missed           = memo.missed or {}
        memo.missed[step.key] = true
    else
        memo.tried = step.key
    end
    brain:remember(bot, "lesson", memo)
end

return M
