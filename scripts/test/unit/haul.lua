local bench = require("test.bench")
local haul  = require("crew.haul")

return {
    { "one member decides for the crew", function()
        bench.equal(haul.decider({ "나", "가", "다" }), "가", "the first by name")
        bench.equal(haul.decider({}), nil, "nobody")
    end },
    { "a segment is the gate, the hunting floors in a row and the map after them", function()
        local floors = { [5] = true, [6] = true, [9] = true }
        local part   = haul.segment(1, { { dest = 2 }, { dest = 5 }, { dest = 6 }, { dest = 7 }, { dest = 9 }, { dest = 10 } }, floors)
        bench.equal(part.gate, 2, "gate")
        bench.equal(#part.floors, 2, "floors")
        bench.equal(part.floors[2], 6, "the second floor")
        bench.equal(part.stop, 7, "the first map past them")
        bench.equal(haul.segment(1, { { dest = 2 }, { dest = 3 } }, floors), nil, "no floor on the way")
        bench.equal(haul.segment(5, { { dest = 7 } }, floors), nil, "already on a floor")
        bench.equal(haul.segment(1, { { dest = 5 } }, floors), nil, "nothing past the floor")
        local none, run = haul.segment(1, { { dest = 2 }, { dest = 5, world = true }, { dest = 7 } }, floors)
        bench.equal(none, nil, "a floor reached over the world map has no door to gather at")
        bench.equal(run[1], 5, "the floors to leave out of the next try")
    end },
    { "the crew goes when a cramped member has wares, to every member's shops", function()
        local wares = { { maps = { 30, 20 }, cramped = false }, { maps = {}, cramped = true }, {} }
        bench.equal(haul.wanted(wares), false, "the cramped one has nothing to sell there")
        wares[2].maps = { 20, 40 }
        bench.equal(haul.wanted(wares), true, "cramped with wares")
        bench.equal(haul.stocked(wares), false, "nobody has said its town errands are over")
        wares[1].stocked, wares[2].stocked = true, true
        bench.equal(haul.stocked(wares), false, "a member that has not posted holds the crew")
        wares[3].stocked = true
        bench.equal(haul.stocked(wares), true, "every member is done in town")
        local stops = haul.stops(wares, 40)
        bench.equal(#stops, 2, "each shop once, less where I stand")
        bench.equal(stops[1], 20, "in order")
    end },
    { "a floor that hits harder than the ground is not crossed", function()
        local ranks = { [5] = 100, [6] = 300 }
        local function rank(map)
            return ranks[map]
        end
        bench.equal(haul.safe({ 5 }, rank, 200), true, "weaker")
        bench.equal(haul.safe({ 5, 6 }, rank, 200), false, "one is stronger")
        bench.equal(haul.safe({ 7 }, rank, 200), false, "unknown")
    end },
    { "the decider waits at the stop while a member is still on the way", function()
        local part = { gate = 2, floors = { 5, 6 }, stop = 7 }
        bench.equal(haul.place(part, 6), "floor", "floor")
        bench.equal(haul.place(part, 1), "off", "off")
        bench.equal(haul.behind(part, { 7, 5 }), true, "one on a floor")
        bench.equal(haul.behind(part, { 7, 1 }), false, "one that dropped out does not hold the rest")
    end },
    { "what a lap took is counted between servicings", function()
        local take = haul.took(nil, 10, 4)
        bench.equal(take.count, 4, "first")
        take = haul.took(take, 20, 9)
        bench.equal(take.count, 5, "next")
        take = haul.took(take, 25, 9)
        bench.equal(take.count, 5, "the same servicing under a newer stamp")
    end },
}
