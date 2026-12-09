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
    { "my corpse is the nearest tile to the recorded one where what I carried lies", function()
        local death = { map = 1, x = 8, y = 19, left = 100, items = { ["홍주"] = 3 } }
        local found = loot.corpse(death, { { oid = 1, x = 8, y = 18, names = { "홍주" } } })
        bench.equal(found.x .. "," .. found.y, "8,18", "moved to the drop")
        bench.equal(death.y, 19, "the record is kept")
        found = loot.corpse(death, { { oid = 1, x = 8, y = 15, names = { "홍주" } }, { oid = 2, x = 8, y = 17, names = { "홍주" } }, { oid = 3, x = 8, y = 19, names = { "동동주" } } })
        bench.equal(found.x .. "," .. found.y, "8,17", "the nearest of mine")
        found = loot.corpse(death, { { oid = 1, x = 8, y = 18, names = { "동동주" } } })
        bench.equal(found.x .. "," .. found.y, "8,19", "nothing of mine in sight")
        found = loot.corpse(death, { { oid = 1, x = 8, y = 18, names = { "홍주" } }, { oid = 2, x = 8, y = 19, names = { "홍주" } } })
        bench.equal(found.x .. "," .. found.y, "8,19", "the recorded tile first")
        bench.equal(loot.corpse(nil, {}), nil, "no death")
    end },
    { "a pile is worth taking when something in it sells or is kept and the bag has room for all of it", function()
        bench.equal(loot.worth({ "호박" }, {}, free), true, "sells")
        bench.equal(loot.worth({ "없는물건" }, {}, free), false, "unknown")
        bench.equal(loot.worth({ "없는물건" }, { ["없는물건"] = 1 }, free), true, "kept")
        bench.equal(loot.worth({ "호박" }, {}, function()
            return 0
        end), false, "no room")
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
        lead.piles    = { pile(1, 12, 10), pile(3, 10, 12) }
        lead.fetching = nil
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "none")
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
        crew.mobs[7].x = 9
        tactics.orders(crew)
        bench.equal(crew.orders.lead.modes[1] ~= "gather", true, "a hunted mob that reaches the walker first ends the walk")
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
    { "a hunted mob beside the walker turns the legs to the fight for that beat and the walk goes on after", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 14, 10) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.modes[1], "gather", "set out")
        bench.mob(crew, 7, 10, 9)
        bench.ready(crew)
        bench.equal(crew.orders.lead.modes[1] ~= "gather", true, "fights the mob beside it")
        bench.equal(lead.task ~= nil and lead.task.oid or nil, 1, "the walk is kept")
        crew.mobs[7] = nil
        bench.ready(crew)
        bench.equal(crew.orders.lead.modes[1], "gather", "walks on")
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
    { "a healer that holds its place walks to a pile that holds as well when its price beats the time the walk costs the hunt", function()
        local crew, _, mend = trio()
        mend.y              = 12
        bench.mob(crew, 7, 18, 3, { damage = 1 })
        mend.piles = { pile(1, 11, 12, 200) }
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "no drop seen yet")
        earning(crew)
        bench.ready(crew)
        bench.equal(crew.toll, 0.2, "money and exp per ms")
        bench.equal(crew.orders.mend.pile ~= nil and crew.orders.mend.pile.oid or nil, 1, "ordered")
        bench.equal(legs.run(crew, mend, crew.orders.mend), 2, "a step for 200")
        mend.piles = { pile(3, 11, 12, 40) }
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "not for 40")
        mend.piles = { pile(4, 14, 12, 200) }
        bench.ready(crew)
        bench.equal(legs.run(crew, mend, crew.orders.mend), nil, "not four steps for 200")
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
    { "no detour is ordered onto a tile a mob could hit by the time the member gets there", function()
        local crew, _, mend = trio()
        mend.y              = 12
        bench.mob(crew, 7, 15, 9, { damage = 1 })
        bench.mob(crew, 8, 14, 14, { damage = 1 })
        bench.mob(crew, 9, 5, 12, { damage = 1 })
        earning(crew)
        mend.piles = { pile(1, 12, 12, 200) }
        bench.ready(crew)
        bench.equal(crew.orders.mend.pile, nil, "not into reach")
    end },
    { "with a hunted mob in sight a member that cannot stand one blow does not set out for a pile", function()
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
        bench.equal(crew.orders.lead.pile, nil, "one blow would fell it")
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
        bench.equal(errand.lost(slots, bag, {}, 50, known), "철갑옷", "most defense into the open slot")
        bench.equal(errand.lost(slots, bag, { ["철갑옷"] = 50 }, 50, known), "비단옷", "a refused piece is left")
        bench.equal(errand.lost({ { type = "ARMOR", names = { "철갑옷" } } }, bag, {}, 50, known), nil, "nothing open")
        bench.equal(errand.lost({ { type = "ARMOR", names = { "비단옷" } } }, bag, {}, 50, known), "철갑옷", "a bare look that reads as a lesser piece does not shut the slot")
    end },
    { "a pile a crewmate or a mob stands on is not taken", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 10, 13) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "covered")
    end },
    { "each pile goes to the member with the fewest extra steps, a tie to the one that has taken less", function()
        local crew, lead, mend = trio()
        lead.piles             = { pile(1, 10, 12) }
        mend.piles             = { pile(1, 10, 12) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "nearer to the healer")
        bench.equal(crew.orders.mend.pile ~= nil and crew.orders.mend.pile.oid or nil, 1, "the healer's")
        mend.y      = 12
        lead.piles  = { pile(2, 12, 11) }
        mend.piles  = { pile(2, 12, 11) }
        lead.looted = 2
        mend.looted = 0
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "a tie goes to the one that has taken less")
        bench.equal(crew.orders.mend.pile ~= nil and crew.orders.mend.pile.oid or nil, 2, "taken at once")
        mend.roomy = false
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 2, "not to a full bag")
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
        bench.equal(crew.orders.mend.pile, nil, "two tiles away across the wall is sixteen steps")
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "four steps for the striker")
        lead.y = 15
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "kept on the way")
        mend.x, lead.x, lead.y = 9, 17, 15
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "a step that adds to the straight line but not to the way keeps it")
        bench.equal(crew.orders.mend.pile, nil, "and the other does not take it back")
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
    { "a pile once given stays with its holder while the others move, whatever the striker's sight shows", function()
        local crew, lead, mend = trio()
        lead.x, lead.y         = 9, 22
        mend.x, mend.y         = 12, 30
        crew.field             = bench.open(21, 40)
        lead.piles             = { pile(1, 9, 30) }
        mend.piles             = { pile(1, 9, 30) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "the striker takes what the healer may not walk to")
        for _, y in ipairs({ 23, 22, 23, 24 }) do
            lead.y = y
            bench.ready(crew)
            bench.equal(crew.orders.lead.pile ~= nil and crew.orders.lead.pile.oid or nil, 1, "kept at " .. y)
            bench.equal(crew.orders.mend.pile, nil, "not handed over at " .. y)
        end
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
