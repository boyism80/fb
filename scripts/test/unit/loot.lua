local bench   = require("test.bench")
local hands   = require("crew.hands")
local legs    = require("crew.legs")
local loot    = require("crew.loot")
local tactics = require("crew.tactics")
local field   = require("crew.field")

local function trio()
    local crew = bench.crew()
    local lead = bench.join(crew, "lead", "warrior4", 10, 10)
    local mend = bench.join(crew, "mend", "poet4", 10, 13)
    for _, member in ipairs({ lead, mend }) do
        member.buffs["보호"] = crew.now + 100000
        member.buffs["무장"] = crew.now + 100000
    end
    return crew, lead, mend
end

local function pile(oid, x, y, price)
    return { oid = oid, x = x, y = y, oids = { oid }, price = price or 10 }
end

local function earning(crew)
    crew.since, crew.dropped = crew.now - 10000, 1000
end

local function free()
    return 5
end

return {
    { "only what lies on the tile I fell on is my own pile, the same thing elsewhere is plain loot", function()
        local fallen = { map = 1, x = 8, y = 19, left = 100, items = { ["홍주"] = 3 } }
        local seen   = { { oid = 1, x = 8, y = 19, names = { "홍주" } }, { oid = 2, x = 8, y = 17, names = { "홍주" } } }
        local found  = loot.piles(seen, {}, function()
            return 0
        end, {}, fallen)
        bench.equal(#found, 1, "the one elsewhere has no room and is no pile")
        bench.equal(found[1].x .. "," .. found[1].y .. "," .. tostring(found[1].own), "8,19,true", "mine on the tile I fell on")
    end },
    { "a pile is worth taking when something in it sells or is kept and the bag has room for all of it", function()
        bench.equal(loot.worth({ "호박" }, {}, free), true, "sells")
        bench.equal(loot.worth({ "없는물건" }, {}, free), false, "unknown")
        bench.equal(loot.worth({ "없는물건" }, { ["없는물건"] = 1 }, free), true, "kept")
        bench.equal(loot.worth({ "은전" }, {}, function()
            return 0
        end), true, "money needs no room")
        bench.equal(loot.price({ "은전", "호박" }) > loot.price({ "호박" }), true, "money counts at its least amount")
        bench.equal(loot.worth({ "호박" }, {}, function()
            return 0
        end), false, "no room")
    end },
    { "a thing that takes a new bag slot pays what the slot would hold of this ground's drops once the lap fills the bag, unless it is among what fills it", function()
        local ground = { floors = { { mobs = { { id = 176, count = 1000 } } } } }
        local fresh  = function()
            return true
        end
        local seen   = { { oid = 1, x = 3, y = 3, names = { "호박" } }, { oid = 2, x = 5, y = 3, names = { "은전" } } }
        bench.equal(loot.slot(ground, 1000)("호박"), 0, "room for the whole lap")
        local slot = loot.slot(ground, 1)
        bench.equal(slot("호박") > 0, true, "a full bag gives the slot a price")
        local found = loot.piles(seen, {}, free, {}, nil, slot, fresh)
        bench.equal(found[1].price, loot.price({ "호박" }) - slot("호박"), "a new slot costs")
        bench.equal(found[2].price, loot.price({ "은전" }), "money takes no slot")
        found = loot.piles({ { oid = 3, x = 3, y = 3, names = { "사슴고기" } } }, {}, free, {}, nil, slot, fresh)
        bench.equal(found[1].price, loot.price({ "사슴고기" }), "the ground's own best drop is what the slot is for")
        found = loot.piles(seen, { ["호박"] = 1 }, free, {}, nil, slot, fresh)
        bench.equal(found[1].price, loot.price({ "호박" }), "a kept thing takes its slot free")
        found = loot.piles(seen, {}, free, {}, nil, slot, function()
            return false
        end)
        bench.equal(found[1].price, loot.price({ "호박" }), "a thing that tops up a stack takes no slot")
        bench.equal(loot.fresh({ { name = "사슴고기", count = 3 } }, "사슴고기"), false, "a stack with room")
        bench.equal(loot.fresh({ { name = "사슴고기", count = 100 } }, "사슴고기"), true, "a full stack")
    end },
    { "items on one tile are one pile, and a pile that gave nothing is left out", function()
        local seen  = { { oid = 5, x = 3, y = 3, names = { "호박" } }, { oid = 4, x = 3, y = 3, names = { "호박" } }, { oid = 9, x = 6, y = 3, names = { "호박" } } }
        local found = loot.piles(seen, {}, free, { [9] = true })
        bench.equal(#found, 1, "piles")
        bench.equal(found[1].oid, 4, "oid")
        bench.equal(#found[1].oids, 2, "items")
    end },
    { "a pile beyond the striker's sight stays the striker's though a healer that may not take it stands nearer", function()
        local crew = bench.crew(40, 21)
        local lead = bench.join(crew, "lead", "warrior4", 30, 10)
        local mend = bench.join(crew, "mend", "poet4", 28, 10)
        lead.piles = { pile(1, 12, 10) }
        mend.piles = lead.piles
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid, 1, "the striker keeps it")
        bench.equal(crew.orders.mend.pile, nil, "the healer may not walk out of the striker's sight")
    end },
    { "a pile on a tile nobody can stand on, such as a warp or a door, is never claimed", function()
        local crew = bench.crew(21, 21, { { 12, 10 } }, { { 10, 12 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        lead.piles = { pile(1, 12, 10), pile(2, 14, 10) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid, 2, "the reachable one")
        lead.piles  = { pile(1, 12, 10), pile(3, 10, 12) }
        crew.claims = nil
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "none")
    end },
    { "a pile stays wanted from a doorway, and a door that failed does not hide a pile", function()
        local crew = bench.crew(21, 21, { { 10, 12 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 12)
        local own  = pile(1, 14, 12)
        own.own    = true
        lead.piles = { own }
        bench.equal(legs.gather(crew, lead, { pile = own }) ~= nil, true, "a step off the doorway")
        bench.equal((lead.barred or {})[1], nil, "still wanted")
        local doors = {}
        for direction = 1, 4 do
            doors[(lead.y + field.DY[direction]) * crew.field.width + lead.x + field.DX[direction]] = field.BACK[direction]
        end
        lead.stalled = crew.now - 2 * crew.pace
        legs.depart(crew, lead, { doors = doors, steps = {}, hops = {} })
        for key in pairs(doors) do
            own.oid = key
            bench.equal(loot.near(crew, lead, function() end) == own, true, "a door's mark is not a pile's")
        end
    end },
    { "with no mob in sight the nearest pile is walked to and picked by the legs on it", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 14, 10), pile(2, 12, 10) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 2, "nearest")
        bench.equal(crew.orders.lead.modes[1], "gather", "mode")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "toward the pile")
        lead.x = 12
        bench.ready(crew)
        local _, _, pick = legs.run(crew, lead, crew.orders.lead)
        bench.equal(pick ~= nil and pick.oid or nil, 2, "picks")
    end },
    { "with a mob in sight a pile underfoot is picked by the legs while the hands keep fighting", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 12, 10), pile(2, 10, 10) }
        bench.mob(crew, 7, 11, 10)
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 2, "only the one underfoot")
        bench.equal(crew.orders.lead.modes[1] ~= "gather", true, "legs keep fighting")
        bench.equal(hands.run(crew, lead, crew.orders.lead).kind ~= "pick", true, "hands keep fighting")
        local _, _, pick = legs.run(crew, lead, crew.orders.lead)
        bench.equal(pick ~= nil and pick.oid or nil, 2, "legs pick")
    end },
    { "a walk to a pile is kept while no hunted mob can reach the walker before it gets there, so a mob coming into sight and out does not turn it", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 14, 10) }
        bench.mob(crew, 7, 2, 10)
        bench.ready(crew)
        crew.prey = {}
        tactics.orders(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "keeps the pile")
        bench.equal(crew.orders.lead.modes[1], "gather", "walks to it")
        crew.mobs[7] = nil
        tactics.orders(crew)
        bench.equal(crew.orders.lead.modes[1], "gather", "the same with the mob out of sight")
        bench.mob(crew, 7, 2, 10)
        crew.prey = { [7] = true }
        tactics.orders(crew)
        bench.equal(crew.orders.lead.modes[1], "gather", "a hunted mob too far to reach the walker in time")
    end },
    { "a healer that set out for a pile walks on to it while a hunted mob at the edge of its sight comes and goes", function()
        local crew, _, mend = trio()
        earning(crew)
        mend.piles = { pile(1, 10, 16, 400) }
        local seen = {}
        for beat = 1, 8 do
            if beat % 2 == 1 then
                bench.mob(crew, 7, 18, 3, { damage = 1 })
            else
                crew.mobs[7] = nil
            end
            bench.ready(crew)
            if mend.x == 10 and mend.y == 16 then
                break
            end
            bench.equal(crew.orders.mend.modes[1], "gather", "walks to the pile at beat " .. beat)
            local step = legs.run(crew, mend, crew.orders.mend)
            bench.equal(step ~= nil, true, "a step at beat " .. beat)
            mend.x, mend.y = mend.x + field.DX[step], mend.y + field.DY[step]
            local key = mend.x .. "," .. mend.y
            bench.equal(seen[key], nil, "never back on " .. key)
            seen[key] = true
            crew.now = crew.now + crew.pace
        end
        bench.equal(mend.x == 10 and mend.y == 16, true, "on the pile")
    end },
    { "a pile walk that gains no step for its first steps and the look-ahead is given up and the pile is left", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 14, 10) }
        bench.ready(crew)
        bench.equal(lead.task ~= nil and lead.task.oid or nil, 1, "set out")
        crew.now = crew.now + (lead.task.steps + crew.horizon) * crew.pace + 1
        bench.ready(crew)
        bench.equal(lead.task, nil, "given up")
        bench.equal(lead.barred ~= nil and lead.barred[1] or nil, true, "left")
    end },
    { "a pile walk is kept when a mob steps onto the pile, and a pile a mob already stands on is not taken up", function()
        local crew, lead, mend = trio()
        mend.piles             = { pile(1, 10, 17, 400) }
        bench.ready(crew)
        bench.equal(mend.task ~= nil and mend.task.oid or nil, 1, "set out")
        bench.mob(crew, 9, 10, 17)
        bench.ready(crew)
        bench.equal(mend.task ~= nil and mend.task.oid or nil, 1, "kept with the mob on it")
        mend.task, mend.piles = nil, { pile(2, 10, 17, 400) }
        bench.ready(crew)
        bench.equal(mend.task, nil, "not taken up under the mob")
    end },
    { "a healer's pile walk is kept while its own steps take its striker off its screen, and ends when the striker leaves the pile's sight", function()
        local crew, lead, mend = trio()
        mend.y                 = 20
        mend.piles             = { pile(1, 10, 17, 400) }
        bench.ready(crew)
        bench.equal(mend.task ~= nil and mend.task.oid or nil, 1, "set out with the striker off its screen")
        mend.y = 19
        bench.ready(crew)
        bench.equal(crew.orders.mend.modes[1], "gather", "still off its screen one step on")
        lead.y = 1
        bench.ready(crew)
        bench.equal(mend.task, nil, "ended")
        bench.equal(crew.orders.mend.modes[1] ~= "gather", true, "back to its striker")
    end },
    { "a crew on its way to the next floor walks on to a pile while a mob it leaves alone comes into sight and out", function()
        local crew  = bench.crew(31, 21, nil, { { 0, 10, false, 7 } })
        local lead  = bench.join(crew, "lead", "warrior4", 10, 10)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        earning(crew)
        lead.piles = { pile(1, 16, 10, 40000) }
        local seen = {}
        for beat = 1, 12 do
            crew.mobs[7] = nil
            if lead.x >= 12 then
                bench.mob(crew, 7, lead.x + 8, 3, { damage = 1 })
            end
            bench.ready(crew)
            crew.prey, crew.advance, crew.bound = {}, true, crew.onward
            tactics.orders(crew)
            if lead.x == 16 and lead.y == 10 then
                break
            end
            local step = legs.run(crew, lead, crew.orders.lead)
            bench.equal(step ~= nil, true, "a step at beat " .. beat)
            lead.x, lead.y = lead.x + field.DX[step], lead.y + field.DY[step]
            local key = lead.x .. "," .. lead.y
            bench.equal(seen[key], nil, "never back on " .. key)
            seen[key] = true
            crew.now  = crew.now + crew.pace
        end
        bench.equal(lead.x == 16 and lead.y == 10, true, "on the pile")
    end },
    { "a member walks on to its corpse while a mob its crew leaves alone comes into sight and out", function()
        local crew, lead, mend = trio()
        lead.x, lead.y         = 7, 10
        mend.x, mend.y         = 9, 10
        crew.route             = function(map)
            return map
        end
        mend.corpse            = { x = 16, y = 10 }
        mend.lost              = mend.corpse
        mend.piles             = { { oid = -1, x = 16, y = 10, oids = {}, price = 0, own = true } }
        local seen             = {}
        for beat = 1, 9 do
            crew.mobs[7] = nil
            if mend.x >= 12 then
                bench.mob(crew, 7, 20, 3, { damage = 1 })
            end
            bench.ready(crew)
            if mend.x == 16 and mend.y == 10 then
                break
            end
            local step = legs.run(crew, mend, crew.orders.mend)
            bench.equal(step ~= nil, true, "a step at beat " .. beat)
            mend.x, mend.y = mend.x + field.DX[step], mend.y + field.DY[step]
            local key      = mend.x .. "," .. mend.y
            bench.equal(seen[key], nil, "never back on " .. key)
            seen[key]      = true
            crew.now       = crew.now + crew.pace
        end
        bench.equal(mend.x == 16 and mend.y == 10, true, "on its corpse")
    end },
    { "a member waits by its crew while a mob they hunt is in sight of its corpse", function()
        local crew, lead, mend = trio()
        lead.x, lead.y         = 7, 10
        mend.x, mend.y         = 9, 10
        mend.corpse            = { x = 16, y = 10 }
        mend.lost              = mend.corpse
        mend.piles             = { { oid = -1, x = 16, y = 10, oids = {}, price = 0, own = true } }
        bench.mob(crew, 7, 15, 10)
        bench.ready(crew)
        bench.equal(crew.prey[7], true, "hunted for the corpse")
        bench.equal(legs.gather(crew, mend, { pile = mend.piles[1] }), nil, "not yet fetched")
    end },
    { "a member on its way to its corpse stops for a mob that comes beside it and walks on once that mob is gone", function()
        local crew, lead, mend = trio()
        lead.x, lead.y         = 7, 10
        mend.x, mend.y         = 12, 10
        mend.corpse            = { x = 16, y = 10 }
        mend.lost              = mend.corpse
        mend.piles             = { { oid = -1, x = 16, y = 10, oids = {}, price = 0, own = true } }
        bench.mob(crew, 7, 20, 3, { damage = 1 })
        bench.ready(crew)
        bench.equal(legs.gather(crew, mend, { pile = mend.piles[1] }) ~= nil, true, "a far mob does not stop it")
        crew.mobs[7].x, crew.mobs[7].y = 12, 9
        crew.now                       = crew.now + crew.pace
        bench.ready(crew)
        bench.equal(crew.prey[7], true, "hunted as soon as it stands beside a member")
        bench.equal(legs.gather(crew, mend, { pile = mend.piles[1] }), nil, "stops for it")
        crew.mobs[7] = nil
        crew.now     = crew.now + crew.pace
        bench.ready(crew)
        bench.equal(legs.gather(crew, mend, { pile = mend.piles[1] }) ~= nil, true, "and walks on")
    end },
    { "a crew walking out for supplies walks on to a pile while a mob it leaves alone comes into sight and out", function()
        local crew = bench.crew(31, 21, nil, { { 30, 10 } })
        local lead = bench.join(crew, "lead", "warrior4", 14, 10)
        lead.short = true
        earning(crew)
        lead.piles = { pile(1, 6, 10, 40000) }
        local seen = {}
        for beat = 1, 14 do
            crew.mobs[7] = nil
            if lead.x <= 11 then
                bench.mob(crew, 7, lead.x - 8, 3, { damage = 1 })
            end
            bench.ready(crew)
            bench.equal(crew.leaving, "supply", "leaving at beat " .. beat)
            if lead.x == 6 and lead.y == 10 then
                break
            end
            local step = legs.run(crew, lead, crew.orders.lead)
            bench.equal(step ~= nil, true, "a step at beat " .. beat)
            lead.x, lead.y = lead.x + field.DX[step], lead.y + field.DY[step]
            local key = lead.x .. "," .. lead.y
            bench.equal(seen[key], nil, "never back on " .. key)
            seen[key] = true
            crew.now  = crew.now + crew.pace
        end
        bench.equal(lead.x == 6 and lead.y == 10, true, "on the pile")
    end },
    { "once the striker has stepped through to the next floor nobody left behind walks to a pile, so the striker is alone there as briefly as can be", function()
        local crew, lead, mend = trio()
        mend.piles = { pile(1, 10, 15, 400) }
        bench.ready(crew)
        bench.equal(mend.task ~= nil and mend.task.oid or nil, 1, "set out before the crossing")
        lead.elsewhere = 9999
        bench.ready(crew)
        bench.equal(mend.task, nil, "the walk ends once the striker is over")
        bench.equal(crew.orders.mend.pile, nil, "no pile")
        mend.y = 15
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile ~= nil and crew.orders.mend.pile.oid or nil, 1, "one underfoot is still picked")
        bench.equal(crew.orders.mend.modes[1] ~= "gather", true, "without stopping for it")
    end },
    { "a walk to a pile is judged at the pile, so stepping toward a mob beyond it does not turn the walk", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 14, 10) }
        bench.mob(crew, 7, 20, 10)
        bench.ready(crew)
        bench.equal(crew.orders.lead.modes[1], "gather", "set out")
        for x = 11, 13 do
            lead.x = x
            bench.ready(crew)
            bench.equal(crew.orders.lead.modes[1], "gather", "still on its way at " .. x)
        end
    end },
    { "a walk to a pile begun within a screen's steps is kept when a step round a mob makes it one longer, and none is begun from there", function()
        local crew = bench.crew(40, 21)
        local lead = bench.join(crew, "lead", "warrior4", 10, 12)
        bench.join(crew, "mend", "poet4", 12, 10)
        bench.mob(crew, 7, 18, 12)
        lead.piles = { pile(1, 17, 4, 1000000) }
        earning(crew)
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "begun at 15 steps")
        lead.y = 13
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "kept at 16 steps")
        lead.task = nil
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "not begun at 16 steps")
    end },
    { "a member other than the striker walks only to piles in the striker's sight", function()
        local crew, _, mend = trio()
        mend.piles          = { pile(1, 10, 19) }
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile, nil, "out of the striker's sight")
        mend.piles = { pile(2, 10, 16) }
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile ~= nil and crew.orders.mend.pile.oid or nil, 2, "in its sight")
    end },
    { "a striker closing in takes the step onto a pile when two steps come as near", function()
        local crew, lead = trio()
        lead.spells      = {}
        bench.mob(crew, 7, 13, 13, { damage = 1 })
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "first of the two")
        lead.piles = { pile(1, 10, 11) }
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 3, "the one with the pile")
    end },
    { "a healer that holds its place walks to a pile that holds as well while a mob stays in its sight on the way", function()
        local crew, _, mend = trio()
        mend.y              = 12
        bench.mob(crew, 7, 16, 8, { damage = 1 })
        mend.piles = { pile(1, 11, 12, 200) }
        bench.ready(crew)
        earning(crew)
        bench.ready(crew)
        bench.equal(crew.toll, 0.2, "money and exp per ms")
        bench.equal(crew.orders.mend.pile ~= nil and crew.orders.mend.pile.oid or nil, 1, "ordered")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 2, "a step for 200")
        mend.piles = { pile(3, 11, 12, 40) }
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), 2, "for 40 as well, since it casts on the way and loses nothing")
    end },
    { "a healer walks past its heal reach to a pile in the striker's sight only while the striker outlasts the walk there and back", function()
        local crew, lead, mend = trio()
        bench.mob(crew, 7, 18, 3, { damage = 1 })
        earning(crew)
        mend.piles = { pile(1, 10, 16, 400) }
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile ~= nil and crew.orders.mend.pile.oid or nil, 1, "in the striker's sight")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 3, "walks to it")
        mend.piles = { pile(2, 10, 18, 400) }
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile, nil, "out of the striker's sight")
        mend.piles = { pile(1, 10, 16, 400) }
        lead.hp    = 300
        bench.mob(crew, 8, 11, 10, { damage = 2000, acted = crew.now })
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile, nil, "the striker would fall first")
    end },
    { "with a hunted mob in sight a member that cannot stand one blow still sets out for a pile no blow reaches on the way", function()
        local crew, lead = trio()
        lead.spells      = {}
        bench.mob(crew, 7, 13, 13, { damage = 1000 })
        earning(crew)
        lead.piles = { pile(1, 8, 10, 300) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "worth the detour")
        lead.task = nil
        lead.hp   = crew.orders.lead.blow
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "no blow lands on the walk")
    end },
    { "a striker turning aside for a pile picks it on arrival and walks on, never back and forth", function()
        local crew, lead = trio()
        lead.spells      = {}
        bench.mob(crew, 7, 13, 13, { damage = 1 })
        earning(crew)
        lead.piles = { pile(1, 8, 10, 300) }
        local picked, path = nil, {}
        for _ = 1, 6 do
            bench.ready(crew)
            local step, _, pick = legs.run(crew, lead, crew.orders.lead)
            if pick ~= nil then
                picked                = pick.oid
                lead.piles            = {}
                crew.orders.lead.pile = nil
            end
            if step ~= nil then
                lead.x, lead.y = lead.x + field.DX[step], lead.y + field.DY[step]
            end
            path[#path + 1] = lead.x .. "," .. lead.y
            crew.now        = crew.now + crew.pace
        end
        bench.equal(picked, 1, "picked")
        local first, again = nil, nil
        for index, at in ipairs(path) do
            if at == "8,10" then
                first, again = first or index, first ~= nil and index or again
            end
        end
        bench.equal(first ~= nil, true, "reached")
        bench.equal(again, nil, "never back on it")
    end },
    { "a striker closing in turns aside for a pile when its price beats the extra steps", function()
        local crew, lead = trio()
        lead.spells      = {}
        bench.mob(crew, 7, 13, 13, { damage = 1 })
        earning(crew)
        lead.piles = { pile(1, 8, 10, 100) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "no order for 100")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "four extra steps cost more than 100")
        lead.piles = { pile(1, 8, 10, 300) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "ordered for 300")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 4, "but not more than 300")
    end },
    { "a striker stepping away from a blow steps onto a tile that holds whatever pile lies near", function()
        local function away(piles)
            local crew = bench.crew()
            local me   = bench.join(crew, "lead", "warrior4", 10, 11)
            bench.mob(crew, 1, 10, 10, { acted = crew.now - 300 })
            earning(crew)
            me.piles = piles
            bench.ready(crew)
            local _, wake = legs.run(crew, me, crew.orders.lead)
            crew.now      = wake + 1
            bench.ready(crew)
            local direction = legs.run(crew, me, crew.orders.lead)
            assert(direction ~= nil, "steps away")
            local x, y = me.x + field.DX[direction], me.y + field.DY[direction]
            return legs.holds(crew, require("crew.danger").view(crew, me.name), me, x, y, crew.now + crew.pace), x, y
        end
        bench.equal(away({}), true, "holds with no pile")
        for _, at in ipairs({ { 8, 11 }, { 12, 11 }, { 10, 13 }, { 9, 11 }, { 11, 11 }, { 10, 12 } }) do
            local holds, x, y = away({ pile(1, at[1], at[2], 100000) })
            bench.equal(holds, true, "holds with a pile at " .. at[1] .. "," .. at[2])
            bench.equal(math.abs(x - 10) + math.abs(y - 10) > 1, true, "off the mob with a pile at " .. at[1] .. "," .. at[2])
        end
    end },
    { "the pile my death left is a pile whatever lies in it, taken underfoot before the fight and ahead of a nearer one", function()
        local seen  = { { oid = 5, x = 3, y = 3, names = { "철갑옷" } }, { oid = 6, x = 4, y = 3, names = { "철갑옷" } } }
        local found = loot.piles(seen, {}, free, {}, { x = 3, y = 3 })
        bench.equal(#found, 1, "piles")
        bench.equal(found[1].own, true, "own")
        local crew, lead = trio()
        local fallen     = pile(2, 10, 10)
        fallen.own       = true
        lead.piles       = { fallen }
        bench.mob(crew, 7, 11, 10)
        bench.ready(crew)
        local _, _, pick = legs.run(crew, lead, crew.orders.lead)
        bench.equal(pick == fallen, true, "picked beside a mob")
        local calm, head = trio()
        local far        = pile(3, 14, 10)
        far.own          = true
        head.piles       = { pile(1, 11, 10), far }
        bench.ready(calm)
        bench.equal(calm.orders.lead.pile.oid, 3, "own first")
    end },
    { "a piece my death took off goes back on with no mob beside me or in a gap of the hands, a cast first", function()
        local crew, lead = trio()
        lead.wear        = "철갑옷"
        bench.ready(crew)
        local action = hands.run(crew, lead, crew.orders.lead)
        bench.equal(action.kind, "wear", "worn with no mob")
        bench.equal(action.item, "철갑옷", "piece")
        bench.mob(crew, 7, 11, 10)
        bench.ready(crew)
        local beside = hands.run(crew, lead, crew.orders.lead)
        bench.equal(beside ~= nil and beside.kind ~= "wear", true, "strikes the mob beside it")
        local errand = require("crew.errand")
        local stats  = { ["철갑옷"] = { defense = 5, hp = 0 }, ["비단옷"] = { defense = 2, hp = 9 } }
        local slots  = { { type = "ARMOR", names = {} }, { type = "WEAPON", names = { "목도" } } }
        local bag    = { { name = "비단옷", type = "ARMOR" }, { name = "철갑옷", type = "ARMOR" }, { name = "철도", type = "WEAPON" } }
        local function known(name)
            return stats[name]
        end
        bench.equal(errand.lost(slots, bag, {}, { level = 50 }, known), "철갑옷", "most defense into the open slot")
        bench.equal(errand.lost(slots, bag, { ["철갑옷"] = 50 }, { level = 50 }, known), "비단옷", "a refused piece is left")
        bench.equal(errand.lost({ { type = "ARMOR", names = { "철갑옷" } } }, bag, {}, { level = 50 }, known), nil, "nothing open")
        bench.equal(errand.lost({ { type = "ARMOR", names = { "비단옷" } } }, bag, {}, { level = 50 }, known), "철갑옷", "a bare look that reads as a lesser piece does not shut the slot")
        stats["철도"] = { type = "WEAPON", damage = 9, needs = { str = 20 } }
        bench.equal(errand.lost({ { type = "ARMOR", names = { "철갑옷" } }, { type = "WEAPON", names = {} } }, bag, {}, { level = 50, str = 10 }, known), nil,
            "a blade too heavy is not tried")
        bench.equal(errand.lost({ { type = "ARMOR", names = { "철갑옷" } }, { type = "WEAPON", names = {} } }, bag, {}, { level = 50, str = 20 }, known), "철도",
            "it is held once strong enough")
    end },
    { "a pile a crewmate or a mob stands on is not taken", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 10, 13) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "covered")
    end },
    { "steps to a pile are counted along the way to it, so a member walking there keeps it though the way bends away", function()
        local crew, lead, mend = trio()
        local walls            = {}
        for x = 4, 16 do
            walls[#walls + 1] = { x, 11 }
        end
        crew.field     = bench.open(21, 21, walls)
        mend.x, mend.y = 10, 10
        lead.x, lead.y = 10, 16
        lead.piles     = { pile(1, 10, 12) }
        mend.piles     = { pile(1, 10, 12) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "four steps for the striker")
        bench.mob(crew, 9, 10, 19)
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile, nil, "with a mob hunted a pile sixteen steps from the striker across the wall is left")
        crew.mobs[9] = nil
        lead.y = 15
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "kept on the way")
        mend.x, lead.x, lead.y = 9, 17, 15
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "a step that adds to the straight line but not to the way keeps it")
    end },
    { "a pile out of sight is remembered until its tile is seen empty or the ground's time is up", function()
        local memory = {}
        local first  = pile(1, 10, 20)
        first.since  = 0
        local list   = loot.remember(memory, { first }, 10, 14, 0)
        bench.equal(#list, 1, "seen")
        list = loot.remember(memory, {}, 10, 10, 1000)
        bench.equal(#list, 1, "kept while its tile is off screen")
        list = loot.remember(memory, {}, 10, 18, 2000)
        bench.equal(#list, 0, "dropped once its tile is in sight and empty")
        loot.remember(memory, { pile(2, 10, 30) }, 10, 24, 0)
        bench.equal(#loot.remember(memory, {}, 10, 10, 180000), 0, "dropped when the ground's time is up")
    end },
    { "a member's corpse is its own to fetch: nobody else claims the pile on it", function()
        local crew, lead, mend = trio()
        local body             = pile(1, 10, 12)
        body.own               = true
        lead.piles             = { body }
        lead.corpse            = { x = 10, y = 12 }
        mend.piles             = { pile(1, 10, 12) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "the owner")
        bench.equal(crew.orders.mend.pile, nil, "the healer leaves it though it stands nearer")
    end },
    { "a corpse not yet fetched holds the march and the leaving to service", function()
        local crew = bench.crew(21, 21, nil, { { 0, 10, false, 7 }, { 20, 10 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 12, 10)
        crew.onward = { map = 7 }
        crew.route  = function(map)
            return map
        end
        bench.ready(crew)
        bench.equal(crew.advance, true, "marches with nothing left")
        lead.corpse = { x = 3, y = 10 }
        bench.ready(crew)
        bench.equal(crew.advance, false, "held for the corpse")
        crew.last = true
        bench.ready(crew)
        bench.equal(crew.leaving, nil, "no service before the corpse")
    end },
    { "on the march a pile is fetched only when it is worth the steps it adds to the way out", function()
        local function marching(x)
            local crew = bench.crew(21, 21, nil, { { 0, 10, false, 7 }, { 20, 10 } })
            local lead = bench.join(crew, "lead", "warrior4", 10, 10)
            bench.join(crew, "mend", "poet4", 12, 10)
            crew.onward = { map = 7 }
            crew.route  = function(map)
                return map
            end
            earning(crew)
            lead.piles = { pile(1, x, 10) }
            bench.ready(crew)
            bench.equal(crew.advance, true, "marching")
            return crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil
        end
        bench.equal(marching(5), 1, "on the way out")
        bench.equal(marching(19), nil, "far behind the way out")
    end },
    { "a pile is worth more the longer it lies, up to the time the ground keeps it", function()
        local crew = bench.crew()
        local fresh = pile(1, 0, 0, 100)
        bench.equal(loot.value(crew, fresh), 100, "fresh")
        fresh.since = crew.now - 90000
        bench.equal(loot.value(crew, fresh), 200, "half its time gone")
        fresh.since = crew.now - 200000
        bench.equal(loot.value(crew, fresh) > 200, true, "past its time")
    end },
    { "a crewmate standing in the way of a pile gives way and the striker walks straight on", function()
        local crew, lead, mend = trio()
        mend.x, mend.y         = 10, 11
        mend.roomy             = false
        lead.piles             = { pile(1, 10, 14) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 1, "wanted")
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "the striker holds")
        local aside = legs.run(crew, mend, crew.orders.mend)
        bench.equal(aside == 2 or aside == 4, true, "the crewmate steps aside")
        mend.x = mend.x + field.DX[aside]
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), 3, "the striker walks on")
    end },
    { "a full stack calls for a sale only when the sale would take some of it", function()
        local lying  = { { names = { "도토리" } } }
        local hauled = {}
        local function full()
            return 0
        end
        local function held()
            return 200
        end
        bench.equal(loot.stuffed(lying, {}, full, held, hauled, function()
            return 0
        end), "도토리", "the sale takes it")
        bench.equal(loot.stuffed(lying, {}, full, held, hauled, function()
            return 200
        end), nil, "the sale keeps all of it")
        bench.equal(hauled["도토리"], 200, "not asked again at this count")
        bench.equal(loot.stuffed(lying, {}, full, held, hauled, function()
            return 0
        end), nil, "until some is used")
    end },
    { "a full stack's sale is worth the stack and every piece of it lying where it cannot be picked up", function()
        local lying = { { names = { "도토리" } }, { names = { "도토리" } }, { names = { "사슴고기" } } }
        local name, held, lost = loot.stuffed(lying, {}, function(item)
            return item == "도토리" and 0 or 5
        end, function()
            return 200
        end, {}, function()
            return 0
        end)
        bench.equal(name, "도토리", "the full stack")
        bench.equal(held, 200, "all of it held")
        bench.equal(lost, 2 * require("crew.data.market").buyers["도토리"].price, "the two left lying")
    end },
    { "a pile no walk reaches is given up", function()
        local crew, lead, mend = trio()
        mend.roomy             = false
        local walls            = {}
        for _, at in ipairs({ { 15, 14 }, { 16, 14 }, { 17, 14 }, { 15, 15 }, { 17, 15 }, { 15, 16 }, { 16, 16 }, { 17, 16 } }) do
            walls[#walls + 1] = at
        end
        crew.field = bench.open(21, 21, walls)
        lead.piles = { pile(1, 16, 15) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "never wanted")
    end },
}
