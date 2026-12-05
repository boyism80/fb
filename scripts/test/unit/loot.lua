local bench = require("test.bench")
local hands = require("crew.hands")
local legs  = require("crew.legs")
local loot  = require("crew.loot")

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

local function free()
    return 5
end

return {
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
    { "with no mob in sight the nearest pile is walked to and picked once the hands are free", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 14, 10), pile(2, 12, 10) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 2, "nearest")
        bench.equal(crew.orders.lead.modes[1], "gather", "mode")
        bench.equal(legs.run(crew, lead, crew.orders.lead), 2, "toward the pile")
        lead.x = 12
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "stands on it")
        bench.equal(hands.run(crew, lead, crew.orders.lead).kind, "pick", "picks")
    end },
    { "with a mob in sight no pile is walked to, and one underfoot waits for free hands", function()
        local crew, lead = trio()
        lead.piles       = { pile(1, 12, 10), pile(2, 10, 10) }
        bench.mob(crew, 7, 11, 10)
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 2, "only the one underfoot")
        bench.equal(crew.orders.lead.modes[1] ~= "gather", true, "legs keep fighting")
        bench.equal(hands.run(crew, lead, crew.orders.lead).kind ~= "pick", true, "hands keep fighting")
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
        bench.equal(hands.run(crew, lead, crew.orders.lead).kind, "pick", "picked beside a mob")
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
    { "a pile is left for a while to a crewmate that has taken less, longer the farther it stands", function()
        local crew, lead, mend = trio()
        lead.piles             = { pile(1, 12, 10) }
        lead.looted            = 2
        mend.looted            = 0
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "yielded")
        bench.equal(crew.orders.lead.modes[1], "gather", "waits")
        local _, wake = legs.run(crew, lead, crew.orders.lead)
        bench.equal(wake, crew.now + (5 * crew.pace + crew.swing) * 3, "until its patience ends")
        crew.now = wake
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 1, "taken after the wait")
        mend.roomy, lead.spotted = false, nil
        crew.now                 = 100000
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 1, "a full bag is not waited for")
    end },
    { "a pile out of a crewmate's sight is not left to it", function()
        local crew, lead, mend = trio()
        mend.x, mend.y         = 10, 20
        lead.piles             = { pile(1, 12, 10) }
        lead.looted            = 2
        mend.looted            = 0
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 1, "taken at once")
    end },
    { "a crewmate standing in the way of a pile is walked around", function()
        local crew, lead, mend = trio()
        mend.x, mend.y         = 10, 11
        lead.piles             = { pile(1, 10, 14) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile.oid, 1, "wanted")
        local step = legs.run(crew, lead, crew.orders.lead)
        bench.equal(step == 2 or step == 4, true, "steps aside")
    end },
    { "a pile on a tile nobody can walk onto is given up", function()
        local crew, lead = trio()
        crew.field = bench.open(21, 21, nil, { { 10, 12 } })
        lead.piles = { pile(1, 10, 12) }
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile ~= nil, true, "wanted")
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "no way")
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "given up")
    end },
    { "a pile no walk reaches is given up", function()
        local crew, lead = trio()
        local walls      = {}
        for _, at in ipairs({ { 15, 14 }, { 16, 14 }, { 17, 14 }, { 15, 15 }, { 17, 15 }, { 15, 16 }, { 16, 16 }, { 17, 16 } }) do
            walls[#walls + 1] = at
        end
        crew.field = bench.open(21, 21, walls)
        lead.piles = { pile(1, 16, 15) }
        bench.ready(crew)
        bench.equal(legs.run(crew, lead, crew.orders.lead), nil, "no way")
        bench.ready(crew)
        bench.equal(crew.orders.lead.pile, nil, "given up")
    end },
}
