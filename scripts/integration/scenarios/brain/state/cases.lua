local expect   = require("integration.lib.expect")
local gear     = require("integration.lib.gear")
local protocol = require("integration.protocol")
local quest    = require("integration.lib.quest_dialog")
local hunting  = require("crew.data.hunting")
local profiles = require("integration.scenarios.brain.state.profiles")
local resp     = require("integration.response")
local option   = require("integration.lib.option")
local live     = require("integration.scenarios.brain.state.live")

local M = {}

local TIMEOUT           = 120000
local TAVERN            = 29
local TAVERN_REACH      = 2
local START             = { map = "국내성", x = 15, y = 107 }
local STRIKER           = { hp = 10 }
local SUPPLIER          = { money = 1000, mp = 300 }
local SELLER            = { spare = "목도" }
local UNREACHABLE_WATCH = 3000
local WARMUP            = 3000
local PROFILE_SETTLE    = 2000
local PROFILE_SYNC      = 10000

local spot = START

function M.start(x, y, map)
    spot = { map = map or START.map, x = x, y = y }
end

local function enter(ctx, index)
    local bot     = ctx:bot(index)
    local current = id2map(bot:map())
    bot:map_move(spot.map, spot.x, spot.y)
    if current == nil or current:name() ~= spot.map then
        if expect.arrive(ctx, index, spot.map, TIMEOUT) == false then
            return nil
        end
    end
    return ctx:bot(index)
end

local function stage(ctx, index)
    local bot = ctx:bot(index)
    gear.strip(bot, { "WEAPON" })
    bot:clear_inventory()
    bot:clear_all_spells()
    bot:class("전사")
    bot:chat("/레벨바꾸기 5")
    bot:chat("/힘바꾸기 10")
    return enter(ctx, index)
end

local function history(mind, bot)
    local lines = {}
    local tasks = {}
    for _, entry in ipairs(mind:states(bot) or {}) do
        table.insert(lines, string.format("%s/%s(%s)", entry.name, entry.task, entry.reason))
        tasks[entry.task] = (tasks[entry.task] or 0) + 1
    end
    return table.concat(lines, " -> "), tasks
end

local function finish(ctx, index, mind, name, passed, detail)
    local summary = string.format("%s history=%s", detail, (history(mind, ctx:bot(index))))
    expect.release(ctx, index, mind, TIMEOUT)
    if passed then
        log("debug", string.format("[brain:state:%s] SUCCESS %s", name, summary))
    else
        log("fatal", string.format("[brain:state:%s] FAILED %s", name, summary))
    end
    return passed
end

local function bind(mind, bot)
    return {
        route = function(maps)
            local at = bot:position() or { 0, 0 }
            return mind:route(bot, { maps = maps }, { perilous = {}, shunned = {} }, { map = bot:map(), x = at[1], y = at[2], level = bot:level() })
        end,
        floor = function(map, x, y)
            local grid = mind:grid(map)
            if grid == nil or x < 0 or y < 0 or x >= grid.width or y >= grid.height then
                return false
            end
            return string.byte(grid.blocked, y * grid.width + x + 1) == 0
        end,
        warp  = function(map, x, y)
            return mind:warp_at(map, x, y)
        end,
        land  = function(from, map)
            local grid = from ~= nil and mind:grid(from) or nil
            for _, warp in ipairs(grid ~= nil and grid.warps or {}) do
                if warp.dest == map and warp.ax ~= nil and mind:warp_at(map, warp.ax, warp.ay) == false then
                    return { x = warp.ax, y = warp.ay }
                end
            end
            return nil
        end,
        open  = function(map)
            local grid = mind:grid(map)
            if grid == nil then
                return nil
            end
            local cx, cy = grid.width // 2, grid.height // 2
            local best   = nil
            for y = 0, grid.height - 1 do
                for x = 0, grid.width - 1 do
                    local gap = math.abs(x - cx) + math.abs(y - cy)
                    if string.byte(grid.blocked, y * grid.width + x + 1) == 0 and mind:warp_at(map, x, y) ~= true and (best == nil or gap < best.gap) then
                        best = { x = x, y = y, gap = gap }
                    end
                end
            end
            return best
        end,
        steps = function(map, x, y, goals)
            return mind:steps(map, x, y, goals, nil, nil)
        end,
    }
end

function M.tripper(ctx, index, watch)
    local bot = ctx:bot(index)
    gear.strip(bot, { "WEAPON" })
    bot:clear_inventory()
    bot:clear_all_spells()
    bot:class("주술사")
    bot:chat("/레벨바꾸기 10")
    bot:chat(string.format("/금전 %d", SUPPLIER.money))
    bot = enter(ctx, index)
    if bot == nil then
        return false
    end
    bot:set_max_hp_mp(bot:base_hp(), SUPPLIER.mp)
    bot:set_current_hp_mp(bot:base_hp(), SUPPLIER.mp)
    local mind    = brain.new()
    local watched = 0
    local function drunk()
        local total = 0
        for name, item in pairs(require("crew.data.items")) do
            if (item.mp or 0) > 0 and (item.hp or 0) <= 0 and require("crew.data.market").shops[name] ~= nil then
                total = total + ctx:bot(index):item_count(name)
            end
        end
        return total
    end
    ctx:bot(index):brain(mind, { seed = 1, persona = { hunt = 1 }, memory = { traced = true } })
    while watched < watch and (drunk() < 1 or ctx:bot(index):item_count("노란비서") < 1) do
        ctx:sleep(1000)
        watched = watched + 1000
    end
    local drinks, scrolls = drunk(), ctx:bot(index):item_count("노란비서")
    local _, tasks        = history(mind, ctx:bot(index))
    return finish(ctx, index, mind, "tripper", drinks >= 1 and scrolls >= 1 and tasks.TRIP ~= nil,
        string.format("drinks=%d scrolls=%d watched=%ds map=%d money=%d", drinks, scrolls, watched // 1000, ctx:bot(index):map(), ctx:bot(index):money()))
end

local SLOTS          = { "WEAPON", "ARMOR", "SHIELD", "HELMET", "LEFT_HAND", "RIGHT_HAND" }
local PROFILE_TOP    = 5
local PROFILE_REPEAT = 20
local PROFILE_MONEY  = 100000
local PROFILE_STOCK  = {
    { name = "동동주", count = 1, copies = 25, uses = 200 },
    { name = "홍주", count = 1, copies = 3, uses = 100 },
    { name = "마법의시약", count = 100 },
    { name = "팔과탕", count = 50 },
    { name = "노란비서", count = 200 },
}
local FEMALE_ARMOR   = {
    ["검황의영혼"] = "검황의심장",
    ["귀검의영혼"] = "귀검의심장",
    ["현인의영혼"] = "현인의심장",
    ["진인의영혼"] = "진인의심장",
    ["파란색장삼"] = "파란색여자통옷",
}

local function fitted(bot, name)
    if name == nil then
        return nil
    end
    if bot:gender() == "FEMALE" then
        name = (string.gsub(name, "남자", "여자"))
        name = FEMALE_ARMOR[name] or name
    end
    return name
end

local function dress(ctx, index, profile)
    local bot = ctx:bot(index)
    gear.strip(bot, SLOTS)
    bot:clear_inventory()
    bot:clear_all_spells()
    bot:class(profile.class)
    if profile.beast ~= nil then
        bot:beast(profile.beast)
    end
    bot:chat(string.format("/레벨바꾸기 %d", profile.level))
    if profile.exp ~= nil then
        bot:chat(string.format("/경험치 %d", profile.exp))
    end
    bot:chat(string.format("/힘바꾸기 %d", profile.str))
    bot:chat(string.format("/지력바꾸기 %d", profile.int))
    bot:chat(string.format("/민첩바꾸기 %d", profile.dex))
    bot:chat(string.format("/금전 %d", M.money or profile.money or PROFILE_MONEY))
    bot:set_max_hp_mp(profile.hp, profile.mp)
    bot:set_current_hp_mp(profile.hp, profile.mp)
    bot:learn_spells(profile.spells)
    for _, slot in ipairs(SLOTS) do
        local name = fitted(ctx:bot(index), profile.gear[slot])
        if name ~= nil then
            ctx:bot(index):create_item(name, 1)
            expect.within(ctx, PROFILE_SETTLE, function()
                return ctx:bot(index):item_count(name) > 0
            end)
            local held = ctx:bot(index):item_slot(name)
            if held ~= nil then
                ctx:bot(index):equip(held)
                expect.within(ctx, PROFILE_SETTLE, function()
                    return ctx:bot(index):item_count(name) == 0
                end)
            end
        end
    end
    if M.wear ~= nil then
        bot:chat(string.format("/내구도 %d", M.wear))
    end
    local held = {}
    for _, entry in ipairs(profile.bag or {}) do
        held[#held + 1] = entry
    end
    for _, entry in ipairs(profile.bag == nil and (M.stock or PROFILE_STOCK) or {}) do
        held[#held + 1] = entry
    end
    for _, stock in ipairs(held) do
        for _ = 1, stock.copies or 1 do
            local before = ctx:bot(index):item_count(stock.name)
            local gain   = stock.uses or stock.count
            ctx:bot(index):create_item(stock.name, stock.count)
            expect.within(ctx, PROFILE_SETTLE, function()
                return ctx:bot(index):item_count(stock.name) >= before + gain
            end)
        end
    end
    ctx:sleep(PROFILE_SETTLE)
    local synced = false
    for _ = 1, 3 do
        synced = synced or brain.new():sync(ctx:bot(index), PROFILE_SYNC) == true
    end
    if synced == false then
        error("dress: no self_info answer for " .. tostring(profile.name))
    end
    local current = ctx:bot(index)
    local wearing = {}
    for _, slot in ipairs(brain.new():worn(current)) do
        wearing[slot.type] = slot.names[1]
    end
    for _, slot in ipairs(SLOTS) do
        local name = fitted(current, profile.gear[slot])
        if name ~= nil and wearing[slot] ~= name then
            log("debug",
                string.format("[brain:dress] %s %s wanted=%s worn=%s held=%d level=%d str=%s", profile.name, slot, name,
                    tostring(wearing[slot]), current:item_count(name), current:level(), tostring(profile.str)))
        end
    end
    return current
end

local function profiled(name)
    for _, profile in ipairs(profiles) do
        if profile.name == name then
            return profile
        end
    end
    local ok, chained = pcall(require, "integration.scenarios.brain.state.chain")
    for _, profile in ipairs(ok and chained or {}) do
        if profile.name == name then
            return profile
        end
    end
    return nil
end

local function members(text)
    local names = {}
    local first = true
    for line in string.gmatch(text or "", "[^\n]+") do
        local name = first == false and string.match(line, "^%s+%*?%s*(%S+)%s*$") or nil
        if name ~= nil then
            names[name] = true
        end
        first = false
    end
    return names
end

local function inside(facts, map)
    local route = facts.route({ map })
    local last  = route ~= nil and route.path ~= nil and route.path[#route.path] or nil
    if last == nil or last.dest ~= map then
        return {}
    end
    local tiles = {}
    for dy = -TAVERN_REACH, TAVERN_REACH do
        for dx = -TAVERN_REACH, TAVERN_REACH do
            local x, y = last.ax + dx, last.ay + dy
            if x >= 0 and y >= 0 and facts.floor(map, x, y) and not facts.warp(map, x, y) then
                table.insert(tiles, { x = x, y = y, range = 0, gap = math.abs(dx) + math.abs(dy) })
            end
        end
    end
    local steps = facts.steps(map, last.ax, last.ay, tiles)
    local open  = {}
    for index, tile in ipairs(tiles) do
        if steps[index] ~= false then
            table.insert(open, tile)
        end
    end
    table.sort(open, function(left, right)
        if left.gap ~= right.gap then
            return left.gap < right.gap
        end
        return left.y < right.y or (left.y == right.y and left.x < right.x)
    end)
    return open
end

function M.pairing(ctx, names, form)
    local minds = {}
    local crew  = {}
    for index, name in ipairs(names) do
        local slot = index - 1
        if stage(ctx, slot) == nil then
            log("fatal", string.format("[crew:pair] %s FAILED stage", name))
            return false
        end
        dress(ctx, slot, profiled(name))
        option.set_option(ctx:bot(slot), "GROUP", true, "그룹허가")
        crew[ctx:bot(slot):name()] = true
    end
    for index = 1, #names do
        minds[index] = brain.new()
        ctx:bot(index - 1):brain(minds[index], { seed = index, persona = { hunt = 1 }, memory = { crew = crew, traced = true } })
    end
    local began  = os.time()
    local formed = expect.within(ctx, form, function()
        for index = 1, #names do
            local seen = members(minds[index]:observe(ctx:bot(index - 1)).group)
            for other = 1, #names do
                if other ~= index and seen[ctx:bot(other - 1):name()] == nil then
                    return false
                end
            end
        end
        return true
    end)
    local took   = os.time() - began
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    log(formed and "debug" or "fatal", string.format("[crew:pair] %s %s formed=%s took=%.0fs", table.concat(names, "+"), formed and "SUCCESS" or "FAILED", tostring(formed), took))
    return formed
end

function M.afar(ctx, name, form)
    if stage(ctx, 0) == nil then
        log("fatal", string.format("[crew:afar] %s FAILED stage", name))
        return false
    end
    dress(ctx, 0, profiled(name))
    option.set_option(ctx:bot(0), "GROUP", true, "그룹허가")
    local mind = brain.new()
    ctx:bot(0):brain(mind, { seed = 1, persona = { hunt = 1 }, memory = { traced = true } })
    local began  = os.time()
    local formed = expect.within(ctx, form, function()
        return next(members(mind:observe(ctx:bot(0)).group)) ~= nil
    end)
    local took   = os.time() - began
    expect.release(ctx, 0, mind, TIMEOUT)
    log(formed and "debug" or "fatal", string.format("[crew:afar] %s %s formed=%s took=%.0fs", name, formed and "SUCCESS" or "FAILED", tostring(formed), took))
    return formed
end

local IDLE = 5000

local function idler()
    local kept = {}
    return function(key, bot, mind, seen, now)
        local here = bot:position()
        local sign = string.format("%s:%d:%d:%.0f:%.0f:%.0f", tostring(bot:map()), here[1], here[2], seen.money or 0, seen.exp or 0, seen.level or 0)
        local held = kept[key]
        local cast = held ~= nil and (seen.mp or 0) < held.mp
        for _, activity in ipairs(mind:activities(bot) or {}) do
            cast = cast or activity == "attack" or activity == "swing" or activity == "cast"
        end
        if held ~= nil then
            held.mp = seen.mp or 0
        end
        if held ~= nil and held.sign == sign and cast == false then
            if held.told == false and now - held.since >= IDLE then
                held.told       = true
                local ok, state = pcall(function()
                    return mind:state(bot)
                end)
                state           = ok and state or {}
                held.reason     = string.format("%s/%s", tostring(state.name), tostring(state.reason))
                log("debug", string.format("[crew:idle] bot=%s map=%s at=%d,%d state=%s ghost=%s dialog=%s", bot:name(), tostring(bot:map()), here[1], here[2], held.reason,
                    tostring(seen.ghost == true), tostring(seen.dialog == true)))
            end
            return
        end
        if held ~= nil and held.told == true then
            log("debug", string.format("[crew:idle] bot=%s ended=%.0fs state=%s", bot:name(), (now - held.since) / 1000, held.reason))
        end
        kept[key] = { sign = sign, since = now, told = false, mp = seen.mp or 0 }
    end
end

local function snapshot(bot, mind, label)
    local ok, seen = pcall(function()
        mind:sync(bot, PROFILE_SYNC)
        return mind:observe(bot)
    end)
    if ok == false or seen == nil then
        return
    end
    if seen.ghost == true then
        log("debug", string.format("[crew:state:skipped] %s ghost", label))
        return
    end
    local spells = {}
    for _, learned in ipairs(seen.spells or {}) do
        spells[#spells + 1] = string.format("%q", learned.name)
    end
    local gear = {}
    for _, slot in ipairs(mind:worn(bot) or {}) do
        if slot.names ~= nil and slot.names[1] ~= nil then
            gear[#gear + 1] = string.format("%s = %q", slot.type, slot.names[1])
        end
    end
    table.sort(gear)
    local supplied = {}
    for _, stock in ipairs(PROFILE_STOCK) do
        supplied[stock.name] = stock.uses ~= nil and stock or nil
    end
    local names = {}
    for name in pairs(require("crew.data.items")) do
        names[name] = true
    end
    for _, mob in pairs(hunting.mobs or {}) do
        for _, drop in ipairs(mob.drops or {}) do
            names[drop.name] = true
        end
    end
    local held, stacks = {}, {}
    for _, item in ipairs(mind:inventory(bot) or {}) do
        local base, uses = string.match(item.name or "", "^(.-)%[(%d+)%]")
        base             = base or item.name or ""
        held[base]       = (held[base] or 0) + (uses ~= nil and tonumber(uses) or (item.count or 1))
        if uses == nil then
            local size         = item.count or 1
            stacks[base]       = stacks[base] or {}
            stacks[base][size] = (stacks[base][size] or 0) + 1
        end
    end
    local bag = {}
    for name in pairs(names) do
        local count = held[name] or 0
        local kind  = supplied[name]
        if count > 0 and kind ~= nil then
            bag[#bag + 1] = string.format("{ name = %q, count = %d, copies = %d, uses = %d }", name, kind.count, math.ceil(count / kind.uses), kind.uses)
        elseif count > 0 then
            for size, copies in pairs(stacks[name] or { [count] = 1 }) do
                bag[#bag + 1] = copies > 1 and string.format("{ name = %q, count = %d, copies = %d }", name, size, copies) or string.format("{ name = %q, count = %d }", name, size)
            end
        end
    end
    table.sort(bag)
    log("debug", string.format(
        "[crew:state] { name = %q, class = %q, level = %d, exp = %.0f, money = %.0f, hp = %.0f, mp = %.0f, str = %d, int = %d, dex = %d, spells = { %s }, gear = { %s }, bag = { %s } }",
        label, tostring(seen.class), seen.level or 0, seen.exp or 0, seen.money or 0, seen.max_hp or 0, seen.max_mp or 0, bot:str() or 0, bot:int() or 0, bot:dex() or 0,
        table.concat(spells, ", "), table.concat(gear, ", "), table.concat(bag, ", ")))
end

function M.roaming(ctx, names, watch, solo, grown, ground)
    local minds, crew = {}, {}
    for index, name in ipairs(names) do
        local slot = index - 1
        if stage(ctx, slot) == nil then
            log("fatal", string.format("[crew:roam] %s FAILED stage", name))
            return false
        end
        dress(ctx, slot, profiled(name))
        local seen = brain.new():observe(ctx:bot(slot))
        ctx:bot(slot):set_current_hp_mp(seen.max_hp, seen.max_mp)
        option.set_option(ctx:bot(slot), "GROUP", true, "그룹허가")
        crew[ctx:bot(slot):name()] = true
    end
    local unit = live.open(ctx, 0, names, 0)
    for index = 1, #names do
        minds[index] = brain.new()
        ctx:bot(index - 1):brain(minds[index],
            { seed = index, persona = { hunt = 1 }, memory = { crew = crew, traced = true, grows = grown, ground = ground, ledger = { since = unit.since } } })
    end
    local told, fought, grouped, watched = {}, 0, 0, 0
    local purse                          = {}
    local idle                           = idler()
    local halts, waits                   = {}, {}
    unit.halts, unit.waits               = halts, waits
    unit.crew                            = function(bot, mind)
        local ok, seen = pcall(function()
            return mind:observe(bot)
        end)
        return ok and seen ~= nil and members(seen.group) or {}
    end
    while watched < watch do
        for index = 1, #names do
            local bot      = ctx:bot(index - 1)
            local ok, seen = pcall(function()
                return minds[index]:observe(bot)
            end)
            if ok and seen ~= nil then
                idle(index, bot, minds[index], seen, watched)
                if purse[index] == nil then
                    local had = {}
                    for _, learned in ipairs(seen.spells or {}) do
                        had[learned.name] = true
                    end
                    purse[index] = { money = seen.money or 0, level = seen.level or 0, spells = #(seen.spells or {}), had = had, exp = seen.exp or 0 }
                end
                purse[index].fell   = purse[index].fell or minds[index]:falls(bot)
                purse[index].deaths = minds[index]:falls(bot) - purse[index].fell
                purse[index].now    = seen.money or 0
                purse[index].grown  = seen.level or 0
                purse[index].gained = seen.exp or 0
                purse[index].known  = #(seen.spells or {})
                purse[index].new    = {}
                for _, learned in ipairs(seen.spells or {}) do
                    if purse[index].had[learned.name] == nil then
                        purse[index].new[#purse[index].new + 1] = learned.name
                    end
                end
            end
            local mates = {}
            for mate in pairs(ok and seen ~= nil and members(seen.group) or {}) do
                mates[#mates + 1] = mate
            end
            table.sort(mates)
            local plan   = require("crew.online").plans[bot:name()] or minds[index]:recall(bot, "course")
            local acting = false
            for _, activity in ipairs(minds[index]:activities(bot) or {}) do
                acting = acting or activity == "attack" or activity == "swing" or activity == "cast"
            end
            fought     = fought + (acting and 1 or 0)
            grouped    = grouped + (#mates > 1 and 1 or 0)
            local line = string.format("mates=%s ground=%s map=%s ghost=%s", table.concat(mates, "+"), type(plan) == "table" and tostring(plan.name) or "-", tostring(bot:map()),
                tostring(ok and seen ~= nil and seen.ghost == true))
            if told[index] ~= line then
                told[index] = line
                log("debug", string.format("[crew:roam] t=%d %s bot=%s %s", watched // 1000, names[index], bot:name(), line))
            end
        end
        live.sample(unit, minds)
        ctx:sleep(1000)
        watched = watched + 1000
    end
    for index = 1, #names do
        local kept = purse[index] or {}
        log("debug",
            string.format("[crew:purse] %s bot=%s money=%s->%s level=%s->%s exp=%s->%s spells=%s->%s learned=%s", names[index], ctx:bot(index - 1):name(), tostring(kept.money),
                tostring(kept.now),
                tostring(kept.level), tostring(kept.grown), tostring(kept.exp), tostring(kept.gained), tostring(kept.spells), tostring(kept.known),
                table.concat(kept.new or {}, ",")))
        snapshot(ctx:bot(index - 1), minds[index], names[index])
    end
    local deaths, stalled = 0, {}
    for index = 1, #names do
        local kept = purse[index] or {}
        deaths     = deaths + (kept.deaths or 0)
        if grown == true and (kept.grown or 0) <= (kept.level or 0) and (kept.known or 0) <= (kept.spells or 0) and (kept.now or 0) <= (kept.money or 0) then
            stalled[#stalled + 1] = names[index]
        end
        if halts[index] ~= nil then
            stalled[#stalled + 1] = string.format("%s:%s:%.0fs", names[index], halts[index].reason, halts[index].span / 1000)
        end
        if waits[index] ~= nil then
            log("debug", string.format("[crew:wait] %s reason=%s longest=%.0fs", names[index], waits[index].reason, waits[index].span / 1000))
        end
    end
    log("debug", string.format("[crew:roam] verdict deaths=%d stalled=%s", deaths, table.concat(stalled, ",")))
    local passed = (fought > 0 or grown == true) and (solo == true or grouped > 0) and deaths == 0 and #stalled == 0
    live.close(unit, minds, passed)
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    log(passed and "debug" or "fatal", string.format("[crew:roam] %s fought=%d grouped=%d watched=%ds", passed and "SUCCESS" or "FAILED", fought, grouped, watched // 1000))
    return passed
end

local TUTORIAL = { map = "낙랑의방", x = 6, y = 6, hp = 50, mp = 35, quests = { 193, 224, 225, 226, 227, 228, 229 } }

function M.careers(ctx, count, watch, per)
    local script  = require("integration.lib.script_step")
    local calling = require("crew.lesson").calling
    local slots   = {}
    local taken   = {}
    for slot = 0, count - 1 do
        local class = calling(ctx:bot(slot):name())
        if (taken[class] or 0) < (per or 1) then
            taken[class]      = (taken[class] or 0) + 1
            slots[#slots + 1] = { slot = slot, class = class }
        end
    end
    for _, class in ipairs(require("crew.data.job").scroll) do
        if taken[class] == nil then
            log("fatal", string.format("[crew:career] FAILED no bot of %d is called to %s", count, class))
            return false
        end
    end
    for _, entry in ipairs(slots) do
        local bot = ctx:bot(entry.slot)
        gear.strip(bot, SLOTS)
        bot:clear_inventory()
        bot:clear_all_spells()
        bot:class("평민")
        bot:chat("/레벨바꾸기 1")
        bot:chat("/경험치 0")
        bot:chat("/힘바꾸기 3")
        bot:chat("/지력바꾸기 3")
        bot:chat("/민첩바꾸기 3")
        bot:chat("/금전 0")
        bot:set_max_hp_mp(TUTORIAL.hp, TUTORIAL.mp)
        bot:set_current_hp_mp(TUTORIAL.hp, TUTORIAL.mp)
        for _, id in ipairs(TUTORIAL.quests) do
            script.run_script(bot, "test/integration", "set_quest", "career_" .. id, tostring(id), "none")
        end
        bot:map_move(TUTORIAL.map, TUTORIAL.x, TUTORIAL.y)
        if expect.arrive(ctx, entry.slot, TUTORIAL.map, TIMEOUT) == false then
            log("fatal", "[crew:career] FAILED stage")
            return false
        end
    end
    ctx:sleep(PROFILE_SETTLE)
    for _, entry in ipairs(slots) do
        local bot = ctx:bot(entry.slot)
        bot:request(resp.internal_info, protocol.self_info(), function() return true end, TIMEOUT)
        entry.mind = brain.new()
        bot:brain(entry.mind, { seed = entry.slot + 1, persona = { hunt = 1 }, memory = { traced = true, grows = true } })
    end
    local watched = 0
    local idle    = idler()
    while watched < watch do
        for _, entry in ipairs(slots) do
            local bot      = ctx:bot(entry.slot)
            local ok, seen = pcall(function()
                return entry.mind:observe(bot)
            end)
            if ok and seen ~= nil then
                idle(entry.slot, bot, entry.mind, seen, watched)
                entry.deaths = (entry.deaths or 0) + ((seen.ghost == true and entry.ghost ~= true) and 1 or 0)
                entry.ghost  = seen.ghost == true
                local names  = {}
                for _, spell in ipairs(seen.spells or {}) do
                    names[#names + 1] = spell.name
                end
                table.sort(names)
                local plan = entry.mind:recall(bot, "course")
                local mates = {}
                for mate in pairs(members(seen.group)) do
                    mates[#mates + 1] = mate
                end
                table.sort(mates)
                local line = string.format("level=%d class=%s spells=%s ground=%s ghost=%s mates=%s", seen.level or 0, tostring(seen.class), table.concat(names, ","),
                    type(plan) == "table" and tostring(plan.name) or "-", tostring(seen.ghost == true), #mates > 0 and table.concat(mates, "+") or "-")
                if entry.told ~= line then
                    entry.told  = line
                    entry.level = seen.level or 0
                    log("debug",
                        string.format("[crew:career] t=%d want=%s bot=%s %s map=%s money=%d", watched // 1000, entry.class, bot:name(), line, tostring(bot:map()), seen.money or 0))
                end
            end
        end
        ctx:sleep(1000)
        watched = watched + 1000
    end
    local passed = #slots > 0
    for _, entry in ipairs(slots) do
        snapshot(ctx:bot(entry.slot), entry.mind, entry.class)
        expect.release(ctx, entry.slot, entry.mind, TIMEOUT)
        passed = passed and (entry.level or 0) > 1 and (entry.deaths or 0) == 0
        log("debug", string.format("[crew:career] END want=%s deaths=%d %s", entry.class, entry.deaths or 0, tostring(entry.told)))
    end
    log(passed and "debug" or "fatal", string.format("[crew:career] %s bots=%d watched=%ds", passed and "SUCCESS" or "FAILED", #slots, watched // 1000))
    return passed
end

function M.tutoring(ctx, watch, money, grown)
    local script = require("integration.lib.script_step")
    local bot    = ctx:bot(0)
    gear.strip(bot, SLOTS)
    bot:clear_inventory()
    bot:clear_all_spells()
    bot:class("평민")
    bot:chat("/레벨바꾸기 1")
    bot:chat("/경험치 0")
    bot:chat("/힘바꾸기 3")
    bot:chat("/지력바꾸기 3")
    bot:chat("/민첩바꾸기 3")
    bot:chat(string.format("/금전 %d", money or 0))
    bot:set_max_hp_mp(TUTORIAL.hp, TUTORIAL.mp)
    bot:set_current_hp_mp(TUTORIAL.hp, TUTORIAL.mp)
    for _, id in ipairs(TUTORIAL.quests) do
        script.run_script(bot, "test/integration", "set_quest", "tutoring_" .. id, tostring(id), "none")
    end
    bot:map_move(TUTORIAL.map, TUTORIAL.x, TUTORIAL.y)
    if expect.arrive(ctx, 0, TUTORIAL.map, TIMEOUT) == false then
        log("fatal", "[crew:tutor] FAILED stage")
        return false
    end
    ctx:sleep(PROFILE_SETTLE)
    bot = ctx:bot(0)
    bot:request(resp.internal_info, protocol.self_info(), function() return true end, TIMEOUT)
    local mind = brain.new()
    bot:brain(mind, { seed = 1, persona = { hunt = 1 }, memory = { traced = true, grows = true } })
    local told, watched, classed = nil, 0, false
    while watched < watch and (classed == false or grown == true) do
        bot            = ctx:bot(0)
        local ok, seen = pcall(function()
            return mind:observe(bot)
        end)
        if ok and seen ~= nil then
            local scroll = "-"
            for index = 1, 8 do
                if bot:item_count("낙랑의두루마리" .. index) > 0 then
                    scroll = tostring(index)
                end
            end
            local plan = mind:recall(bot, "course")
            local line = string.format("scroll=%s level=%d class=%s map=%s money=%d acorns=%d spells=%d ground=%s", scroll, seen.level or 0, tostring(seen.class),
                tostring(bot:map()),
                (seen.money or 0) // 100 * 100, bot:item_count("도토리") // 20 * 20, #(seen.spells or {}), type(plan) == "table" and tostring(plan.name) or "-")
            if told ~= line then
                told = line
                log("debug", string.format("[crew:tutor] t=%d %s", watched // 1000, line))
            end
            classed = classed or seen.class ~= "NONE"
        end
        ctx:sleep(1000)
        watched = watched + 1000
    end
    expect.release(ctx, 0, mind, TIMEOUT)
    log(classed and "debug" or "fatal", string.format("[crew:tutor] %s watched=%ds last=%s", classed and "SUCCESS" or "FAILED", watched // 1000, tostring(told)))
    return classed
end

local MEASURE_WATCH = 120000

local function bundle_named(name)
    for _, bundle in ipairs(hunting.bundles) do
        if bundle.name == name then
            return bundle
        end
    end
end

local function doorway(facts, map)
    local spot = inside(facts, map)[1]
    if spot ~= nil then
        return spot
    end
    local route = facts.route({ map })
    local last  = route ~= nil and route.path ~= nil and route.path[#route.path] or nil
    return last ~= nil and last.dest == map and { x = last.ax, y = last.ay } or nil
end

local function place_at(ctx, slot, map, spot)
    local model = id2map(map)
    ctx:bot(slot):map_move(model:name(), spot.x, spot.y)
    return expect.within(ctx, TIMEOUT, function()
        local here = id2map(ctx:bot(slot):map())
        local at   = ctx:bot(slot):position()
        return here ~= nil and here:name() == model:name() and at ~= nil and at[1] == spot.x and at[2] == spot.y
    end)
end

local function place_map(ctx, slot, facts, map)
    if id2map(map) == nil then
        return false
    end
    local spot = doorway(facts, map) or facts.open(map)
    return spot ~= nil and place_at(ctx, slot, map, spot)
end

local function on_bundle(bot, bundle)
    local map = bot:map()
    for _, floor in ipairs(bundle.floors) do
        if floor.map == map then
            return true
        end
    end
    return false
end

function M.arena(ctx, names, hub, mob, count, watch, crewing, ground, fall, onward, litter)
    for index, name in ipairs(names) do
        local slot = index - 1
        if stage(ctx, slot) == nil then
            log("fatal", string.format("[crew:arena] %s FAILED stage", name))
            return false
        end
        dress(ctx, slot, profiled(name))
        local seen = brain.new():observe(ctx:bot(slot))
        ctx:bot(slot):set_current_hp_mp(seen.max_hp, seen.max_mp)
        option.set_option(ctx:bot(slot), "GROUP", true, "그룹허가")
    end
    for index = 2, #names do
        if ctx:bot(0):invite_group(ctx:bot(index - 1)) == false then
            log("fatal", string.format("[crew:arena] FAILED invite %s", names[index]))
            return false
        end
    end
    local probe = brain.new()
    local facts = bind(probe, ctx:bot(0))
    local keeper = count > 0 and #names or nil
    if keeper ~= nil then
        if stage(ctx, keeper) == nil or place_map(ctx, keeper, facts, hub) == false then
            log("fatal", "[crew:arena] FAILED keeper")
            return false
        end
        ctx:bot(keeper):chat("/몬스터제거")
        ctx:bot(keeper):map_move(START.map, START.x, START.y)
    end
    local unit  = live.open(ctx, 0, names, 0)
    local minds = {}
    local mates = {}
    for index = 1, #names do
        mates[ctx:bot(index - 1):name()] = true
    end
    for index = 1, #names do
        if place_map(ctx, index - 1, facts, hub) == false then
            log("fatal", string.format("[crew:arena] FAILED place on %s", tostring(hub)))
            return false
        end
        minds[index] = brain.new()
        if ground == nil then
            ctx:bot(index - 1):brain(minds[index], {
                seed = index,
                persona = { hunt = 1 },
                memory = { crewing = crewing or "always", ledger = { since = unit.since } }
            })
        end
    end
    local grid    = probe:grid(hub)
    local spawned = 0
    local function summon(nearest, farthest)
        local at = ctx:bot(0):position()
        for radius = nearest, farthest do
            for dy = -radius, radius do
                for dx = -radius, radius do
                    local x, y = at[1] + dx, at[2] + dy
                    if spawned < count and math.abs(dx) + math.abs(dy) == radius and x >= 0 and y >= 0 and x < grid.width and y < grid.height and
                        grid.blocked:byte(y * grid.width + x + 1) == 0 and grid.warped:byte(y * grid.width + x + 1) == 0 then
                        ctx:bot(keeper):chat(string.format("/몬스터생성 %s %d %d", mob, x, y))
                        spawned = spawned + 1
                    end
                end
            end
        end
    end
    local function wake(index)
        ctx:bot(index - 1):brain(minds[index], {
            seed = index,
            persona = { hunt = 1 },
            memory = { crew = mates, ground = ground, commit = ground, solo = ground, crewing = crewing, traced = true, ledger = { since = unit.since } }
        })
    end
    for index = 1, ground ~= nil and #names or 0 do
        wake(index)
    end
    ctx:sleep(WARMUP)
    if keeper ~= nil and place_map(ctx, keeper, facts, hub) == false then
        log("fatal", "[crew:arena] FAILED keeper")
        return false
    end
    if litter ~= nil and keeper ~= nil then
        ctx:bot(keeper):create_item(litter, 3)
        ctx:bot(keeper):drop_item(ctx:bot(keeper):item_slot(litter), true)
    end
    summon(5, 9)
    if keeper ~= nil and onward ~= true then
        ctx:bot(keeper):map_move(START.map, START.x, START.y)
    end
    local began   = minds[1]:observe(ctx:bot(0)).exp or 0
    local fallen  = {}
    local deaths  = 0
    local lowest  = 1
    local pace    = {}
    local peak    = 0
    local watched = 0
    local outs    = {}
    local floors  = { [hub] = true }
    for _, floor in ipairs((bundle_named(ground) or {}).floors or {}) do
        floors[floor.map] = true
    end
    local risen  = {}
    local before = {}
    local function fell(index)
        local ok, found = pcall(function()
            return minds[index]:falls(ctx:bot(index - 1))
        end)
        return ok and found or nil
    end
    for index = 1, #names do
        before[index] = fell(index)
    end
    local herd   = {}
    local herded = 0
    local function remaining()
        local alive = 0
        for _, mob in ipairs(minds[1]:mobs(ctx:bot(0)) or {}) do
            if herd[mob.oid] == nil and herded < spawned then
                herd[mob.oid] = true
                herded        = herded + 1
            end
            alive = alive + (herd[mob.oid] == true and 1 or 0)
        end
        return alive
    end
    while watched < watch do
        if onward == true and watched % 3000 == 0 then
            ctx:bot(keeper):chat("/몬스터제거")
        end
        if fall ~= nil and (watched == fall.at or watched == fall.again) and place_map(ctx, keeper, facts, hub) then
            ctx:bot(keeper):chat("/죽이기 " .. ctx:bot(fall.index - 1):name())
            ctx:bot(keeper):map_move(START.map, START.x, START.y)
        end
        for index = 1, #names do
            if outs[index] == nil and ctx:bot(index - 1):map() ~= hub then
                outs[index] = watched
            end
            local ok, seen = pcall(function()
                return minds[index]:observe(ctx:bot(index - 1))
            end)
            if ok and seen ~= nil then
                if fallen[index] ~= true and fell(index) ~= before[index] then
                    fallen[index] = true
                    deaths        = deaths + 1
                end
                if seen.ghost ~= true and (seen.max_hp or 0) > 0 then
                    lowest = math.min(lowest, seen.hp / seen.max_hp)
                end
                if seen.ghost ~= true and fallen[index] == true and risen[index] == nil then
                    risen[index] = watched
                end
            end
        end
        local sighted = keeper ~= nil and remaining() or #(minds[1]:mobs(ctx:bot(0)) or {})
        peak          = math.max(peak, sighted)
        for kills = peak - sighted, 1, -1 do
            pace[kills] = pace[kills] or watched
        end
        live.sample(unit, minds)
        ctx:sleep(1000)
        watched = watched + 1000
    end
    local times  = {}
    local felled = 0
    for kills = 1, peak do
        times[kills] = pace[kills] ~= nil and tostring(pace[kills] // 1000) or "-"
        felled       = felled + (pace[kills] ~= nil and 1 or 0)
    end
    local left   = keeper ~= nil and remaining() or #(minds[1]:mobs(ctx:bot(0)) or {})
    local gained = (minds[1]:observe(ctx:bot(0)).exp or 0) - began
    local passed = deaths == 0 and felled > 0 and (keeper == nil or ground ~= nil or left == 0)
    if litter ~= nil then
        local taken = 0
        for index = 1, #names do
            taken = taken + ctx:bot(index - 1):item_count(litter)
        end
        passed = passed and taken > 0
        log("debug", string.format("[crew:arena] litter=%s taken=%d", litter, taken))
    end
    if fall ~= nil then
        local away = {}
        passed     = deaths == 1 and risen[fall.index] ~= nil and felled > 0
        for index = 1, #names do
            away[index] = tostring(ctx:bot(index - 1):map())
            passed      = passed and floors[ctx:bot(index - 1):map()] == true
        end
        log("debug", string.format("[crew:arena] fall index=%d at=%ds raised_at=%s ended_at=%s", fall.index, fall.at // 1000,
            risen[fall.index] ~= nil and tostring(risen[fall.index] // 1000) or "-", table.concat(away, ",")))
    end
    if onward == true then
        local away, ends = {}, {}
        passed           = deaths == 0
        for index = 1, #names do
            away[index] = outs[index] ~= nil and tostring(outs[index] // 1000) or "-"
            ends[index] = tostring(ctx:bot(index - 1):map())
            passed      = passed and outs[index] ~= nil and ends[index] == ends[1]
        end
        log("debug", string.format("[crew:arena] onward out_at=%s ends=%s", table.concat(away, ","), table.concat(ends, ",")))
    end
    live.close(unit, minds, passed)
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    if keeper ~= nil then
        place_map(ctx, keeper, facts, hub)
        ctx:bot(keeper):chat("/몬스터제거")
    end
    log(passed and "debug" or "fatal", string.format("[crew:arena] %s mode=%s map=%s spawned=%d seen=%d left=%d deaths=%d lowest=%.0f%% exp=%d from=%d kills_at=%s watched=%ds",
        passed and "SUCCESS" or "FAILED", tostring(crewing or (ground ~= nil and "hand" or "always")), tostring(hub), spawned, peak, left, deaths, lowest * 100, gained, began,
        table.concat(times, ","), watched // 1000))
    return passed
end

function M.wiped(ctx, names, ground, hub, post, watch)
    for index, name in ipairs(names) do
        local slot = index - 1
        if stage(ctx, slot) == nil then
            log("fatal", string.format("[crew:wiped] %s FAILED stage", name))
            return false
        end
        dress(ctx, slot, profiled(name))
        local seen = brain.new():observe(ctx:bot(slot))
        ctx:bot(slot):set_current_hp_mp(seen.max_hp, seen.max_mp)
        option.set_option(ctx:bot(slot), "GROUP", true, "그룹허가")
    end
    for index = 2, #names do
        if ctx:bot(0):invite_group(ctx:bot(index - 1)) == false then
            log("fatal", string.format("[crew:wiped] FAILED invite %s", names[index]))
            return false
        end
    end
    local probe = brain.new()
    local facts = bind(probe, ctx:bot(0))
    local keeper = #names
    if stage(ctx, keeper) == nil then
        log("fatal", "[crew:wiped] FAILED keeper")
        return false
    end
    dress(ctx, keeper, profiled(names[2]))
    if place_map(ctx, keeper, facts, post) == false then
        log("fatal", "[crew:wiped] FAILED keeper post")
        return false
    end
    local unit  = live.open(ctx, 0, names, 0)
    local minds = {}
    local mates = {}
    for index = 1, #names do
        mates[ctx:bot(index - 1):name()] = true
        if place_map(ctx, index - 1, facts, hub) == false then
            log("fatal", string.format("[crew:wiped] FAILED place on %s", tostring(hub)))
            return false
        end
        minds[index] = brain.new()
    end
    ctx:bot(0):chat("/리스폰")
    for index = 1, #names do
        ctx:bot(index - 1):brain(minds[index], {
            seed = index,
            persona = { hunt = 1 },
            memory = { crew = mates, ground = ground, commit = ground, solo = ground, traced = true, ledger = { since = unit.since } }
        })
    end
    local bundle = bundle_named(ground)
    ctx:sleep(20000)
    local floor = ctx:bot(0):map()
    local once  = {}
    local wiped = expect.within(ctx, 20000, function()
        local fallen = 0
        for index = 1, #names do
            once[index] = once[index] or minds[index]:observe(ctx:bot(index - 1)).ghost == true
            fallen      = fallen + (once[index] and 1 or 0)
        end
        for index = 1, #names do
            if once[index] == false then
                ctx:bot(keeper):chat("/죽이기 " .. ctx:bot(index - 1):name())
            end
        end
        return fallen == #names
    end)
    local down, falls, dead, left, line = {}, {}, {}, {}, nil
    local watched, whole = 0, 0
    for index = 1, #names do
        down[index], falls[index], dead[index] = 0, 0, false
    end
    while watched < watch and whole < 10 do
        local states, up = {}, 0
        for index = 1, #names do
            local bot      = ctx:bot(index - 1)
            local ok, seen = pcall(function()
                return minds[index]:observe(bot)
            end)
            if ok and seen ~= nil then
                local ghost  = seen.ghost == true
                falls[index] = falls[index] + (ghost and dead[index] == false and 1 or 0)
                dead[index]  = ghost
                down[index]  = down[index] + (ghost and 1 or 0)
                if bot:map() ~= floor and left[index] == nil then
                    left[index] = watched // 1000
                end
                up = up + (ghost == false and bot:map() == ctx:bot(0):map() and on_bundle(bot, bundle) and 1 or 0)
                states[index] = string.format("%s[%s hp%d mp%d map%d]", names[index], ghost and "dead" or "up", seen.hp or 0, seen.mp or 0, bot:map())
            else
                states[index] = names[index] .. "[?]"
            end
        end
        local now = table.concat(states, " ")
        if now ~= line then
            log("debug", string.format("[crew:wiped] t=%d %s", watched // 1000, now))
            line = now
        end
        whole = up == #names and whole + 1 or 0
        live.sample(unit, minds)
        ctx:sleep(1000)
        watched = watched + 1000
    end
    local ends = {}
    for index = 1, #names do
        ends[index] = string.format("%s down=%d falls=%d left=%s", names[index], down[index], falls[index], tostring(left[index]))
    end
    local passed = whole >= 10
    live.close(unit, minds, passed)
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    log("debug", string.format("[crew:wiped] %s wiped=%s floor=%s watched=%d %s", passed and "WHOLE" or "BROKEN", tostring(wiped), tostring(floor), watched // 1000, table.concat(ends, " | ")))
    return true
end

function M.fetched(ctx, names, hub, mob, count, reach, rounds, watch)
    for index, name in ipairs(names) do
        local slot = index - 1
        if stage(ctx, slot) == nil then
            log("fatal", string.format("[crew:fetched] %s FAILED stage", name))
            return false
        end
        dress(ctx, slot, profiled(name))
        local seen = brain.new():observe(ctx:bot(slot))
        ctx:bot(slot):set_current_hp_mp(seen.max_hp, seen.max_mp)
        option.set_option(ctx:bot(slot), "GROUP", true, "그룹허가")
    end
    for index = 2, #names do
        if ctx:bot(0):invite_group(ctx:bot(index - 1)) == false then
            log("fatal", string.format("[crew:fetched] FAILED invite %s", names[index]))
            return false
        end
    end
    local probe  = brain.new()
    local facts  = bind(probe, ctx:bot(0))
    local keeper = #names
    if stage(ctx, keeper) == nil or place_map(ctx, keeper, facts, hub) == false then
        log("fatal", "[crew:fetched] FAILED keeper")
        return false
    end
    ctx:bot(keeper):chat("/몬스터제거")
    ctx:bot(keeper):chat(string.format("/레벨바꾸기 %d", profiled(names[1]).level))
    ctx:bot(keeper):set_max_hp_mp(10000, 10000)
    ctx:bot(keeper):set_current_hp_mp(10000, 10000)
    ctx:bot(keeper):learn_spells({ "소환" })
    local unit  = live.open(ctx, 0, names, 0)
    local minds = {}
    for index = 1, #names do
        if place_map(ctx, index - 1, facts, hub) == false then
            log("fatal", string.format("[crew:fetched] FAILED place on %s", tostring(hub)))
            return false
        end
        minds[index] = brain.new()
        ctx:bot(index - 1):brain(minds[index], {
            seed = index,
            persona = { hunt = 1 },
            memory = { crewing = "always", traced = true, ledger = { since = unit.since } },
        })
    end
    ctx:sleep(WARMUP)
    local grid = probe:grid(hub)
    local sort = nil
    for id, kind in pairs(hunting.mobs) do
        sort = kind.name == mob and id or sort
    end
    local function trails(x, y)
        local steps, queue = { [y * grid.width + x] = 0 }, { { x, y } }
        for _, at in ipairs(queue) do
            for _, side in ipairs({ { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }) do
                local nx, ny = at[1] + side[1], at[2] + side[2]
                local key    = ny * grid.width + nx
                if steps[key] == nil and facts.floor(hub, nx, ny) and facts.warp(hub, nx, ny) ~= true then
                    steps[key]        = steps[at[2] * grid.width + at[1]] + 1
                    queue[#queue + 1] = { nx, ny }
                end
            end
        end
        return steps, queue
    end
    local passed = 0
    for round = 1, rounds do
        ctx:bot(keeper):chat("/몬스터제거")
        local at           = ctx:bot(0):position()
        local steps, tiles = trails(at[1], at[2])
        local far          = nil
        for _, tile in ipairs(tiles) do
            far = far or (steps[tile[2] * grid.width + tile[1]] == reach and tile or nil)
        end
        if far == nil then
            log("fatal", string.format("[crew:fetched] FAILED room around %d,%d", at[1], at[2]))
            return false
        end
        local back   = trails(far[1], far[2])
        local stands = {}
        for _, tile in ipairs(tiles) do
            local key    = tile[2] * grid.width + tile[1]
            local detour = steps[key] + (back[key] or math.huge) - reach
            if detour >= 4 and detour <= 8 and math.abs(steps[key] - back[key]) <= reach // 2 then
                stands[#stands + 1] = tile
            end
        end
        if place_at(ctx, keeper, hub, { x = far[1], y = far[2] }) == false then
            log("fatal", string.format("[crew:fetched] FAILED keeper to %d,%d", far[1], far[2]))
            return false
        end
        ctx:bot(keeper):chat("/죽이기 " .. ctx:bot(0):name())
        local waited = 0
        while minds[1]:observe(ctx:bot(0)).ghost ~= true and waited < 5000 do
            ctx:sleep(50)
            waited = waited + 50
        end
        ctx:bot(keeper):send(protocol.spell_cast("INPUT", ctx:bot(keeper):spell_slot("소환"), ctx:bot(0):name(), 0, { 0, 0 }))
        local called = expect.within(ctx, 3000, function()
            local here = ctx:bot(0):position()
            return math.abs(here[1] - far[1]) + math.abs(here[2] - far[2]) <= 2
        end)
        if called == false then
            log("fatal", string.format("[crew:fetched] FAILED summon to %d,%d", far[1], far[2]))
            return false
        end
        for index = 1, math.min(count, #stands) do
            local tile = stands[1 + (index - 1) * #stands // count]
            ctx:bot(keeper):chat(string.format("/몬스터생성 %s %d %d", mob, tile[1], tile[2]))
        end
        local watched, risen, taken = 0, nil, nil
        local still, longest, spot  = 0, 0, nil
        local apart, sighted        = 0, 0
        local death                 = nil
        while watched < watch and taken == nil do
            local seen = minds[1]:observe(ctx:bot(0))
            local here = ctx:bot(0):position()
            death      = minds[1]:death(ctx:bot(0)) or death
            if seen.ghost ~= true and death ~= nil then
                risen       = risen or watched
                local gap   = math.abs(here[1] - death.x) + math.abs(here[2] - death.y)
                apart       = math.max(apart, gap)
                still       = spot ~= nil and spot[1] == here[1] and spot[2] == here[2] and still + 250 or 0
                spot        = here
                longest     = math.max(longest, still)
                local beside = 0
                for _, other in ipairs(minds[1]:mobs(ctx:bot(0)) or {}) do
                    beside = beside + (other.id == sort and 1 or 0)
                end
                sighted = math.max(sighted, beside)
                log("debug", string.format("[crew:fetched] round=%d t=%d at=%d,%d gap=%d left=%s passive=%d", round, watched, here[1], here[2], gap, tostring(death.left), beside))
                local now = minds[1]:death(ctx:bot(0))
                if now == nil or (now.left or 0) <= 0 then
                    taken = watched
                end
            end
            ctx:sleep(250)
            watched = watched + 250
        end
        local scene = apart >= reach // 2 and sighted > 0
        local good  = scene and taken ~= nil
        passed      = passed + (good and 1 or 0)
        log("debug", string.format("[crew:fetched] round=%d %s bot=%s risen=%s taken=%s apart=%d still=%d passive=%d", round, scene == false and "NOSCENE" or good and "TAKEN" or "STUCK",
            ctx:bot(0):name(), tostring(risen), tostring(taken), apart, longest, sighted))
        ctx:sleep(WARMUP)
    end
    live.close(unit, minds, passed == rounds)
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    log(passed == rounds and "debug" or "fatal", string.format("[crew:fetched] %s taken=%d of %d", passed == rounds and "SUCCESS" or "FAILED", passed, rounds))
    return passed == rounds
end

function M.gathering(ctx, names, floor, ground, watch, town)
    for index, name in ipairs(names) do
        local slot = index - 1
        if stage(ctx, slot) == nil then
            log("fatal", string.format("[crew:gate] %s FAILED stage", name))
            return false
        end
        dress(ctx, slot, profiled(name))
        local seen = brain.new():observe(ctx:bot(slot))
        ctx:bot(slot):set_current_hp_mp(seen.max_hp, seen.max_mp)
        option.set_option(ctx:bot(slot), "GROUP", true, "그룹허가")
    end
    for index = 2, #names do
        if ctx:bot(0):invite_group(ctx:bot(index - 1)) == false then
            log("fatal", string.format("[crew:gate] FAILED invite %s", names[index]))
            return false
        end
    end
    local probe  = brain.new()
    local facts  = bind(probe, ctx:bot(0))
    local bundle = bundle_named(ground)
    local inside = {}
    for _, each in ipairs(bundle ~= nil and bundle.floors or {}) do
        inside[each.map] = true
    end
    local gate = nil
    for _, warp in ipairs(probe:grid(floor).warps or {}) do
        local grid = inside[warp.dest] == nil and gate == nil and probe:grid(warp.dest) or nil
        for _, back in ipairs(grid ~= nil and grid.warps or {}) do
            gate = back.dest == floor and warp.dest or gate
        end
    end
    if gate == nil then
        log("fatal", string.format("[crew:gate] FAILED no gate beside %s", tostring(floor)))
        return false
    end
    local unit  = live.open(ctx, 0, names, 0)
    local minds = {}
    local mates = {}
    for index = 1, #names do
        mates[ctx:bot(index - 1):name()] = true
    end
    local function wake(index)
        minds[index] = brain.new()
        ctx:bot(index - 1):brain(minds[index], {
            seed = index,
            persona = { hunt = 1 },
            memory = { crew = mates, ground = ground, commit = ground, solo = ground, traced = true, ledger = { since = unit.since } }
        })
    end
    for index = #names, 1, -1 do
        if place_map(ctx, index - 1, facts, gate) == false then
            log("fatal", string.format("[crew:gate] FAILED place on %s", tostring(gate)))
            return false
        end
        wake(index)
        ctx:sleep(300)
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    for index = #names, town == true and 1 or #names + 1, -1 do
        ctx:bot(index - 1):map_move(START.map, START.x + index, START.y)
    end
    if town == true then
        ctx:sleep(WARMUP)
    end
    for index = #names, 1, -1 do
        wake(index)
    end
    local ins     = {}
    local deaths  = 0
    local fallen  = {}
    local watched = 0
    local entered = 0
    while watched < watch and entered < #names do
        for index = 1, #names do
            if ins[index] == nil and ctx:bot(index - 1):map() == floor then
                ins[index] = watched
                entered    = entered + 1
            end
            local ok, seen = pcall(function()
                return minds[index]:observe(ctx:bot(index - 1))
            end)
            if ok and seen ~= nil and seen.ghost and fallen[index] ~= true then
                fallen[index] = true
                deaths        = deaths + 1
            end
        end
        live.sample(unit, minds)
        ctx:sleep(500)
        watched = watched + 500
    end
    local times  = {}
    local passed = deaths == 0 and entered == #names
    for index = 1, #names do
        times[index] = ins[index] ~= nil and string.format("%.1f", ins[index] / 1000) or "-"
        passed       = passed and ins[index] ~= nil and ins[1] ~= nil and ins[1] <= ins[index]
    end
    live.close(unit, minds, passed)
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    log(passed and "debug" or "fatal", string.format("[crew:gate] %s from=%s gate=%s floor=%s in_at=%s deaths=%d watched=%ds", passed and "SUCCESS" or "FAILED",
        town == true and "town" or "gate", tostring(gate), tostring(floor), table.concat(times, ","), deaths, watched // 1000))
    return passed
end

local function refill(ctx, facts, floors)
    for _, floor in ipairs(floors) do
        if place_map(ctx, 0, facts, floor.map) then
            ctx:bot(0):chat("/리스폰")
            ctx:sleep(200)
        else
            log("debug", string.format("[brain:refill] skipped %s", tostring(floor.map)))
        end
    end
end

local function muster(ctx, names, hub, floors, crewing, free, kits)
    local start = hub
    if start == nil then
        local model = name2map("고균도")
        start = model ~= nil and model:id() or 1596
    end
    for index, name in ipairs(names) do
        local slot = index - 1
        if stage(ctx, slot) == nil then
            log("fatal", string.format("[brain:forced] %s FAILED stage", name))
            return nil
        end
        dress(ctx, slot, profiled(name))
        if crewing ~= nil or free == true then
            local seen = brain.new():observe(ctx:bot(slot))
            ctx:bot(slot):set_current_hp_mp(seen.max_hp, seen.max_mp)
        end
        option.set_option(ctx:bot(slot), "GROUP", true, "그룹허가")
        for _, kit in ipairs(kits ~= nil and kits[index] or {}) do
            ctx:bot(slot):create_item(kit, 1)
        end
    end
    for index = 2, #names do
        if ctx:bot(0):invite_group(ctx:bot(index - 1)) == false then
            log("fatal", string.format("[brain:forced] FAILED invite %s", names[index]))
            return nil
        end
    end
    local probe = brain.new()
    local facts = bind(probe, ctx:bot(0))
    refill(ctx, facts, floors)
    for index = 1, #names do
        if place_map(ctx, index - 1, facts, start) == false then
            log("fatal", string.format("[brain:forced] FAILED place on hub %s", tostring(start)))
            return nil
        end
    end
    return facts, start
end

function M.forced_hunt(ctx, names, ground_name, watch, hub, crewing, free, kits, fall, bars, paces)
    local bundle = bundle_named(ground_name)
    if bundle == nil and free ~= true then
        log("fatal", string.format("[brain:forced] unknown ground %s", tostring(ground_name)))
        return false
    end
    local facts, start = muster(ctx, names, hub, bundle ~= nil and bundle.floors or {}, crewing, free, kits)
    if facts == nil then
        return false
    end
    if fall ~= nil and stage(ctx, #names) == nil then
        log("fatal", "[brain:forced] FAILED keeper")
        return false
    end
    local minds = {}
    local crew  = {}
    for index = 1, #names do
        crew[ctx:bot(index - 1):name()] = true
    end
    local unit = live.open(ctx, 0, names, 0)
    local function coursed()
        local plan = nil
        for index = 1, #names do
            plan = plan or minds[index]:recall(ctx:bot(index - 1), "course")
        end
        return plan
    end
    local function hunting(slot)
        local plan  = free == true and coursed() or nil
        local found = bundle or (plan ~= nil and bundle_named(plan.name) or nil)
        return found ~= nil and on_bundle(ctx:bot(slot), found)
    end
    for index = 1, #names do
        minds[index] = brain.new()
        ctx:bot(index - 1):brain(minds[index], {
            seed = index,
            persona = { hunt = 1 },
            memory = {
                crew = crew,
                ground = free ~= true and ground_name or nil,
                commit = free ~= true and ground_name or nil,
                solo = free ~= true and ground_name or nil,
                crewing = crewing,
                traced = true,
                ledger = { since = unit.since },
            },
        })
    end
    for _ = 1, free == true and 3 or 0 do
        expect.within(ctx, 3000, function()
            return false
        end)
        for index = 1, #names do
            ctx:bot(index - 1):chat("ready")
        end
    end
    local engaged = expect.within(ctx, TIMEOUT * 4, function()
        live.sample(unit, minds)
        if hunting(0) == false then
            return false
        end
        for _, activity in ipairs(minds[1]:activities(ctx:bot(0)) or {}) do
            if activity == "attack" or activity == "swing" or activity == "cast" then
                return true
            end
        end
        return false
    end)
    local stayed  = 0
    local fought  = 0
    local pinned  = 0
    local watched = 0
    local fell    = {}
    local left    = nil
    local first   = nil
    local grave   = nil
    local chosen  = ground_name
    local short   = nil
    while watched < (watch or GROUP_WATCH) and left == nil and short == nil and (grave == nil or grave.back == nil) do
        local spots = {}
        for index = 1, #names do
            spots[index] = ctx:bot(index - 1):map()
        end
        if hunting(0) then
            first = first or spots[1]
        end
        if fall ~= nil and grave == nil and first ~= nil and spots[fall.index] ~= first and hunting(fall.index - 1) then
            local together = true
            for index = 1, #names do
                together = together and spots[index] == spots[fall.index]
            end
            if together and place_map(ctx, #names, facts, spots[fall.index]) then
                grave = { map = spots[fall.index], at = watched }
                ctx:bot(#names):chat("/죽이기 " .. ctx:bot(fall.index - 1):name())
                ctx:bot(#names):map_move(START.map, START.x, START.y)
            end
        end
        if grave ~= nil then
            local ok, seen = pcall(function()
                return minds[fall.index]:observe(ctx:bot(fall.index - 1))
            end)
            local alive    = ok and seen ~= nil and seen.ghost ~= true
            grave.away     = grave.away or (spots[fall.index] ~= grave.map and watched or nil)
            if alive and grave.away ~= nil and spots[fall.index] == first then
                grave.entered = grave.entered or watched
            end
            if alive and grave.entered ~= nil and spots[fall.index] == grave.map then
                grave.back = watched
            end
        end
        for index = 1, grave == nil and #names or 0 do
            local ok, seen = pcall(function()
                return minds[index]:observe(ctx:bot(index - 1))
            end)
            local map = ok and seen ~= nil and ctx:bot(index - 1):map() or nil
            if map ~= nil and seen.ghost then
                fell[index] = fell[index] or map
                if map ~= fell[index] then
                    left = string.format("%s ghost %s->%s", names[index], tostring(fell[index]), tostring(map))
                end
            elseif map ~= nil then
                if fell[index] ~= nil and map ~= fell[index] then
                    left = string.format("%s revived %s->%s", names[index], tostring(fell[index]), tostring(map))
                end
                fell[index] = nil
            end
        end
        if hunting(0) then
            stayed = stayed + 1
        end
        for index = 1, #names do
            for _, activity in ipairs(minds[index]:activities(ctx:bot(index - 1)) or {}) do
                if activity == "attack" or activity == "swing" or activity == "cast" then
                    fought = fought + 1
                end
            end
        end
        local plan = coursed()
        chosen     = chosen or (plan ~= nil and plan.name or nil)
        if plan ~= nil and (free == true or plan.name == ground_name) then
            pinned = pinned + 1
        end
        for index = 1, #names do
            local book = minds[index]:recall(ctx:bot(index - 1), "ledger")
            for spell, hits in pairs(type(book) == "table" and book.since == unit.since and book.hits or {}) do
                for order, hit in ipairs(hits) do
                    if short == nil and (bars or {})[spell] ~= nil and hit < bars[spell] then
                        short = string.format("%s %s#%d hit=%d bar=%d", names[index], spell, order, hit, bars[spell])
                    end
                end
            end
        end
        live.sample(unit, minds)
        ctx:sleep(1000)
        watched = watched + 1000
    end
    local sways = { loot = 0, other = 0 }
    for index = 1, #names do
        local kept = minds[index]:recall(ctx:bot(index - 1), "sways")
        for cause, count in pairs(sways) do
            sways[cause] = count + (type(kept) == "table" and kept.since == unit.since and kept[cause] or 0)
        end
    end
    local pacing = (sways.loot + sways.other) * 60000 / math.max(1, watched * #names)
    local steady = paces == nil or pacing <= paces
    local passed = engaged and stayed > 0 and fought > 0 and pinned > 0 and left == nil and short == nil and steady and (fall == nil or (grave ~= nil and grave.back ~= nil))
    if fall ~= nil then
        log("debug", string.format("[brain:grave] first=%s map=%s fell=%s entered=%s back=%s", tostring(first), tostring(grave ~= nil and grave.map or nil),
            tostring(grave ~= nil and grave.at // 1000 or nil), tostring(grave ~= nil and grave.entered ~= nil and grave.entered // 1000 or nil),
            tostring(grave ~= nil and grave.back ~= nil and grave.back // 1000 or nil)))
    end
    live.close(unit, minds, passed)
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    log(passed and "debug" or "fatal", string.format("[brain:forced] %s ground=%s hub=%s engaged=%s stayed=%ds fought=%d pinned=%d watched=%ds left=%s short=%s pacing=%.1f/%s loot=%d other=%d",
        passed and "SUCCESS" or "FAILED", tostring(chosen), tostring(start), tostring(engaged), stayed, fought, pinned,
        watched // 1000, tostring(left), tostring(short), pacing, tostring(paces), sways.loot, sways.other))
    return passed
end

local function arm(ctx, profile, blasts, spell)
    local spells = {}
    for _, name in ipairs(profile.spells) do
        local other = false
        for _, blast in ipairs(blasts) do
            other = other or (blast == name and blast ~= spell)
        end
        if other == false then
            spells[#spells + 1] = name
        end
    end
    ctx:bot(0):clear_all_spells()
    ctx:bot(0):learn_spells(spells)
    return expect.within(ctx, TIMEOUT, function()
        local known = {}
        for _, learned in ipairs(brain.new():observe(ctx:bot(0)).spells or {}) do
            known[learned.name] = true
        end
        for _, blast in ipairs(blasts) do
            if (known[blast] == true) ~= (blast == spell) then
                return false
            end
        end
        for _, name in ipairs(spells) do
            if known[name] ~= true then
                return false
            end
        end
        return true
    end)
end

local function renew(ctx, slot)
    local bot  = ctx:bot(slot)
    local mind = brain.new()
    bot:chat("/버프해제")
    bot:chat("/쿨타임초기화")
    local bare = expect.within(ctx, TIMEOUT, function()
        return #(mind:observe(bot).buffs or {}) == 0
    end)
    local online = require("crew.online")
    online.cooling[bot:name()], online.delays[bot:name()] = nil, nil
    local told = require("crew.post").posted[bot:name()]
    if told ~= nil then
        told.waits, told.buffs, told.buff_left = {}, {}, {}
        mind:post(bot, told)
    end
    local seen = mind:observe(bot)
    bot:set_current_hp_mp(seen.max_hp, seen.max_mp)
    return bare
end

local function relocate(ctx, slot)
    local bot = ctx:bot(slot)
    local at  = bot:position()
    local sys = brain.new()
    for _, entry in ipairs(at ~= nil and sys:roster(bot, { bot:name() }) or {}) do
        local told = entry.profile
        if entry.name == bot:name() and type(told) == "table" then
            told.world                 = { map = bot:map(), x = at[1], y = at[2] }
            told.self.hp, told.self.mp = told.self.max_hp, told.self.max_mp
            told.self.ghost            = false
            for _, order in ipairs({ "go", "urge", "onward", "lead", "blast", "spared", "fled", "flight", "doing", "task" }) do
                told[order] = nil
            end
            sys:post(bot, told)
        end
    end
end

local function thaw(ctx)
    local longest = 0
    for _, spell in pairs(require("crew.data.spells").spells) do
        if spell.paralysis == true then
            longest = math.max(longest, spell.buff_time or 0)
        end
    end
    ctx:sleep(longest * 1000)
end

local function volley(ctx, names, ground_name, unit, crew, blasts, map, left)
    local minds = {}
    for index = 1, #names do
        minds[index] = brain.new()
    end
    for index = 1, #names do
        ctx:bot(index - 1):brain(minds[index], {
            seed = index,
            persona = { hunt = 1 },
            memory = { crew = crew, ground = ground_name, commit = ground_name, solo = ground_name, traced = true, ledger = { since = unit.since } },
        })
    end
    local ending, hit, waited, fell = nil, 0, 0, false
    while waited < left and (ending == nil or fell) do
        fell = false
        for index = 1, #names do
            fell = fell or minds[index]:observe(ctx:bot(index - 1)).ghost == true
        end
        local shots = nil
        for index = 1, #names do
            local book = minds[index]:recall(ctx:bot(index - 1), "ledger")
            for _, blast in ipairs(type(book) == "table" and book.since == unit.since and blasts or {}) do
                local own = (book.hits or {})[blast]
                shots     = own ~= nil and #own > 0 and own or shots
            end
        end
        if ending == nil and shots ~= nil and #shots > 0 then
            ending, hit = "fired", shots[1]
        elseif ending == nil and fell then
            ending = "dead"
        elseif ending == nil and ctx:bot(0):map() ~= map then
            ending = "left"
        end
        if ending == nil or fell then
            ctx:sleep(500)
            waited = waited + 500
        end
    end
    local course = minds[1]:recall(ctx:bot(0), "course")
    for index = 1, #names do
        if (minds[index]:falls(ctx:bot(index - 1)) or 0) > 0 then
            ending = ending == "left" and "dead" or ending
            minds[index]:bury(ctx:bot(index - 1), "RECOVER")
        end
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    local floors = type(course) == "table" and course.floors or nil
    local stayed = ending ~= "left" or floors == nil
    for _, floor in ipairs(floors or {}) do
        stayed = stayed or floor == ctx:bot(0):map()
    end
    return stayed and (ending or "cut") or "gone", hit, waited, floors
end

function M.volleys(ctx, names, ground_name, watch, hub, blasts, first)
    local bundle = bundle_named(ground_name)
    if bundle == nil or muster(ctx, names, hub, {}) == nil then
        log("fatal", string.format("[brain:volley] FAILED ground=%s", tostring(ground_name)))
        return false
    end
    if #names == 1 then
        option.set_option(ctx:bot(0), "GROUP", false, "그룹허가")
    end
    local facts   = bind(brain.new(), ctx:bot(0))
    local yard    = doorway(facts, hub) or facts.open(hub)
    local crew    = {}
    local profile = profiled(names[1])
    for index = 1, #names do
        crew[ctx:bot(index - 1):name()] = true
    end
    local unit = live.open(ctx, 0, names, 0)
    if yard == nil then
        log("fatal", string.format("[brain:volley] FAILED yard %s", tostring(hub)))
        return false
    end
    local spent, order, fired = 0, 0, 0
    local place, lap          = first or 1, 0
    local floors              = {}
    for index, floor in ipairs(bundle.floors) do
        floors[index] = floor.map
    end
    while spent < watch do
        local map   = floors[place]
        local spell = blasts[(place + lap - 1) % #blasts + 1]
        order       = order + 1
        for index = 1, #names do
            if place_at(ctx, index - 1, hub, yard) == false or renew(ctx, index - 1) == false then
                log("fatal", string.format("[brain:volley] FAILED renew %d", index))
                return false
            end
        end
        if arm(ctx, profile, blasts, spell) == false then
            log("fatal", string.format("[brain:volley] FAILED arm %s", spell))
            return false
        end
        if order > 1 then
            thaw(ctx)
        end
        local spot = facts.land(floors[place - 1], map) or doorway(facts, map)
        for index = #names, 1, -1 do
            if spot == nil or place_at(ctx, index - 1, map, spot) == false then
                log("fatal", string.format("[brain:volley] FAILED place on %s", tostring(map)))
                return false
            end
        end
        for index = 1, #names do
            relocate(ctx, index - 1)
        end
        ctx:bot(0):chat("/리스폰")
        log("debug", string.format("[brain:volley] self=%s start=%d spell=%s map=%s", ctx:bot(0):name(), order, spell, tostring(map)))
        local ending, hit, waited, course = volley(ctx, names, ground_name, unit, crew, blasts, map, watch - spent)
        floors                            = ending ~= "gone" and course or floors
        place                             = place % #floors + 1
        lap                               = place == 1 and lap + 1 or lap
        spent                             = spent + waited
        fired                             = fired + (ending == "fired" and 1 or 0)
        log("debug", string.format("[brain:volley] self=%s order=%d spell=%s map=%s end=%s hit=%d waited=%d", ctx:bot(0):name(), order, spell, tostring(map), ending, hit, waited))
    end
    log(fired > 0 and "debug" or "fatal",
        string.format("[brain:volley] %s ground=%s tries=%d fired=%d spent=%ds", fired > 0 and "SUCCESS" or "FAILED", ground_name, order, fired, spent // 1000))
    return fired > 0
end

function M.rejoined(ctx, names, ground_name, hub, fallen, rounds, watch)
    local bundle = bundle_named(ground_name)
    if bundle == nil or muster(ctx, names, hub, bundle.floors) == nil or stage(ctx, #names) == nil then
        log("fatal", string.format("[brain:rejoin] FAILED ground=%s", tostring(ground_name)))
        return false
    end
    local facts = bind(brain.new(), ctx:bot(0))
    local yard  = doorway(facts, hub) or facts.open(hub)
    local unit  = live.open(ctx, 0, names, 0)
    local map   = bundle.floors[2].map
    local spot  = facts.land(bundle.floors[1].map, map) or doorway(facts, map)
    local crew  = {}
    for index = 1, #names do
        crew[ctx:bot(index - 1):name()] = true
    end
    local raised = 0
    for round = 1, rounds do
        for index = 1, #names do
            if place_at(ctx, index - 1, hub, yard) == false or renew(ctx, index - 1) == false then
                log("fatal", string.format("[brain:rejoin] FAILED renew %d", index))
                return false
            end
        end
        for index = #names + 1, 1, -1 do
            if place_at(ctx, index - 1, map, spot) == false then
                log("fatal", string.format("[brain:rejoin] FAILED place %d", index))
                return false
            end
        end
        for index = 1, #names do
            relocate(ctx, index - 1)
        end
        local minds = {}
        for index = 1, #names do
            minds[index] = brain.new()
        end
        ctx:bot(#names):chat("/죽이기 " .. ctx:bot(fallen - 1):name())
        local dead = expect.within(ctx, TIMEOUT, function()
            return minds[fallen]:observe(ctx:bot(fallen - 1)).ghost == true
        end)
        ctx:bot(#names):map_move(START.map, START.x, START.y)
        for index = 1, #names do
            ctx:bot(index - 1):brain(minds[index], {
                seed = index,
                persona = { hunt = 1 },
                memory = { crew = crew, ground = ground_name, commit = ground_name, solo = ground_name, traced = true, ledger = { since = unit.since } },
            })
        end
        local waited, back, where = 0, nil, nil
        while dead and waited < watch and back == nil do
            ctx:sleep(250)
            waited = waited + 250
            if minds[fallen]:observe(ctx:bot(fallen - 1)).ghost ~= true then
                back, where = waited, ctx:bot(fallen - 1):map()
            end
        end
        for index = 1, #names do
            expect.release(ctx, index - 1, minds[index], TIMEOUT)
        end
        raised = raised + (back ~= nil and where == map and 1 or 0)
        log("debug",
            string.format("[brain:rejoin] round=%d fallen=%s dead=%s back=%s map=%s floor=%s", round, ctx:bot(fallen - 1):name(), tostring(dead), tostring(back), tostring(where),
                tostring(map)))
    end
    log(raised == rounds and "debug" or "fatal", string.format("[brain:rejoin] %s raised=%d of %d", raised == rounds and "SUCCESS" or "FAILED", raised, rounds))
    return raised == rounds
end

function M.crossing(ctx, names, ground_name, watch, hub, kits, worn)
    local bundle       = bundle_named(ground_name)
    local road         = require("crew.data.passage")[1]
    local returns      = require("crew.data.teleport").returns
    local facts, start = nil, nil
    if bundle ~= nil then
        facts, start = muster(ctx, names, hub, bundle.floors, nil, worn ~= true, kits)
    end
    if facts == nil then
        log("fatal", string.format("[brain:crossing] FAILED ground=%s", tostring(ground_name)))
        return false
    end
    local left   = {}
    local beyond = id2map(road.to[1]):root():id()
    for index = 2, #bundle.floors do
        left[bundle.floors[index].map] = 0
    end
    local unit  = live.open(ctx, 0, names, 0)
    local minds = {}
    local crew  = {}
    local marks = {}
    for index = 1, #names do
        crew[ctx:bot(index - 1):name()] = true
    end
    for index = 1, #names do
        minds[index], marks[index] = brain.new(), {}
        ctx:bot(index - 1):brain(minds[index], {
            seed = index,
            persona = { hunt = 1 },
            memory = { crew = crew, ground = ground_name, commit = ground_name, solo = ground_name, traced = true, ledger = { since = unit.since } },
        })
    end
    local steps            = { "landed", "walked", "hunted", "returned" }
    local watched, arrived = 0, 0
    local deaths           = 0
    while watched < watch and arrived < #names do
        arrived = 0
        for index = 1, #names do
            local bot, mark = ctx:bot(index - 1), marks[index]
            local map       = bot:map()
            local function reach(step, before)
                if mark[step] == nil and (before == nil or mark[before] ~= nil) then
                    mark[step] = watched
                    log("debug", string.format("[brain:crossing] %s %s map=%s at=%.1f bank=%s money=%d scrolls=%d", names[index], step, tostring(map), watched / 1000,
                        tostring(minds[index]:recall(bot, "bank")), bot:money(), bot:item_count("노란비서")))
                end
            end
            local model = id2map(map)
            if model ~= nil and model:root() ~= nil and model:root():id() == beyond then
                reach("landed")
            end
            if map == bundle.floors[1].map then
                reach("walked", "landed")
                if mark.floor == nil then
                    mark.floor = watched
                    minds[index]:remember(bot, "leg", { name = ground_name, map = map, left = left })
                end
                for _, activity in ipairs(minds[index]:activities(bot) or {}) do
                    if activity == "attack" or activity == "swing" or activity == "cast" then
                        reach("hunted", "walked")
                    end
                end
            end
            local ok, seen = pcall(function()
                return minds[index]:observe(bot)
            end)
            local ghost    = ok and seen ~= nil and seen.ghost == true
            if ghost and mark.ghost ~= true then
                deaths = deaths + 1
            end
            mark.ghost = ghost
            for _, home in ipairs(ok and seen ~= nil and ghost == false and mark.hunted ~= nil and returns[seen.nation] or {}) do
                if map == home then
                    reach("returned", "hunted")
                end
            end
            arrived = arrived + (mark.returned ~= nil and 1 or 0)
        end
        live.sample(unit, minds)
        ctx:sleep(250)
        watched = watched + 250
    end
    local passed = arrived == #names
    local lines  = {}
    for index, name in ipairs(names) do
        local times = {}
        for order, step in ipairs(steps) do
            times[order] = string.format("%s=%s", step, marks[index][step] ~= nil and string.format("%.1f", marks[index][step] / 1000) or "-")
        end
        lines[index] = name .. " " .. table.concat(times, " ")
    end
    live.close(unit, minds, passed)
    for index = 1, #names do
        expect.release(ctx, index - 1, minds[index], TIMEOUT)
    end
    log(passed and "debug" or "fatal", string.format("[brain:crossing] %s ground=%s hub=%s deaths=%d watched=%ds %s", passed and "SUCCESS" or "FAILED", ground_name, tostring(start),
        deaths, watched // 1000, table.concat(lines, " | ")))
    return passed
end

return M
