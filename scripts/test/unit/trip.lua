local bench   = require("test.bench")
local trip    = require("crew.trip")
local counter = require("crew.counter")

log = log or function()
end

local together = true
trip.waits.gathered = function()
    return together
end
trip.click = function(oid)
    return oid
end

local function town(walks)
    trip.traded = {}
    local sent  = { said = {}, walked = {}, slept = 0 }
    local bag   = {}
    local at    = { map = 1, x = 5, y = 5 }
    local brain = {}
    function brain:active()
        return true
    end
    function brain:sync()
        return true
    end
    function brain:observe()
        return { spells = {}, max_mp = 1000, money = 500, now = 0, ghost = sent.ghost, beast = 0, hp = sent.hp }
    end
    function brain:npc(_, name)
        return { oid = 77, name = name }
    end
    function brain:talk(_, opening, answers)
        local kind, picked, count = answers[1], answers[2], tonumber(answers[3]) or 1
        if kind == "물건 사기" or kind == "물건 팔기" then
            if kind == "물건 팔기" then
                picked = sent.slots[picked]
            end
            sent.said[#sent.said + 1] = string.format("%s %s %d", kind, picked, count)
            if sent.refuse ~= true then
                bag[picked] = (bag[picked] or 0) + (kind == "물건 사기" and count or -count)
            end
            return sent.windowless == true and "NO_DIALOG" or "UNANSWERED"
        end
        sent.talked = { opening = opening, answers = answers }
        if sent.deaf ~= true then
            sent.ghost = false
        end
        return "DONE"
    end
    function brain:recall()
        return { at = 7 }
    end
    function brain:prey()
        return {}
    end
    function brain:remember()
    end
    function brain:inventory()
        local found = {}
        for name, count in pairs(bag) do
            if count > 0 then
                found[#found + 1]  = { name = name, count = count, slot = #found }
                sent.slots         = sent.slots or {}
                sent.slots[#found] = name
            end
        end
        return found
    end
    function brain:worn()
        return sent.worn or {}
    end
    function brain:item(name)
        return (sent.stats or {})[name]
    end
    function brain:leaps()
        return sent.leaps
    end
    function brain:route(_, _, detour)
        sent.shunned = #detour.shunned
        return sent.cut ~= true and { path = sent.path } or nil
    end
    function brain:mobs()
        return sent.mobs or {}
    end
    function brain:directed(name)
        return (sent.plans or {})[name]
    end
    function brain:direct(name, plan)
        sent.plans       = sent.plans or {}
        sent.plans[name] = plan
    end
    function brain:roster()
        return sent.roster or {}
    end
    function brain:presences()
        return sent.presences or {}
    end
    function brain:ally(_, name)
        return (sent.allies or {})[name]
    end
    function brain:occupied()
        return sent.occupied or {}
    end
    function brain:untangle(_, _, movers, fixed)
        sent.asked = { movers = movers, fixed = fixed }
        return sent.paths
    end
    function brain:npcs(_, names)
        local found = {}
        for _, name in ipairs(names) do
            if name == "대방성주모" or name == "옥이" or name == "좌성황" then
                found[#found + 1] = { name = name, map = name == "옥이" and sent.apart or 2, x = 30, y = 30 }
            end
        end
        return found
    end
    function brain:walk(_, destination, detour)
        if destination.steps == 1 then
            sent.strides = (sent.strides or 0) + 1
            at.x         = at.x + (sent.stride or 0)
            return { type = sent.stride and "ARRIVED" or "OCCUPIED", map = at.map, x = at.x, y = at.y }
        end
        sent.walked[#sent.walked + 1]   = destination
        sent.detours                    = sent.detours or {}
        sent.detours[#sent.detours + 1] = { leap = detour.leap, side = detour.side, fatal = detour.fatal, wards = detour.wards, wound = detour.wound }
        local event                     = table.remove(walks, 1)
        if event.to ~= nil then
            at.map = event.to
        end
        if event.type == "ARRIVED" then
            at.map     = destination.map or destination.maps[1]
            at.x, at.y = destination.x or 5, destination.y or 5
        end
        return event
    end
    local bot = {}
    function bot:name()
        return "buyer"
    end
    function bot:map()
        return at.map
    end
    function bot:position()
        return { at.x, at.y }
    end
    function bot:item_count(name)
        return bag[name] or 0
    end
    function bot:chat(text)
        sent.said[#sent.said + 1] = text
        if text == "감사합니다" and sent.thankless ~= true then
            sent.hp = 1000
        end
    end
    function bot:sleep()
        sent.slept = sent.slept + 1
    end
    return brain, bot, sent, bag
end

local function stroll(walks, body, mobs, toll)
    local brain, bot, sent  = town(walks)
    local names             = { "현자의기원", "해독", body.spells ~= nil and "공력증강" or "귀환" }
    local seen              = { hp = 400000, max_hp = 812500, mp = 100000, max_mp = 100000, defense = -72, now = 0, buffs = {}, buff_left = {}, spells = {}, pace = { step = 20 } }
    sent.casts, sent.mobs   = {}, mobs
    sent.cut, sent.path     = body.cut, body.path
    sent.stride, sent.leaps = body.stride, body.leaps
    for slot, name in ipairs(names) do
        seen.spells[slot] = { name = name, slot = slot }
    end
    for key, value in pairs(body) do
        seen[key] = value
    end
    function brain:observe()
        local copy = {}
        for key, value in pairs(seen) do
            copy[key] = value
        end
        return copy
    end
    function brain:watch(_, _, wait)
        sent.waited = wait
        return true
    end
    function brain:distances(_, detour)
        return { [2] = next(detour.tolls or {}) ~= nil and 100 + toll or 100 }
    end
    function brain:grid()
        return { width = 20, height = 20, blocked = "", collisions = "" }
    end
    sent.told = {}
    function brain:post(_, profile)
        sent.told[#sent.told + 1] = string.format("%d", profile.self.mp)
    end
    sent.roster, sent.allies = body.roster, body.allies
    seen.roster, seen.allies = nil, nil
    if body.nursed ~= nil then
        function bot:sleep()
            seen.hp = seen.hp + body.nursed
            sent.slept = sent.slept + 1
        end
    end
    function brain:cast(_, slot, oid)
        sent.casts[#sent.casts + 1] = (names[slot] or seen.spells[slot].name) .. (oid ~= nil and ">" .. oid or "") .. "@" .. #sent.walked
        seen.mp                     = seen.mp - 30
        for _, ally in pairs(oid ~= nil and body.heals ~= false and sent.allies or {}) do
            if ally.oid == oid then
                ally.percent = math.min(100, ally.percent + 20)
            end
        end
        if oid ~= nil then
            return
        elseif names[slot] == "현자의기원" then
            seen.hp = seen.hp + 5000
        elseif names[slot] == "공력증강" then
            seen.mp = seen.max_mp
        elseif names[slot] == "해독" then
            seen.buffs, seen.buff_left = {}, {}
        end
    end
    local arrived, event = trip.go(brain, bot, { maps = { 2 } }, {})
    return sent, arrived, event
end

local function weasels(count, gap)
    local found = {}
    for index, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        found[#found + 1] = index <= count and { oid = index, id = 1500, x = 5 + side[1] * gap, y = 5 + side[2] * gap, ratio = 1, acted = -750 } or nil
    end
    return found
end

local function crewmate(name, spells, hp, max_hp, mp)
    return { name = name, profile = { self = { hp = hp, max_hp = max_hp, mp = mp, defense = 0 }, spells = spells, buffs = {}, buff_left = {} } }
end

return {
    { "a healer on the road mends whoever lacks a whole heal, the one the road ahead would fell first, then the striker", function()
        local function run(percent, toll, heals, hp)
            return stroll({ { type = "ARRIVED" } }, {
                group = "crew\n  striker",
                hp = hp or 812500,
                heals = heals,
                roster = { crewmate("striker", {}, 10000, 10000, 0) },
                allies = { striker = { oid = 9, x = 6, y = 5, percent = percent } }
            }, {}, toll)
        end
        local calm = run(50, 0)
        bench.equal(calm.casts[1], "현자의기원>9@0", "on a safe road")
        bench.equal(calm.allies.striker.percent, 70, "until it lacks less than a heal")
        local grim = run(50, 1)
        bench.equal(grim.casts[1], "현자의기원>9@0", "before the next step")
        bench.equal(grim.allies.striker.percent > 50, true, "mended")
        bench.equal(#run(50, 1, false).casts, 1, "a heal that does nothing is not cast again")
        local fine = run(100, 1)
        bench.equal(#fine.casts, 0, "a whole crewmate")
        bench.equal((fine.detours[1].wards.striker or 0) > 0, true, "watched on the way")
        local seen  = { hp = 60000, max_hp = 60000, mp = 100000, max_mp = 100000, defense = 0, now = 0, buffs = {}, buff_left = {}, spells = { { name = "현자의기원", slot = 1 }, { name = "공력증강", slot = 2 } } }
        local grid  = { width = 20, height = 20 }
        local arch  = { name = "arch", oid = 1, x = 6, y = 5, percent = 50, hp = 30000, max_hp = 60000, mp = 0, max_mp = 0, defense = 0, spells = { { name = "백열장", slot = 1 } } }
        local blade = { name = "blade", oid = 2, x = 4, y = 5, percent = 50, hp = 50000, max_hp = 100000, mp = 0, max_mp = 0, defense = 0, spells = { { name = "백호참", slot = 1 } } }
        local function first(harm)
            local pick = trip.patient(seen, { name = "healer", x = 5, y = 5 }, { arch, blade }, harm, {}, {}, grid)
            return pick ~= nil and pick.mate.name or nil
        end
        bench.equal(first(0), "blade", "the striker")
        arch.hp = 100
        bench.equal(first(5000), "arch", "one the road would fell")
        arch.hp, seen.hp = 30000, 40000
        bench.equal(first(0), "blade", "the striker from a hurt healer too")
        arch.hp, seen.hp = 100, 50
        bench.equal(first(5000), nil, "not before itself")
    end },
    { "a walker tells its crew where it is and how it fares on every map it enters", function()
        local posted     = require("crew.post").posted
        posted["buyer"]  = { self = { name = "buyer", hp = 1, max_hp = 1000 }, world = { map = 1, x = 5, y = 5 } }
        local brain, bot = town({ { type = "HOPPED", to = 3 }, { type = "HURT" }, { type = "HOPPED", to = 4 }, { type = "ARRIVED" } })
        local told       = {}
        function brain:observe()
            return { hp = 700, max_hp = 1000, mp = 0, max_mp = 0, now = 0, buffs = {}, spells = {} }
        end
        function brain:post(_, profile)
            told[#told + 1] = string.format("%d:%d", profile.world.map, profile.self.hp)
        end
        trip.go(brain, bot, { map = 2, x = 30, y = 30 }, {})
        posted["buyer"] = nil
        bench.equal(table.concat(told, " "), "3:700 4:700", "once a map")
    end },
    { "a healer does not stop again and again for a crewmate it cannot mend", function()
        local function run(change)
            local walks = {}
            for index = 1, 5 do
                walks[index] = { type = "HURT", map = 1, x = 5, y = 5 }
            end
            walks[6]   = { type = "ARRIVED" }
            local body = {
                group = "crew\n  striker",
                hp = 812500,
                roster = { crewmate("striker", {}, 1000, 10000, 0) },
                allies = { striker = { oid = 9, x = 6, y = 5, percent = 10 } }
            }
            for key, value in pairs(change) do
                body[key] = value
            end
            return stroll(walks, body, {}, 1)
        end
        local fallen               = crewmate("striker", {}, 0, 10000, 0)
        fallen.profile.self.ghost  = true
        for name, change in pairs({
            far     = { allies = { striker = { oid = 9, x = 5, y = 19, percent = 10 } } },
            fallen  = { roster = { fallen } },
            felled  = { allies = { striker = { oid = 9, x = 6, y = 5, percent = 0 } } },
            dry     = { mp = 0 },
            useless = { heals = false }
        }) do
            local sent = run(change)
            bench.equal(#sent.casts, name == "useless" and 1 or 0, name .. ": casts")
            bench.equal(#sent.walked, 6, name .. ": walks on")
            for _, detour in ipairs(sent.detours) do
                bench.equal(detour.wards.striker, nil, name .. ": not watched")
            end
        end
        local unseen = run({ allies = {} })
        bench.equal(unseen.detours[1].wards.striker, 100, "one known to be hurt is stopped for as soon as it is seen")
        local hidden = run({ allies = { striker = { oid = 9, x = 6, y = 5, percent = 100 } } })
        bench.equal(hidden.casts[1], "현자의기원>9@0", "its bar still looks whole, its own news does not")
        bench.equal(#hidden.casts, 1, "one cast tells")
    end },
    { "a walker leaves its small heal to a much better healer beside it, and mends itself when none comes", function()
        local healer = { { name = "신령의기원", slot = 1 } }
        local function run(ally, mp, nursed, hp, toll)
            return stroll({ { type = "ARRIVED" } }, {
                group = "crew\n  healer",
                spells = { { name = "현자의기원", slot = 1 } },
                hp = hp or 700000,
                nursed = nursed,
                roster = { crewmate("healer", healer, 90000, 90000, mp) },
                allies = { healer = ally }
            }, toll == nil and weasels(1, 3) or {}, toll or 0)
        end
        local near = { oid = 9, x = 6, y = 5, percent = 100 }
        local left = run(near, 50000)
        bench.equal(#left.casts, 0, "left to the healer")
        bench.equal(left.detours[1].wound, 699999, "it walks on and looks for the healer again once it loses more")
        local hurt = run({ oid = 9, x = 6, y = 5, percent = 40 }, 50000)
        bench.equal(#hurt.casts, 0, "the healer mends itself better")
        bench.equal(next(hurt.detours[1].wards), nil, "and is not stopped for")
        local alone = run(nil, 50000)
        bench.equal(alone.detours[1].wound, 807500, "far away")
        bench.equal(run(near, 0).detours[1].wound, 807500, "without mana")
        bench.equal(#run(near, 50000, 10000, 1000, 1).casts, 0, "it stands until the healer has mended it")
        bench.equal(run(near, 50000, 0, 1000, 1).casts[1], "현자의기원@0", "the healer mends somebody else")
        local worn = run({ oid = 9, x = 6, y = 5, percent = 40 }, 50000, 0, 1000, 1)
        bench.equal(worn.casts[1], "현자의기원>9@0", "the healer that does nothing is hurt itself")
        bench.equal(worn.slept - #worn.casts, 2, "and is waited for only once")
    end },
    { "a healer tells its crew what mana is left after every heal on the road", function()
        local posted    = require("crew.post").posted
        posted["buyer"] = { self = { name = "buyer", hp = 1, max_hp = 1000 }, world = { map = 1, x = 5, y = 5 } }
        local sent      = stroll({ { type = "ARRIVED" } }, {
            group = "crew\n  striker",
            hp = 812500,
            roster = { crewmate("striker", {}, 10000, 10000, 0) },
            allies = { striker = { oid = 9, x = 6, y = 5, percent = 50 } }
        }, {}, 0)
        posted["buyer"] = nil
        bench.equal(#sent.casts, 1, "one heal")
        bench.equal(table.concat(sent.told, " "), "99970", "told at once")
    end },
    { "a healer walks on a step with every heal, as long as the crewmate stays in sight", function()
        local function run(change, x)
            local body = {
                group = "crew\n  striker",
                hp = 812500,
                stride = 1,
                roster = { crewmate("striker", {}, 1000, 10000, 0) },
                allies = { striker = { oid = 9, x = x or 6, y = 5, percent = 10 } }
            }
            for key, value in pairs(change) do
                body[key] = value
            end
            return stroll({ { type = "ARRIVED" } }, body, {}, 0)
        end
        local function told(sent)
            return string.format("%d heals %d steps %d stands", #sent.casts, sent.strides or 0, sent.slept)
        end
        bench.equal(told(run({})), "3 heals 3 steps 0 stands", "beside it")
        bench.equal(told(run({ roster = { crewmate("striker", {}, 2000, 20000, 0) } }, 0)), "4 heals 3 steps 1 stands", "left behind, it is not walked out of sight of")
        bench.equal(told(run({ path = { { map = 1, x = 7, y = 5 } } })), "3 heals 1 steps 2 stands", "a door next is not taken before the crewmate is mended")
        bench.equal(told(run({ path = { { map = 1, x = 15, y = 5 } } })), "3 heals 3 steps 0 stands", "a door far away")
        bench.equal(told(run({ cut = true })), "3 heals 0 steps 3 stands", "no road")
        bench.equal(told(run({ leaps = { options = { { index = 1, cost = 30, side = 1 } } } })), "3 heals 0 steps 3 stands", "a jump waits until the crewmate is mended")
        bench.equal(told(run({ heals = false })), "1 heals 1 steps 0 stands", "a heal that does nothing is given up after the step")
        bench.equal(told(run({ stride = false })), "3 heals 3 steps 3 stands", "nobody lets it by, it mends on and still waits between heals")
        local own = stroll({ { type = "ARRIVED" } }, { stride = 1 }, weasels(1, 3), 20)
        bench.equal(own.strides, nil, "its own heal is cast standing")
    end },
    { "the bank's own window tells what was left there, a window that never came tells nothing", function()
        bench.equal(counter.balance("UNANSWERED", { message = "제가 1500전을 보관하고 있습니다. 얼마나 돌려드릴까요?" }), 1500, "the amount asked back")
        bench.equal(counter.balance("UNANSWERED", { message = "무엇을 도와 드릴까요?", menu_menus = { "금전 찾기" } }), 0, "back at the menu with nothing left there")
        bench.equal(counter.balance("DONE", { message = "안녕", menu_menus = { "금전 찾기" } }), nil, "no menu for it")
        bench.equal(counter.balance("NO_DIALOG", { message = "제가 1500전을 보관하고 있습니다." }), nil, "an older window")
    end },
    { "a stack is traded with a count, a single thing without one, and every slot of it is sold on its own", function()
        local function said(answers)
            return table.concat(answers, "/")
        end
        bench.equal(said(counter.buy("대방성주모", "노란비서", 200)), "물건 사기/노란비서/200", "a stack")
        bench.equal(said(counter.buy("대방성주모", "동동주", 1)), "물건 사기/동동주", "a pack")
        local bag = { { name = "호박", count = 100, slot = 2 }, { name = "동동주", count = 200, slot = 3 }, { name = "호박", count = 30, slot = 5 }, { name = "동동주", count = 200, slot = 7 } }
        local all = counter.sales(bag, "호박")
        bench.equal(said(all[1]) .. " " .. said(all[2]), "물건 팔기/3/100/1 물건 팔기/6/30/1", "every slot")
        local some = counter.sales(bag, "호박", 110)
        bench.equal(said(some[2]), "물건 팔기/6/10/1", "no more than what is asked")
        local pack = counter.sales(bag, "동동주", 1)
        bench.equal(#pack, 1, "one pack")
        bench.equal(said(pack[1]), "물건 팔기/4/1", "without a count")
    end },
    { "what a tailor keeps on several aisles is asked for on its own aisle", function()
        local market      = require("crew.data.market")
        local npc, aisles = next(market.aisles)
        local item, aisle = next(aisles)
        local answers     = counter.buy(npc, item, 1)
        bench.equal(answers[2], aisle, "the aisle first")
        bench.equal(answers[3], item, "then the thing")
    end },
    { "the bank is left and drawn from by its window, and what it holds is known after", function()
        for _, case in ipairs({ { { draw = 300 }, 1500, 800, 1200 }, { { keep = 100 }, 0, 100, 400 }, { { draw = 300 }, nil, 500, nil } }) do
            local brain, bot, sent = town({})
            local money, kept      = 500, "before"
            function brain:observe()
                return { money = money, now = 0, spells = {} }
            end
            function brain:remember(_, key, value)
                if key == "bank" then
                    kept = value
                end
            end
            function brain:talk(_, _, answers)
                sent.window = case[2] ~= nil and { message = case[2] > 0 and "제가 " .. case[2] .. "전을 보관하고 있습니다." or "", menu_menus = case[2] == 0 and { "금전 찾기" } or {} } or nil
                money       = money + (answers[2] ~= nil and (answers[1] == "금전 찾기" and 1 or -1) * tonumber(answers[2]) or 0)
                return "UNANSWERED"
            end
            function bot:last_dialog()
                return 1, sent.window
            end
            local order  = { npcs = { "대방성주모" }, draw = case[1].draw, keep = case[1].keep }
            bot.map      = function() return 2 end
            bot.position = function() return { 30, 30 } end
            bench.equal(trip.acts.bank(brain, bot, order), case[2] ~= nil and "done" or "failed", "result")
            bench.equal(money, case[3], "money at hand")
            bench.equal(kept, case[4], "money at the bank")
        end
    end },
    { "a walker hurt on the road mends with its largest heal it can pay for, a spell before anything it would eat, and a ghost does not", function()
        local none = function()
            return 0
        end
        local some = function(name)
            return name == "고기" and 3 or 0
        end
        local seen = { max_hp = 600, hp = 300, mp = 100, spells = { { name = "누리의기원", slot = 4 } } }
        local cure = trip.salve(seen, some)
        bench.equal(cure ~= nil and cure.spell, "누리의기원", "the spell")
        bench.equal(cure.slot, 4, "its slot")
        seen.mp = 0
        cure    = trip.salve(seen, some)
        bench.equal(cure ~= nil and cure.item, "고기", "no mana, so it eats")
        bench.equal(trip.salve(seen, none), nil, "nothing to mend with")
        seen.mp, seen.ghost = 100, true
        bench.equal(trip.salve(seen, some), nil, "a ghost")
    end },
    { "a walker does not stop for a heal slower than what it regains by itself", function()
        local none = function()
            return 0
        end
        local seen = { max_hp = 4000, hp = 1000, mp = 1000, spells = { { name = "천공의기원", slot = 4 } } }
        bench.equal((trip.salve(seen, none) or {}).spell, "천공의기원", "a heal worth the stop")
        seen.max_hp, seen.hp = 1400000, 1000000
        bench.equal(trip.salve(seen, none), nil, "a drop in a large body")
        seen.pace, seen.spells = { step = 5 }, { { name = "하늘의기원", slot = 5 } }
        bench.equal(trip.salve(seen, none), nil, "a server that answers a step at once does not shorten the walk")
        seen.max_hp, seen.hp = 4000, 1000
        bench.equal((trip.salve(seen, none) or {}).spell, "하늘의기원", "a small body still mends")
    end },
    { "arrival ends a walk and a hop goes on", function()
        local detour = trip.detour()
        bench.equal(trip.react(detour, { type = "ARRIVED" }, true), "arrived", "arrived")
        bench.equal(trip.react(detour, { type = "HOPPED" }, false), "on", "hopped")
    end },
    { "an occupied tile is walked around once, waited for once, and then ends the walk", function()
        local detour = trip.detour()
        local event  = { type = "OCCUPIED", map = 1, x = 4, y = 4 }
        bench.equal(trip.react(detour, event, false), "on", "first")
        bench.equal(#detour.avoid, 1, "avoided")
        bench.equal(trip.react(detour, event, false), "wait", "second")
        bench.equal(#detour.avoid, 0, "cleared")
        bench.equal(trip.react(detour, event, false), "on", "third")
        bench.equal(trip.react(detour, event, false), "stop", "fourth")
    end },
    { "a tile a mob stood on is given up only while that mob still stands there", function()
        local detour  = trip.detour()
        detour.avoid  = { { map = 1, x = 4, y = 4, oid = 7 }, { map = 1, x = 5, y = 4, oid = 8 }, { map = 1, x = 6, y = 4 } }
        detour.closed = { { map = 1, x = 9, y = 9, oid = 7 } }
        trip.vacate(detour, { { oid = 7, x = 4, y = 4 }, { oid = 8, x = 5, y = 5 } })
        bench.equal(#detour.avoid, 2, "the mob that stayed and the tile of no mob")
        bench.equal(detour.avoid[1].oid, 7, "stayed")
        bench.equal(#detour.closed, 0, "the gate it left")
    end },
    { "an occupant with a way round is walked around, one with none is waited for as long as the detour costs", function()
        local brain, bot = town({})
        local routes     = {}
        local watched    = nil
        function brain:route(_, _, detour)
            return table.remove(routes, 1)
        end
        function brain:watch(_, oid, wait)
            watched = { oid = oid, wait = wait }
            return true
        end
        function brain:warp_at()
            return false
        end
        local event  = { type = "OCCUPIED", detail = "CHARACTER", oid = 3, map = 1, x = 4, y = 4, gx = 4, gy = 9 }
        local detour = trip.detour()
        routes       = { {} }
        bench.equal(trip.blocked(brain, bot, { maps = { 2 } }, detour, event), false, "a way round")
        bench.equal(watched, nil, "not waited for")
        routes = { nil, { cost = 10 }, { cost = 14 } }
        bench.equal(trip.blocked(brain, bot, { maps = { 2 } }, detour, event), true, "moved while waited for")
        bench.equal(watched.oid, 3, "watched")
        bench.equal(watched.wait, 4 * trip.pace, "the detour's cost")
    end },
    { "a character on the warp my walk heads for closes that warp when another leads there, and is waited for when none is left", function()
        local brain, bot = town({})
        local routes     = { {} }
        local watched    = nil
        function brain:route()
            return table.remove(routes, 1)
        end
        function brain:watch(_, oid, wait)
            watched = { oid = oid, wait = wait }
            return true
        end
        function brain:warp_at(map, x, y)
            return map == 1 and x == 4 and y == 9
        end
        local event  = { type = "OCCUPIED", detail = "CHARACTER", oid = 3, map = 1, x = 4, y = 9, gx = 4, gy = 9 }
        local detour = trip.detour()
        bench.equal(trip.blocked(brain, bot, { maps = { 2 } }, detour, event), true, "turned")
        bench.equal(#detour.closed, 1, "closed")
        bench.equal(detour.closed[1].by, 3, "by the character")
        routes = { { cost = 6 } }
        bench.equal(trip.outwait(brain, bot, { maps = { 2 } }, detour), true, "it stepped off")
        bench.equal(watched.oid, 3, "watched")
        bench.equal(watched.wait, 6 * trip.pace, "as long as the walk through it")
        bench.equal(#detour.closed, 0, "reopened")
    end },
    { "a walk stopped at a crewmate with no way round ends for the plan that moves them both", function()
        local brain, bot, sent = town({ { type = "OCCUPIED", detail = "CHARACTER", oid = 3, map = 1, x = 5, y = 6, gx = 5, gy = 9 } })
        sent.cut               = true
        sent.roster            = { { name = "mate", profile = { self = { ghost = false }, world = { map = 1, x = 5, y = 6 } } } }
        sent.paths             = { { { x = 5, y = 5 }, { x = 5, y = 5 }, { x = 5, y = 6 } }, { { x = 5, y = 6 }, { x = 6, y = 6 }, { x = 6, y = 6 } } }
        function brain:warp_at()
            return false
        end
        function brain:watch()
            error("waited instead of planning")
        end
        local arrived, event = trip.go(brain, bot, { maps = { 2 } })
        bench.equal(arrived, false, "not arrived")
        bench.equal(event.type, "UNTANGLED", "ended for the plan")
        bench.equal(trip.yielded[event.type], true, "a walk that yields is no failure")
        bench.equal(#sent.plans[bot:name()].steps, 3, "my part")
        bench.equal(sent.plans.mate.steps[2].x, 6, "the crewmate steps aside")
        bench.equal(sent.plans.mate.id, sent.plans[bot:name()].id, "one plan")
    end },
    { "a step of a plan is a walk order to that tile and asks for no plan of its own", function()
        local brain, bot, sent = town({ { type = "OCCUPIED", detail = "CHARACTER", oid = 3, map = 1, x = 5, y = 6, gx = 5, gy = 6 }, { type = "UNSAFE" } })
        sent.cut               = true
        sent.roster            = { { name = "mate", profile = { self = { ghost = false }, world = { map = 1, x = 5, y = 6 } } } }
        sent.paths             = { { { x = 5, y = 5 }, { x = 5, y = 6 } }, { { x = 5, y = 6 }, { x = 6, y = 6 } } }
        function brain:warp_at()
            return false
        end
        function brain:watch()
            return false
        end
        bench.equal(trip.issue(brain, bot, { issue = "traffic", dest = { map = 1, x = 5, y = 6, traffic = "me@1" } }), true, "issued")
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "the step failed")
        bench.equal(sent.plans, nil, "no plan made over a plan")
        bench.equal(trip.named.traffic, "TRAFFIC", "its failure is kept under the old task name")
    end },
    { "the shop trip waits while a plan moves me", function()
        local brain, bot, sent = town({})
        sent.plans             = { [bot:name()] = { map = bot:map(), steps = {} } }
        function brain:recall()
            return { at = 1 }
        end
        bench.equal(trip.due(brain, bot), false, "not due")
    end },
    { "a walk takes the danger lists of its order, else the ones asked of the bot, and a sale walk adds the hunting floors", function()
        bench.equal(trip.wary(nil, nil), nil, "none")
        local found = { threats = { 3 }, perilous = { 4 }, shunned = { 77777 } }
        bench.equal(trip.wary(found, nil), found, "as given")
        local sale = trip.wary(found, true)
        bench.equal(sale.threats[1], 3, "threats kept")
        bench.equal(sale.shunned[#sale.shunned], 77777, "the shunned map kept")
        bench.equal(#sale.shunned > 1, true, "the hunting floors added")
        bench.equal(#trip.wary(nil, true).shunned, #sale.shunned - 1, "the floors alone")
        local brain, bot, sent = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.ghost             = true
        trip.dangers           = function()
            return { shunned = { 1, 2, 3 } }
        end
        local walk             = brain.walk
        local given            = nil
        function brain:walk(owner, destination, detour)
            given = #detour.shunned
            return walk(self, owner, destination, detour)
        end
        trip.issue(brain, bot, { task = "REVIVE", issue = "revive" })
        trip.run(brain, bot)
        trip.dangers = nil
        bench.equal(given, 3, "the walker is given them")
    end },
    { "a warp that refuses is closed and a map that bounces is shunned", function()
        local detour = trip.detour()
        bench.equal(trip.react(detour, { type = "DENIED", map = 1, x = 2, y = 2 }, false), "on", "denied")
        bench.equal(#detour.closed, 1, "closed")
        bench.equal(trip.react(detour, { type = "BOUNCED", dest = 9, map = 1, x = 2, y = 2 }, false), "on", "bounced")
        bench.equal(detour.shunned[1], 9, "shunned")
        bench.equal(trip.react(detour, { type = "BOUNCED", dest = 9, map = 1, x = 2, y = 2 }, false), "stop", "bounced again")
        bench.equal(trip.react(detour, { type = "NO_ROUTE", map = 1, x = 2, y = 2 }, false), "stop", "no route")
    end },
    { "a leap that fails is not tried again until the next map", function()
        local detour = trip.detour()
        bench.equal(trip.react(detour, { type = "LEAP_FAILED", detail = "비영사천문" }, false), "on", "failed")
        bench.equal(detour.spent["비영사천문"], true, "spent")
        bench.equal(trip.react(detour, { type = "HOPPED" }, false), "on", "hopped")
        bench.equal(detour.spent["비영사천문"], nil, "fresh on the next map")
    end },
    { "the jumps are the travel spells known and paid for and the scrolls held, never a ghost's", function()
        local known = { ["비영사천문"] = 1, ["성황령"] = 2 }
        local jumps = trip.jumps(known, 30, 0, { ["노란비서"] = 3 }, 1, 250)
        bench.equal(#jumps, 2, "count")
        bench.equal(jumps[1].spell, "비영사천문", "spell")
        bench.equal(jumps[1].cost, 18, "cost in steps")
        bench.equal(jumps[2].item, "노란비서", "scroll")
        bench.equal(#trip.jumps(known, 0, 100, {}, 1, 250), 0, "no mana and no drink")
        local fueled = trip.jumps(known, 0, 100, { ["동동주"] = 1 }, 1, 250)
        bench.equal(fueled[1].fuel, "동동주", "a drink makes up the mana")
        bench.equal(#trip.jumps({}, 0, 0, { ["노란비서"] = 1 }, 1, 250), 0, "the last return scroll is the way out, not a jump")
        bench.equal(#trip.jumps({}, 0, 0, { ["노란비서"] = 2 }, 1, 250), 1, "a second one is")
        bench.equal(#trip.jumps({ ["귀환"] = 1 }, 0, 0, { ["노란비서"] = 1 }, 1, 250), 1, "with the return spell the scroll is free to use")
    end },
    { "a member's ways start where it stands and, with a means of return, at the inns of its nation; two alike are priced once", function()
        local asked = {}
        local brain = {}
        function brain:region()
            return 1
        end
        function brain:distances(_, detour, place)
            asked[#asked + 1] = { detour = detour, place = place }
            return { [place.map] = 0 }
        end
        local function member(means, level, spells)
            return { self = { level = level, nation = 1, means = means, mp = 0, max_mp = 100 }, spells = spells, world = { map = 7, x = 1, y = 2 } }
        end
        local found = trip.ways(brain, {}, { member(true, 20), member(true, 20), member(false, 20), member(false, 20, { { name = "비영사천문" } }) }, { { 5 }, { 5 }, nil, nil })
        local count = 0
        for _ in pairs(found) do
            count = count + 1
        end
        bench.equal(#asked, 3, "the first two are alike")
        bench.equal(count, 3, "a way each")
        bench.equal(asked[1].detour.perilous[1], 5, "the mobs it cannot pass")
        bench.equal(asked[1].place.level, 20, "the doors of its level")
        bench.equal(#asked[1].detour.jumps, 1, "the return")
        bench.equal(#asked[1].detour.jumps[1].to > 1, true, "to the inns")
        bench.equal(#asked[2].detour.jumps, 0, "no means, no return")
        bench.equal(asked[3].detour.jumps[1].spell, "비영사천문", "the mana comes back before the walk")
    end },
    { "a jump is taken only when it is shorter than the walk, the shortest first, and never one already spent", function()
        local jumps = { { spell = "비영사천문" }, { item = "노란비서" } }
        local found = { walk = 40, options = { { index = 1, cost = 30, side = 2 }, { index = 2, cost = 22 } } }
        bench.equal(trip.leap(jumps, found, {}).index, 2, "shortest")
        bench.equal(trip.leap(jumps, found, { ["노란비서"] = true }).index, 1, "next")
        found.walk = 20
        bench.equal(trip.leap(jumps, found, {}), nil, "the walk is shorter")
        found.walk = nil
        bench.equal(trip.leap(jumps, found, {}).index, 2, "no way on foot")
    end },
    { "a walk toward the first floor is taken as far as the entrance, and not again from where it stopped", function()
        local brain, bot = town({ { type = "NO_ROUTE", map = 1, x = 5, y = 5 } })
        bench.equal(trip.walks(brain, bot, { maps = { 7 } }, { 2 }, 7), true, "toward the first floor")
        bench.equal(trip.walks(brain, bot, { maps = { 3 } }, { 2 }, 7), false, "elsewhere")
        bench.equal(trip.walks(brain, bot, { maps = { 7, 3 } }, { 2 }, 7), false, "one of several")
        bench.equal(trip.walks(brain, bot, { map = 1, x = 2, y = 2 }, { 2 }, 7), false, "a tile")
        bench.equal(trip.walks(brain, bot, { maps = { 7 } }, { 1 }, 7), false, "already at the entrance")
        bench.equal(trip.walks(brain, bot, { maps = { 7 } }, {}, 7), false, "no entrance known")
        bench.equal(trip.gate(brain, bot, 7, { 2 }), false, "stopped")
        bench.equal(trip.walks(brain, bot, { maps = { 7 } }, { 2 }, 7), false, "balked")
        trip.balked.buyer = nil
    end },
    { "with no way on foot each failed jump is spent, and the walk then stops", function()
        local lost                  = { type = "NO_ROUTE", map = 1, x = 5, y = 5 }
        local brain, bot, sent, bag = town({ { type = "LEAP_FAILED", detail = "노란비서", map = 1, x = 5, y = 5 }, lost })
        bag["노란비서"] = 2
        sent.leaps = { options = { { index = 1, cost = 30, side = 1 } } }
        local arrived, event = trip.go(brain, bot, { maps = { 7 } })
        bench.equal(arrived, false, "arrived")
        bench.equal(event.type, "NO_ROUTE", "why")
        bench.equal(#sent.walked, 2, "walks")
        bench.equal(sent.detours[1].leap, 1, "jumps first")
        bench.equal(sent.detours[2].leap, nil, "not again")
    end },
    { "a jump that lands where there is still no way on foot is not taken again", function()
        local landed                = { type = "JUMPED", detail = "노란비서", map = 1, x = 9, y = 9 }
        local lost                  = { type = "NO_ROUTE", map = 1, x = 9, y = 9 }
        local brain, bot, sent, bag = town({ landed, lost, lost })
        bag["노란비서"] = 2
        sent.leaps = { options = { { index = 1, cost = 30, side = 1 } } }
        local arrived, event = trip.go(brain, bot, { maps = { 7 } })
        bench.equal(arrived, false, "arrived")
        bench.equal(event.type, "NO_ROUTE", "why")
        bench.equal(sent.detours[1].leap, 1, "jumps first")
        bench.equal(sent.detours[2].leap, nil, "not again")
    end },
    { "a walk to the entrance jumps where the jump is shorter", function()
        local brain, bot, sent, bag = town({ { type = "JUMPED", map = 1, x = 9, y = 9 }, { type = "HOPPED", to = 2 } })
        bag["노란비서"] = 2
        sent.leaps = { walk = 90, options = { { index = 1, cost = 30, side = 1 } } }
        local arrived = trip.gate(brain, bot, 7, { 2 })
        bench.equal(arrived, true, "arrived")
        bench.equal(#sent.walked, 2, "walks")
        bench.equal(sent.walked[1].maps[1], 7, "walked toward the first floor")
        bench.equal(bot:map(), 2, "stopped on the entrance")
        bench.equal(sent.detours[1].leap, 1, "leap chosen")
    end },
    { "a shop on another map is walked to by map, one on this map by tile, one in sight is spoken to", function()
        local spots      = { { map = 2, x = 30, y = 30 }, { map = 3, x = 1, y = 1 } }
        local spot, dest = trip.shop(spots, 1, 5, 5)
        bench.equal(spot, nil, "spot")
        bench.equal(#dest.maps, 2, "maps")
        spot, dest = trip.shop(spots, 2, 5, 5)
        bench.equal(dest.x, 30, "tile")
        spot, dest = trip.shop(spots, 2, 28, 28)
        bench.equal(spot.x, 30, "in sight")
        bench.equal(dest, nil, "no walk")
        bench.equal(trip.shop({}, 1, 5, 5), nil, "no shop")
    end },
    { "the trip walks to the shop's map, then to the shop, and buys what is ordered", function()
        local brain, bot, sent, bag = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        local done, why             = trip.run(brain, bot)
        bench.equal(done, true, "done")
        bench.equal(why, "DONE", "why")
        bench.equal(bag["동동주"], 1, "drinks")
        bench.equal(#sent.walked, 2, "walks")
        bench.equal(bag["노란비서"], 200, "scrolls")
        bench.equal(sent.said[1], "물건 사기 노란비서 200", "said first")
        bench.equal(sent.said[2], "물건 사기 동동주 1", "said next")
    end },
    { "a member that lost nothing buys one more bottle for a mate that left its own with its corpse", function()
        local brain, bot, sent, bag = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        local post                  = require("crew.post")
        local seen                  = brain.observe
        function brain:observe()
            local found = seen(self)
            found.group = table.concat({ "group", "  * buyer", "  mate" }, string.char(10))
            return found
        end
        function brain:post()
        end
        function brain:inventory()
            local found = {}
            for name, count in pairs(bag) do
                for _ = 1, count do
                    found[#found + 1] = { name = name, count = 1 }
                end
            end
            return found
        end
        bag["동동주"] = 1
        post.posted.buyer = { self = { name = "buyer", max_mp = 1000 }, spells = {}, bottles = { "동동주" } }
        sent.roster = { { name = "mate", profile = { self = { name = "mate", max_mp = 1200 }, spells = {}, bottles = {}, corpse = { map = 9, x = 1, y = 1 } } } }
        local done = trip.run(brain, bot)
        post.posted.buyer = nil
        bench.equal(done, true, "done")
        bench.equal(bag["동동주"], 2, "one more bottle")
        bench.equal(sent.said[#sent.said], "물건 사기 동동주 1", "bought")
    end },
    { "a trip that cannot reach the shop is not tried again in the same servicing", function()
        local brain, bot = town({ { type = "NO_ROUTE", map = 1, x = 5, y = 5 }, { type = "NO_ROUTE", map = 1, x = 5, y = 5 } })
        local done, why  = trip.run(brain, bot)
        bench.equal(done, false, "done")
        bench.equal(why, "NO_ROUTE", "why")
        bench.equal(trip.due(brain, bot), false, "due")
        trip.given.buyer, trip.traded.buyer = nil, nil
        bench.equal(trip.due(brain, bot), true, "due in another servicing")
    end },
    { "a purchase that changes nothing is given up for this servicing", function()
        local brain, bot, sent = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.refuse            = true
        local done, why        = trip.run(brain, bot)
        bench.equal(done, false, "done")
        bench.equal(why, "UNCHANGED", "why")
        trip.given.buyer = nil
    end },
    { "goods are sold before the orders are bought", function()
        local brain, bot, sent, bag = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        bag["호박"] = 3
        bench.equal(trip.due(brain, bot), true, "due")
        local done = trip.run(brain, bot)
        bench.equal(done, true, "done")
        bench.equal(sent.said[1], "물건 팔기 호박 3", "said first")
        bench.equal(bag["호박"], 0, "sold")
        bench.equal(bag["노란비서"], 200, "scrolls")
    end },
    { "a servicing taken up again buys nothing it already bought, wherever another shop stands", function()
        local brain, bot, sent, bag = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        local done = trip.run(brain, bot)
        bench.equal(done, true, "done")
        local asked = #sent.said
        bag["노란비서"] = bag["노란비서"] - 50
        bench.equal(trip.due(brain, bot), false, "nothing left for this servicing")
        trip.traded.buyer = nil
        bench.equal(trip.due(brain, bot), true, "bought again in the next servicing")
        bench.equal(#sent.said, asked, "nothing asked meanwhile")
    end },
    { "a buyer beyond a hunting field is left alone and the orders are still bought", function()
        local brain, bot, sent, bag = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        bag["호박"] = 3
        sent.cut = true
        sent.apart = 3
        trip.towns.buyer = nil
        local done = trip.run(brain, bot)
        bench.equal(done, true, "done")
        bench.equal(sent.shunned > 0, true, "asked with the hunting floors shut")
        bench.equal(bag["호박"], 3, "kept")
        bench.equal(bag["노란비서"], 200, "scrolls")
        bench.equal(trip.due(brain, bot), false, "nothing left to do")
        trip.towns.buyer = nil
    end },
    { "a sale that changes nothing is given up and the orders are still bought", function()
        local brain, bot, sent, bag = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        bag["호박"] = 3
        sent.refuse = true
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "done")
        bench.equal(why, "UNCHANGED", "why")
        bench.equal(sent.said[1], "물건 팔기 호박 3", "said first")
        bench.equal(sent.said[2], "물건 사기 노란비서 200", "the scrolls are still asked for")
        bench.equal(sent.said[#sent.said], "물건 사기 동동주 1", "a drink the purse pays without the sale is asked for at last")
        bench.equal(trip.due(brain, bot), false, "given up for this servicing")
        trip.given.buyer = nil
    end },
    { "at the entrance the walk is done and the wait holds until the crew is gathered", function()
        local brain, bot = town({ { type = "HOPPED", to = 2 } })
        together         = false
        bench.equal(trip.gate(brain, bot, 7, { 2 }), true, "arrived")
        bench.equal(trip.await(brain, bot, "gathered", "enter"), true, "held")
        bench.equal(trip.await(brain, bot, "gathered", "enter"), true, "still held")
        together = true
        bench.equal(trip.await(brain, bot, "gathered", "enter"), false, "released")
        bench.equal(trip.await(brain, bot, "gathered", "enter"), false, "nothing left to wait for")
    end },
    { "a ghost knows only the jump of the fallen", function()
        local known = { ["비영사천문"] = 1, ["성황령"] = 2 }
        local jumps = trip.jumps(known, 30, 0, { ["노란비서"] = 3 }, 1, 250, true)
        bench.equal(#jumps, 1, "count")
        bench.equal(jumps[1].spell, "성황령", "spell")
    end },
    { "a crossing is a ticket bought at the seller, a walk to the sailor and the boarding talk; in the cabin only the landing talk", function()
        local route = { ticket = "ticket", seller = "seller", sailor = "sailor", boatman = "boatman", board_menu = { "a", "b" }, cabin = { map = 7 }, land = { map = 8 } }
        local batch = trip.voyage(route, 1, false)
        bench.equal(#batch, 4, "four orders without a ticket")
        bench.equal(batch[1].npcs[1], "seller", "to the seller")
        bench.equal(batch[2].kind .. ":" .. batch[2].npcs[1], "trade:seller", "the ticket is asked for")
        bench.equal(batch[2].needs[1], 1, "at the seller")
        bench.equal(batch[3].npcs[1], "sailor", "to the sailor")
        bench.equal(batch[3].needs[1], 2, "once the ticket is bought")
        bench.equal(batch[4].expect.map, 7, "boarding ends in the cabin")
        bench.equal(batch[4].needs[1], 3, "at the sailor")
        batch = trip.voyage(route, 1, true)
        bench.equal(#batch, 2, "two orders with a ticket")
        bench.equal(batch[1].needs, nil, "the walk needs nothing")
        bench.equal(batch[2].needs[1], 1, "the talk needs the walk")
        batch = trip.voyage(route, 7, true)
        bench.equal(#batch, 1, "one order in the cabin")
        bench.equal(batch[1].npcs[1], "boatman", "the boatman")
        bench.equal(batch[1].expect.map, 8, "landing ends ashore")
    end },
    { "a crossing whose ticket is refused never walks to the sailor, and its failure is kept under the old task name", function()
        local brain, bot, sent = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.refuse            = true
        local route            = { ticket = "ticket", seller = "대방성주모", sailor = "좌성황", boatman = "boatman", board_menu = {}, cabin = { map = 7 }, land = { map = 8 } }
        bench.equal(trip.issue(brain, bot, { task = "BOARD", issue = "ferry", route = route }), true, "issued")
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "failed")
        bench.equal(why, "UNCHANGED", "no ticket came")
        bench.equal(sent.talked, nil, "the sailor is not spoken to")
        bench.equal(trip.named.ferry, "BOARD", "the old task name")
    end },
    { "a ghost sent to the shrine walks there and takes the oath", function()
        local brain, bot, sent = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.ghost             = true
        bench.equal(trip.issue(brain, bot, { task = "REVIVE", issue = "revive" }), true, "issued")
        local done, why = trip.run(brain, bot)
        bench.equal(done, true, "done")
        bench.equal(why, "DONE", "why")
        bench.equal(#sent.walked, 2, "walks")
        bench.equal(sent.talked.opening, 77, "spoke to the shrine")
        bench.equal(#sent.talked.answers, 4, "answers")
        bench.equal(sent.ghost, false, "risen")
    end },
    { "a walk to the shrine that is stopped is taken up again, and dropped when the decision changes", function()
        local brain, bot, sent = town({ { type = "INTERRUPTED" }, { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.ghost             = true
        trip.issue(brain, bot, { issue = "revive" })
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "stopped")
        bench.equal(why, "INTERRUPTED", "why")
        trip.issue(brain, bot, { issue = "revive" })
        bench.equal(#require("crew.orders").view(trip.queues.buyer), 3, "not issued twice")
        bench.equal(trip.issue(brain, bot, { task = "REVIVE" }), false, "another way up was chosen")
        bench.equal(require("crew.orders").idle(trip.queues.buyer), true, "dropped")
        trip.issue(brain, bot, { issue = "revive" })
        bench.equal(trip.run(brain, bot), true, "risen")
        bench.equal(sent.ghost, false, "ghost")
    end },
    { "a walk to the meeting place cut by a server change is taken up again instead of given up", function()
        local brain, bot, sent = town({ { type = "TRANSFERRED" }, { type = "ARRIVED" } })
        local meet             = { issue = "meet", spot = { map = 3, x = 4, y = 4, range = 1 } }
        trip.issue(brain, bot, meet)
        bench.equal(trip.run(brain, bot), false, "cut")
        bench.equal(trip.failed("buyer", "meet"), false, "given up")
        trip.issue(brain, bot, meet)
        bench.equal(trip.run(brain, bot), true, "arrived")
        bench.equal(#sent.walked, 2, "walks")
    end },
    { "one risen at the shrine thanks it for its hp, and fails when that changes nothing", function()
        local brain, bot, sent = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.ghost, sent.hp    = true, 50
        trip.issue(brain, bot, { issue = "revive" })
        bench.equal(trip.run(brain, bot), true, "done")
        bench.equal(sent.said[#sent.said], "감사합니다", "thanked")
        bench.equal(sent.hp, 1000, "filled")
        brain, bot, sent                    = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.ghost, sent.hp, sent.thankless = true, 50, true
        trip.issue(brain, bot, { issue = "revive" })
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "not done")
        bench.equal(why, "UNCHANGED", "why")
    end },
    { "an oath that changes nothing fails", function()
        local brain, bot, sent = town({ { type = "ARRIVED" }, { type = "ARRIVED" } })
        sent.ghost, sent.deaf  = true, true
        trip.issue(brain, bot, { issue = "revive" })
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "done")
        bench.equal(why, "UNCHANGED", "why")
    end },
    { "a walk to the entrance that fails leaves no wait behind", function()
        local brain, bot = town({ { type = "NO_ROUTE", map = 1, x = 5, y = 5 } })
        together         = false
        bench.equal(trip.gate(brain, bot, 7, { 2 }), false, "stopped")
        together = true
        bench.equal(trip.await(brain, bot, "gathered", "enter"), false, "no wait")
        trip.balked.buyer = nil
    end },
    { "a crew member ready to muster walks to the gate instead of an errand the gate does for it", function()
        bench.equal(trip.musters("hunt/ready/muster", "BUFF", 1, nil, nil), "walk", "buff")
        bench.equal(trip.musters("hunt/ready/muster", "REST", 1, nil, nil), "walk", "rest")
        bench.equal(trip.musters("hunt/ready/muster", "OUTFIT", 1, nil, nil), "walk", "outfit")
        bench.equal(trip.musters("hunt/ready/muster", "BUFF", 2, 2, nil), "gate", "on the gate")
    end },
    { "what a death left off the hunting floors is walked to and picked up, and the death is forgotten", function()
        local brain, bot, sent = town({ { type = "ARRIVED" } })
        local lying            = { { oid = 1, x = 0, y = 0 }, { oid = 2, x = 0, y = 0 }, { oid = 3, x = 4, y = 4 } }
        local taken, buried    = 0, nil
        function brain:items()
            return lying
        end
        function brain:loot()
            taken = taken + 1
            return true
        end
        function brain:bury(_, task)
            buried = task
        end
        function bot:position()
            return { 0, 0 }
        end
        bench.equal(trip.issue(brain, bot, { issue = "reclaim", fallen = { map = 9, x = 3, y = 4 } }), true, "issued")
        local done = trip.run(brain, bot)
        bench.equal(done, true, "done")
        bench.equal(sent.walked[1].map, 9, "map")
        bench.equal(sent.walked[1].x, 3, "x")
        bench.equal(sent.walked[1].range, 0, "onto the tile")
        bench.equal(taken, 2, "picks what lies under it")
        bench.equal(buried, "RECOVER", "forgotten")
    end },
    { "a walk to the fallen things that fails leaves a failed order for the decision to give them up on", function()
        local brain, bot = town({ { type = "UNSAFE" } })
        trip.issue(brain, bot, { issue = "reclaim", fallen = { map = 9, x = 3, y = 4 } })
        local done = trip.run(brain, bot)
        bench.equal(done, false, "not done")
        bench.equal(trip.failed("buyer", "reclaim"), true, "failed")
        bench.equal(trip.failed("buyer", "reclaim"), false, "told once")
    end },
    { "a member headed back alone for what it dropped on a floor musters with its crew instead", function()
        bench.equal(trip.musters("hunt/ready/muster", "RECOVER", 1, nil, nil), "walk", "recover")
    end },
    { "an invite is done once the name is in my group and fails when it is not", function()
        local brain, bot = town({})
        local group      = ""
        function brain:observe()
            return { now = 0, group = group }
        end
        trip.issue(brain, bot, { issue = "crew", name = "mate" })
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "not joined")
        bench.equal(why, "UNANSWERED", "why")
        group = "buyer mate"
        trip.issue(brain, bot, { issue = "crew", name = "mate" })
        bench.equal(trip.run(brain, bot), true, "joined")
        bench.equal(trip.named.crew, "GROUP", "kept under the old task")
    end },
    { "a parting is done once no name of the crew is left in my group, and remembers whom it left", function()
        local brain, bot = town({})
        local group      = "buyer mate"
        local kept       = nil
        function brain:observe()
            return { now = 40, group = group }
        end
        function brain:remember(_, key, value)
            kept = { key = key, value = value }
        end
        trip.issue(brain, bot, { issue = "part", names = { "mate" }, waited = 9 })
        local done, why = trip.run(brain, bot)
        bench.equal(done, false, "still grouped")
        bench.equal(why, "REFUSED", "why")
        bench.equal(kept, nil, "nothing remembered")
        group = ""
        trip.issue(brain, bot, { issue = "part", names = { "mate" }, waited = 9 })
        bench.equal(trip.run(brain, bot), true, "parted")
        bench.equal(kept.key, "left", "key")
        bench.equal(kept.value.names[1], "mate", "names")
        bench.equal(kept.value.waited, 9, "waited")
        bench.equal(kept.value.at, 40, "at")
    end },
    { "a fallen member its crew gave up on goes to the shrine whatever the old decision was", function()
        bench.equal(trip.shrines("revive/shrine", 7, 7, nil), true, "given up here")
        bench.equal(trip.shrines("revive/shrine", 7, 7, "revive"), false, "already going")
        bench.equal(trip.shrines("revive/shrine", nil, 7, nil), false, "the crew said nothing")
        bench.equal(trip.shrines("revive/shrine", 7, 8, nil), false, "another map")
        bench.equal(trip.shrines("revive/await", 7, 7, nil), false, "a raiser")
    end },
    { "the old decision stands off the muster, for any other task and on a map the walk failed from", function()
        bench.equal(trip.musters("hunt/ready/service", "BUFF", 1, nil, nil), nil, "servicing")
        bench.equal(trip.musters("choose", "REST", 1, nil, nil), nil, "no ground")
        bench.equal(trip.musters("hunt/ready/muster", "FIELD", 1, nil, nil), nil, "field")
        bench.equal(trip.musters("hunt/ready/muster", "DEFEND", 1, nil, nil), nil, "defend")
        bench.equal(trip.musters("hunt/ready/muster", "BUFF", 1, nil, 1), nil, "balked")
        bench.equal(trip.musters("hunt/ready/muster", "BUFF", 3, nil, 1), "walk", "another map")
    end },
    { "the food of a servicing is chosen once and kept while the purse changes", function()
        local brain, bot = town({})
        local servicing  = { at = 7 }
        local money      = 5000
        function brain:recall(_, key)
            return key == "servicing" and servicing or nil
        end
        function brain:observe()
            return { spells = {}, max_hp = 300, max_mp = 0, money = money, now = 0, beast = 0, class = "WARRIOR", level = 5 }
        end
        function brain:route()
            return {}
        end
        trip.kept(brain, bot, brain:observe())
        local first = servicing.fare
        bench.equal(first ~= nil and first.name ~= nil, true, "a food is chosen")
        money = 1
        trip.kept(brain, bot, brain:observe())
        bench.equal(servicing.fare, first, "kept with an empty purse")
    end },
    { "no food is planned by one that can pay now for a lesson that heals", function()
        local brain, bot = town({})
        local servicing  = { at = 7 }
        local grows      = false
        function brain:recall(_, key)
            if key == "grows" then
                return grows
            end
            return key == "servicing" and servicing or nil
        end
        function brain:observe()
            return { spells = {}, max_hp = 300, max_mp = 0, money = 5000, now = 0, beast = 0, class = "WARRIOR", level = 10 }
        end
        function brain:route()
            return {}
        end
        function bot:item_count(name)
            return name == "도토리" and 70 or 0
        end
        trip.kept(brain, bot, brain:observe())
        bench.equal(servicing.fare ~= nil and servicing.fare.name ~= nil, true, "one that does not learn buys food")
        servicing, grows = { at = 8 }, true
        trip.kept(brain, bot, brain:observe())
        bench.equal(servicing.fare, nil, "the lesson heals, so no food is chosen")
    end },
    { "a walker prices a step beside an unbeaten chaser by the time it needs to win back the blows it takes there", function()
        local threatens = { [443] = { hit = 100, period = 1000 } }
        local seen      = { max_hp = 2000, pace = { step = 250 } }
        local bare      = trip.menaces(threatens, seen, nil)
        bench.equal(bare[443].lag, 4, "the toad moves one tile while the walker moves four")
        bench.equal(bare[443].cost > 0, true, "a blow costs steps")
        local fed = trip.menaces(threatens, seen, { item = "도토리", hp = 1000 })
        bench.equal(fed[443].cost < bare[443].cost, true, "a quicker heal makes the same blow cheaper")
        bench.equal(next(trip.menaces(threatens, { max_hp = 0 }, nil)), nil, "a body that cannot heal at all prices nothing")
    end },
    { "a bottle is handed over only within the reach of a trade, so the giver walks up to the taker first", function()
        local path  = "integration.lib.trade"
        local kept  = package.loaded[path]
        local cases = {
            { at = 10, event = "ARRIVED",     state = "done",    asked = 1, tried = "fell" },
            { at = 10, event = "NO_ROUTE",    state = "failed",  asked = 0, tried = "fell" },
            { at = 10, event = "INTERRUPTED", state = "stopped", asked = 0 },
        }
        for _, case in ipairs(cases) do
            local brain, bot, sent, bag = town({ { type = case.event } })
            local asked, memory         = 0, {}
            local real                  = bot.position
            bag["동동주"]                  = 2
            sent.allies                 = { mate = { oid = 3, x = case.at, y = 7 } }
            function brain:recall(_, key)
                return memory[key]
            end
            function brain:remember(_, key, value)
                memory[key] = value
            end
            function brain:walk(_, destination)
                sent.walked[#sent.walked + 1] = destination
                if case.event == "ARRIVED" then
                    bot.position = function()
                        return { 6, 7 }
                    end
                end
                return { type = case.event, map = 1, x = real(bot)[1], y = real(bot)[2] }
            end
            function bot:item_slot()
                return 0
            end
            package.loaded[path] = {
                dialog_oid = function() end,
                type_is = function() end,
                request = function()
                    asked = asked + 1
                    return {}
                end,
                up_item_upload = function()
                    return {}
                end,
                lock = function()
                    bag["동동주"] = 1
                    return {}
                end,
            }
            local state = trip.acts.give(brain, bot, { to = "mate", item = "동동주", lost = "fell", spot = { map = 1, x = case.at, y = 7 } })
            package.loaded[path] = kept
            bench.equal(state, case.state, case.event)
            bench.equal(asked, case.asked, "asks for the trade after " .. case.event)
            bench.equal((memory.shared or {}).mate, case.tried, "remembers the try after " .. case.event)
            bench.equal(sent.walked[1].range, 4, "as near as a trade needs")
        end
    end },
    { "a poisoned walker lifts the poison before it mends a wound that is smaller than what the poison still takes", function()
        local sent = stroll({ { type = "HURT", map = 1, x = 5, y = 5 }, { type = "ARRIVED", map = 2, x = 5, y = 5 } }, { hp = 807000, buffs = { "중독" }, buff_left = { ["중독"] = 15000 } }, {}, 0)
        bench.equal((sent.casts[1] or ""):match("^[^@]+"), "해독", "the poison goes first")
    end },
    { "a wounded walker does not stand to mend while chasers would take more than the mend gives", function()
        local sent = stroll({ { type = "HURT", map = 1, x = 5, y = 5 }, { type = "ARRIVED", map = 2, x = 5, y = 5 } }, {}, weasels(2, 3), 1000)
        bench.equal(#sent.casts, 0, "walks on")
        bench.equal(#sent.walked, 2, "both walks")
    end },
    { "a wounded walker out of reach mends in place until it can take what the road ahead costs", function()
        local sent = stroll({ { type = "HURT", map = 1, x = 5, y = 5 }, { type = "ARRIVED", map = 2, x = 5, y = 5 } }, { hp = 780000 }, {}, 1000)
        bench.equal(#sent.casts, 6, "as many mends as fit")
        bench.equal(sent.casts[6], "현자의기원@0", "all before the first step")
    end },
    { "a walker that the mobs around it can fell before its next look leaves by its recall, a hale one walks on", function()
        local doomed               = { type = "DOOMED", map = 1, x = 6, y = 5 }
        local walks                = { doomed, { type = "JUMPED", map = 9, to = 9, x = 5, y = 5, detail = "귀환" }, { type = "ARRIVED", map = 2, x = 5, y = 5 } }
        local sent, arrived, event = stroll(walks, { hp = 60000 }, weasels(4, 1), 1000)
        bench.equal(sent.detours[2].leap, 1, "takes the recall")
        bench.equal(arrived, false, "the trip ends there")
        bench.equal(event.type, "FLED", "told as a flight")
        local hale, reached = stroll({ { type = "ARRIVED", map = 2, x = 5, y = 5 } }, { hp = 812500 }, weasels(4, 1), 1000)
        bench.equal(#hale.detours[1].fatal, 0, "no tile is its end at full health")
        bench.equal(reached, true, "arrives")
    end },
    { "a tile beside a chaser that is due to strike is fatal to a weak walker, a tile away from it is not", function()
        local arrive = { type = "ARRIVED", map = 2, x = 5, y = 5 }
        local ermine = { { oid = 1, id = 1502, x = 7, y = 5, ratio = 1, speed = 750, acted = -700 } }
        local fatal  = stroll({ arrive }, { hp = 60000 }, ermine, 1000).detours[1].fatal
        bench.equal(#fatal, 1, "one tile")
        bench.equal(fatal[1].x .. "," .. fatal[1].y, "6,5", "the one beside it")
        ermine[1].acted = -100
        bench.equal(#stroll({ arrive }, { hp = 60000 }, ermine, 1000).detours[1].fatal, 0, "it just acted")
    end },
    { "a walker with no way out walks on whatever the next tile costs", function()
        local ermine        = { { oid = 1, id = 1502, x = 7, y = 5, ratio = 1, speed = 750, acted = -700 } }
        local sent, reached = stroll({ { type = "ARRIVED", map = 2, x = 5, y = 5 } }, { hp = 60000, mp = 0, max_mp = 0 }, ermine, 1000)
        bench.equal(#sent.detours[1].fatal, 0, "nothing to stop for")
        bench.equal(reached, true, "arrives")
    end },
    { "a chaser is timed against a walked tile, not against how fast the server answers", function()
        local found = trip.menaces({ [1500] = { hit = 28000, period = 750 } }, { max_hp = 812500, pace = { step = 20 } }, nil)
        bench.equal(found[1500].lag, 750 / trip.pace, "one tile of the chaser")
    end },
    { "a walker shut in by a mob leaves by its recall when the wait for it would be its end, else it waits", function()
        local shut   = { type = "OCCUPIED", detail = "MOB", oid = 1, map = 1, x = 6, y = 5, gx = 7, gy = 5 }
        local arrive = { type = "ARRIVED", map = 2, x = 5, y = 5 }
        local ermine = { { oid = 1, id = 1502, x = 6, y = 5, ratio = 1, speed = 750, acted = -200 } }
        local sent, arrived, event = stroll({ shut, { type = "JUMPED", map = 9, to = 9, x = 5, y = 5, detail = "귀환" }, arrive }, { hp = 60000, cut = true }, ermine, 1000)
        bench.equal(sent.detours[2].leap, 1, "takes the recall")
        bench.equal(arrived, false, "the trip ends there")
        bench.equal(event.type, "FLED", "told as a flight")
        bench.equal(sent.waited, nil, "no wait beside it")
        local calm, reached = stroll({ shut, arrive }, { hp = 800000, cut = true }, ermine, 1000)
        bench.equal(calm.waited, 750, "a hale one waits for it")
        bench.equal(reached, true, "and goes on")
    end },
    { "a walker too dry to mend fills its mana before a road that costs more than it has, not before a safe one nor while poisoned", function()
        local learned = { { name = "공력증강", slot = 3 }, { name = "현자의기원", slot = 1 } }
        local arrive  = { type = "ARRIVED", map = 2, x = 5, y = 5 }
        local function first(body, toll)
            body.spells, body.hp = learned, body.hp or 780000
            return (stroll({ { type = "HURT", map = 1, x = 5, y = 5 }, arrive }, body, {}, toll)).casts[1]
        end
        bench.equal(first({ mp = 100 }, 100000), "공력증강@0", "fills it before the first step")
        bench.equal(first({ mp = 100 }, 0), nil, "a safe road needs none")
        bench.equal(first({ mp = 100, hp = 40000, buffs = { "중독" }, buff_left = { ["중독"] = 30000 }, max_mp = 2000000 }, 100000), nil, "the poison would take what is left")
    end },
}
