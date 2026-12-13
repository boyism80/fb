local bench  = require("test.bench")
local errand = require("crew.errand")

local function none()
    return 0
end

return {
    { "a caster without the return spell is sent for scrolls first and the drink after", function()
        local found = errand.orders({}, 1000, none, 100000, 20)
        bench.equal(#found, 2, "orders")
        bench.equal(found[1].name, "노란비서", "first")
        bench.equal(found[1].count, 200, "scrolls")
        bench.equal(found[2].name, "홍주", "second")
        bench.equal(found[2].count, 1, "drinks")
    end },
    { "a bottle is ordered for each mate that lost its own, sized by that mate's need", function()
        local found = errand.orders({ ["귀환"] = true }, 1000, function(name)
            return name == "홍주" and 40 or 0
        end, 100000, 20, { 30, 1200 })
        bench.equal(#found, 2, "orders")
        bench.equal(found[1].name, "동동주", "a charge holder's")
        bench.equal(found[1].count, 1, "one bottle")
        bench.equal(found[2].name, "홍주", "a striker's")
        bench.equal(#errand.orders({ ["귀환"] = true }, 1000, none, 5, 20, { 1200 }), 0, "nothing paid for")
    end },
    { "a dearer drink is bought only when the purse could fill the bag with it, else the cheapest", function()
        bench.equal(errand.drink(1000, 3000 * 20, none, 20), "홍주", "the bag full of the dearest is paid for")
        bench.equal(errand.drink(1000, 3000 * 20 - 1, none, 20), "오십세주", "the cheapest of the next sip it could fill the bag with")
        bench.equal(errand.drink(1000, 500 * 20 - 1, none, 20), "동동주", "money worth saving")
        bench.equal(errand.drink(1000, 9, none, 20), nil, "nothing paid for")
        bench.equal(errand.drink(30, 10 ^ 9, none, 20), "동동주", "a sip above the mana is wasted, the cheapest wins")
        bench.equal(errand.drink(0, 10 ^ 9, none, 20), nil, "no mana")
        bench.equal(errand.drink(1000, 10 ^ 9, function(name)
            return name == "동동주" and 1 or 0
        end, 20), nil, "one drink is carried at a time")
    end },
    { "the mana a drink gives is the best carried one, else the one the purse buys", function()
        bench.equal(errand.sip(1000, 0, function(name)
            return (name == "홍주" or name == "동동주") and 1 or 0
        end, 20), 300, "the best carried")
        bench.equal(errand.sip(1000, 3000 * 20, none, 20), 300, "the dearest the purse fills the bag with")
        bench.equal(errand.sip(1000, 500 * 20 - 1, none, 20), 30, "the cheapest")
        bench.equal(errand.sip(1000, 9, none, 20), 0, "none")
    end },
    { "whoever knows the return spell buys no scroll and whoever has no mana no drink", function()
        bench.equal(#errand.orders({ ["귀환"] = true }, 0, none, 100000, 20), 0, "orders")
    end },
    { "what is already carried and what the purse cannot pay for are not ordered", function()
        local found = errand.orders({}, 1000, function(name)
            return name == "동동주" and 1 or 150
        end, 20, 20)
        bench.equal(#found, 1, "orders")
        bench.equal(found[1].count, 20, "scrolls the purse pays for")
        bench.equal(#errand.orders({ ["귀환"] = true }, 1000, none, 9, 20), 0, "no money for a drink")
    end },
    { "a crew member with something to buy services before it walks to the ground", function()
        local trip = require("crew.trip")
        bench.equal(trip.unsupplied(nil, false, false, true, 0, 1), true, "grouped, off the floors, a shop sells it")
        bench.equal(trip.unsupplied({ at = 1 }, false, false, true, 0, 1), false, "already servicing")
        bench.equal(trip.unsupplied(nil, true, false, true, 0, 1), false, "on a hunting floor")
        bench.equal(trip.unsupplied(nil, false, true, true, 0, 1), false, "a ghost")
        bench.equal(trip.unsupplied(nil, false, false, false, 0, 1), false, "alone")
        bench.equal(trip.unsupplied(nil, false, false, true, 2, 1), false, "a mob in sight")
        bench.equal(trip.unsupplied(nil, false, false, true, 0, 0), false, "nothing to buy or no shop")
    end },
    { "short is a drink once carried that is gone and can be paid for", function()
        bench.equal(errand.short({ ["동동주"] = true }, {}, 10), true, "short")
        bench.equal(errand.short({ ["동동주"] = true }, { ["동동주"] = 1 }, 10), false, "still carried")
        bench.equal(errand.short({ ["동동주"] = true }, {}, 9), false, "cannot pay")
        bench.equal(errand.short({}, {}, 100), false, "never carried")
        bench.equal(errand.short({ ["동동주"] = true }, { ["홍주"] = 1 }, 10), false, "another drink is carried")
    end },
    { "goods are what a buyer takes, dearest first, less what lessons still need", function()
        local function none()
            return nil
        end
        local keep  = errand.keep({ { names = { "무장" }, level = 10, materials = { ["가죽도포"] = 60 } } }, {}, 10, nil)
        local found = errand.goods({ { name = "가죽도포", count = 80 }, { name = "호박", count = 30 }, { name = "동동주", count = 1 }, { name = "노란비서", count = 5 } },
            keep, none, {})
        bench.equal(#found, 2, "goods")
        bench.equal(found[1].name, "호박", "dearest")
        bench.equal(found[2].value, 26000, "robes past the lesson's sixty")
        keep = errand.keep({ { names = { "무장" }, level = 10, materials = { ["가죽도포"] = 60 } } }, { ["무장"] = true }, 10, nil)
        bench.equal(errand.goods({ { name = "가죽도포", count = 80 } }, keep, none, {})[1].value, 104000, "lesson already known")
        keep = errand.keep({ { names = { "무장" }, level = 10, materials = { ["가죽도포"] = 60 } } }, {}, 9, nil)
        bench.equal(errand.goods({ { name = "가죽도포", count = 80 } }, keep, none, {})[1].value, 104000, "lesson above my level")
        local meat = errand.goods({ { name = "산돼지고기", count = 54 }, { name = "동동주", count = 3 } }, {}, none, {})
        bench.equal(#meat, 1, "food that only mends health is sold, the drink stays")
        bench.equal(meat[1].value, 10800, "all the meat")
    end },
    { "gear better than what is worn is not sold", function()
        local stats = { ["가죽남자갑옷"] = { type = "ARMOR", defense = 5 }, ["누더기"] = { type = "ARMOR", defense = 1 }, ["비단옷"] = { type = "ARMOR", defense = 9 } }
        local function model(name)
            return stats[name]
        end
        local worn = errand.worn({ { type = "ARMOR", names = { "누더기" } } }, model)
        bench.equal(worn.ARMOR, 1, "worn")
        bench.equal(#errand.goods({ { name = "가죽남자갑옷", count = 1 } }, {}, model, worn), 0, "an upgrade stays")
        worn = errand.worn({ { type = "ARMOR", names = { "비단옷" } } }, model)
        bench.equal(#errand.goods({ { name = "가죽남자갑옷", count = 1 } }, {}, model, worn), 1, "worse than worn is sold")
    end },
    { "a walk is for a sale only while no purchase needs it", function()
        local batch = errand.plan({ { name = "호박", npcs = { "옥이" } }, { name = "고기", npcs = { "주모" } } }, { { name = "동동주", count = 1, npcs = { "주모" } } })
        bench.equal(#batch, 5, "orders")
        bench.equal(batch[1].sale, true, "the buyer alone")
        bench.equal(batch[3].sale, false, "the shop that also sells")
        bench.equal(batch[5].needs[1], 3, "one walk for both")
    end },
}
