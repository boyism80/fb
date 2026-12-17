local bench  = require("test.bench")
local errand = require("crew.errand")

local function none()
    return 0
end

return {
    { "a means of escape is a return scroll, or with the return spell enough drink or mana for it", function()
        local function holds(stock)
            return function(name)
                return stock[name] or 0
            end
        end
        bench.equal(errand.means({}, holds({ ["노란비서"] = 1 }), 0), true, "a scroll")
        bench.equal(errand.means({}, holds({ ["동동주"] = 200 }), 1000), false, "no spell, no scroll")
        bench.equal(errand.means({ ["귀환"] = true }, holds({ ["동동주"] = 1 }), 0), true, "one sip")
        bench.equal(errand.means({ ["귀환"] = true }, none, 30), true, "the mana")
        bench.equal(errand.means({ ["귀환"] = true }, none, 29), false, "nothing")
        bench.equal(errand.guard({}) > 0, true, "a scroll has a price")
        bench.equal(errand.guard({ ["귀환"] = true }) > 0, true, "a drink has a price")
        bench.equal(errand.fuel(100, function() return 0 end) > 0, true, "with no drink the cheapest one is held back")
        bench.equal(errand.fuel(100, function(name) return name == "동동주" and 1 or 0 end), 0, "a drink held needs nothing")
        bench.equal(errand.fuel(0, function() return 0 end), 0, "no mana, no drink")
    end },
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
        local keep  = errand.keep({ { name = "무장", level = 10, materials = { ["가죽도포"] = 60 } } }, {}, 10, nil)
        local found = errand.goods({ { name = "가죽도포", count = 80 }, { name = "호박", count = 30 }, { name = "동동주", count = 1 }, { name = "노란비서", count = 5 } },
            keep, none, {})
        bench.equal(#found, 2, "goods")
        bench.equal(found[1].name, "호박", "dearest")
        bench.equal(found[2].value, 13000, "robes past the lesson's sixty")
        bench.equal(found[2].count, 20, "only the robes past the sixty are sold")
        bench.equal(found[1].count, nil, "a good not held back is sold whole")
        local said = nil
        for _, order in ipairs(errand.plan(found, {})) do
            said = order.item == "가죽도포" and order.text or said
        end
        bench.equal(said, "가죽도포 20개 판다", "the sale names the count")
        keep = errand.keep({ { name = "무장", level = 10, materials = { ["가죽도포"] = 60 } } }, { ["무장"] = true }, 10, nil)
        bench.equal(errand.goods({ { name = "가죽도포", count = 80 } }, keep, none, {})[1].value, 52000, "lesson already known")
        keep = errand.keep({ { name = "무장", level = 10, materials = { ["가죽도포"] = 60 } } }, {}, 9, nil)
        bench.equal(errand.goods({ { name = "가죽도포", count = 80 } }, keep, none, {})[1].value, 13000, "the next lesson above my level")
        keep = errand.keep({ { name = "귀환", level = 13, materials = {} }, { name = "무장", level = 20, materials = { ["가죽도포"] = 60 } } }, {}, 9, nil)
        bench.equal(errand.goods({ { name = "가죽도포", count = 80 } }, keep, none, {})[1].value, 13000, "a lesson further ahead is kept for too")
        local meat = errand.goods({ { name = "산돼지고기", count = 54 }, { name = "동동주", count = 3 } }, {}, none, {})
        bench.equal(#meat, 1, "food that only mends health is sold, the drink stays")
        bench.equal(meat[1].value, 5400, "all the meat")
    end },
    { "food is kept only for the health a lap takes, the cheapest to part with first", function()
        local bag = { { name = "도토리", count = 200 }, { name = "토끼고기", count = 30 }, { name = "동동주", count = 1 } }
        local all = errand.larder(bag, nil, nil)
        bench.equal(all["도토리"], 200, "no toll known keeps all")
        local some = errand.larder(bag, nil, 480)
        bench.equal(some["토끼고기"], 10, "rabbit meat for the toll")
        bench.equal(some["도토리"], 0, "acorns are sold")
        bench.equal(some["동동주"], nil, "a drink is no food")
        bench.equal(errand.larder(bag, nil, 0)["토끼고기"], 0, "nothing to mend")
    end },
    { "food the shop replaces for less than it sells for is sold whatever the toll", function()
        local bag  = { { name = "도토리", count = 200 }, { name = "녹용", count = 12 } }
        local kept = errand.larder(bag, "녹용", 44575)
        bench.equal(kept["도토리"], nil, "acorns are sold")
        bench.equal(kept["녹용"], 12, "the fare itself is kept")
        bench.equal(errand.takings(bag), 1120, "what the food sells for")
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
    { "money left at the bank is drawn before anything is bought and what is beyond the next kit is left there after", function()
        local wanted = { { name = "동동주", count = 1, npcs = { "주모" } } }
        local batch  = errand.plan({}, wanted, { npcs = { "연실네" }, draw = 300, keep = 500 })
        bench.equal(#batch, 6, "orders")
        bench.equal(batch[1].task, "BANK", "the bank first")
        bench.equal(batch[2].kind .. ":" .. tostring(batch[2].draw), "bank:300", "drawn")
        bench.equal(batch[4].kind, "say", "then bought")
        bench.equal(batch[6].kind .. ":" .. tostring(batch[6].keep), "bank:500", "kept back to the kit")
        bench.equal(batch[6].needs[1], 5, "its own walk")
        batch = errand.plan({}, wanted, { npcs = { "연실네" }, draw = 0, keep = nil })
        bench.equal(#batch, 2, "nothing to draw or leave")
    end },
    { "a walk is for a sale only while no purchase needs it", function()
        local batch = errand.plan({ { name = "호박", npcs = { "옥이" } }, { name = "고기", npcs = { "주모" } } }, { { name = "동동주", count = 1, npcs = { "주모" } } })
        bench.equal(#batch, 5, "orders")
        bench.equal(batch[1].sale, true, "the buyer alone")
        bench.equal(batch[3].sale, false, "the shop that also sells")
        bench.equal(batch[5].needs[1], 3, "one walk for both")
    end },
    { "one scroll comes before the drink and the rest of the scrolls only from what the drink and the food leave, bought in one order", function()
        local function none()
            return 0
        end
        local found = errand.orders({}, 1000, none, 140, 20)
        bench.equal(found[1].name, "노란비서", "scrolls first")
        bench.equal(found[2] ~= nil and found[2].count > 0, true, "a drink is bought")
        bench.equal(found[1].count + found[2].count * found[2].price, 140, "the purse is spent")
        local alone = errand.orders({ ["귀환"] = true }, 1000, none, 139, 20)
        bench.equal(found[2].name, alone[1].name, "the drink one scroll less would buy")
        bench.equal(found[2].count, alone[1].count, "as many of it")
        local count = 0
        for _, order in ipairs(found) do
            count = count + (order.name == "노란비서" and 1 or 0)
        end
        bench.equal(count, 1, "one order of scrolls")
        found = errand.orders({}, 1000, none, 1, 20)
        bench.equal(found[1].name, "노란비서", "the last coin goes to a scroll")
        bench.equal(found[1].count, 1, "one")
    end },
    { "food is bought where its price and the walk there together cost least for the hp needed", function()
        local function all()
            return true
        end
        local near = errand.fare(300, 100000, all)
        local shop = require("crew.data.market").shops[near]
        local function fee(npcs)
            return npcs == shop.npcs and 1000000 or 0
        end
        local other = errand.fare(300, 100000, all, 600, fee)
        bench.equal(other ~= nil and other ~= near, true, "the cheapest per hp is passed over when its shop is far")
        bench.equal(errand.fare(300, 100000, all, 600, function()
            return 0
        end) ~= nil, true, "a food is still chosen with no walk to pay")
    end },
    { "everything done at one shop is done in one visit", function()
        local batch = errand.plan({ { name = "쥐고기", npcs = { "옥이" } } },
            { { name = "노란비서", count = 1, npcs = { "주모" } }, { name = "도토리", count = 10, npcs = { "옥이" } } })
        local told  = {}
        for _, order in ipairs(batch) do
            told[#told + 1] = order.kind == "walk" and order.npcs[1] or order.item
        end
        bench.equal(table.concat(told, ","), "옥이,쥐고기,도토리,주모,노란비서", "the acorn is bought before leaving the butcher")
        bench.equal(batch[3].needs[1], 1, "at the butcher")
        bench.equal(batch[5].needs[1], 4, "at the inn")
    end },
    { "worn gear is mended for what it costs and only when it cannot last another lap", function()
        local stats = function(name)
            return ({ ["사두목도"] = { repair = 0.01, durability = 6000 }, ["초심자의남자갑주"] = { repair = 0, durability = 1000 } })[name]
        end
        local cost, due = errand.mends({ ["사두목도"] = 70, ["초심자의남자갑주"] = 10 }, {}, stats)
        bench.equal(math.floor(cost + 0.5), 18, "only the mendable blade is paid for its lost 30 percent")
        bench.equal(due, false, "70 percent left outlasts the 30 percent worn last lap")
        cost, due = errand.mends({ ["사두목도"] = 30 }, { ["사두목도"] = 70 }, stats)
        bench.equal(due, true, "30 percent left does not outlast the 40 percent worn last lap")
        cost = errand.mends({ ["사두목도"] = 67 }, {}, stats)
        bench.equal(cost, 20, "a cost in fractions is asked for in whole coins")
        cost = errand.mends({}, {}, stats)
        bench.equal(cost, 0, "nothing worn costs nothing")
    end },
    { "the mender is visited after selling and before buying", function()
        local batch = errand.plan({ { name = "쥐고기", npcs = { "옥이" } } }, { { name = "목도", count = 1, npcs = { "털보" } } }, nil, { npcs = { "떡쇠" }, cost = 10 })
        local told  = {}
        for _, order in ipairs(batch) do
            told[#told + 1] = order.kind == "walk" and order.npcs[1] or order.kind
        end
        bench.equal(table.concat(told, ","), "옥이,say,떡쇠,repair,털보,say", "sell, mend, then buy")
    end },
    { "the shop pieces weighed are those the body can wear that no cheaper or owned piece matches in every stat", function()
        local stats   = function(name)
            return ({ ["목도"] = { type = "WEAPON", damage = 3 }, ["사두목도"] = { type = "WEAPON", damage = 6, needs = { str = 10 } },
                ["도씨검"] = { type = "WEAPON", damage = 9, needs = { str = 15 } }, ["나무방패"] = { type = "SHIELD", defense = 2, needs = { level = 11 } } })[name]
        end
        local outfits = {
            ["목도"] = { type = "WEAPON", price = 10, npcs = { "털보" } },
            ["사두목도"] = { type = "WEAPON", price = 60, npcs = { "털보" } },
            ["도씨검"] = { type = "WEAPON", price = 250, npcs = { "털보" } },
            ["나무방패"] = { type = "SHIELD", price = 500, npcs = { "털보" } },
        }
        local function named(picks)
            local names = {}
            for _, pick in ipairs(picks or {}) do
                names[#names + 1] = pick.name
            end
            table.sort(names)
            return table.concat(names, ",")
        end
        local weak = errand.outfits({}, outfits, { level = 12, str = 7 }, stats)
        bench.equal(named(weak.WEAPON), "목도", "strength 7 can only hold the plain blade")
        bench.equal(named(weak.SHIELD), "나무방패", "an open shield slot takes the shield")
        local fit = errand.outfits({}, outfits, { level = 20, str = 16 }, stats)
        bench.equal(named(fit.WEAPON), "도씨검,목도,사두목도", "each blade is cheaper or stronger than the others")
        local strong = errand.outfits({ WEAPON = "사두목도", SHIELD = "나무방패" }, outfits, { level = 20, str = 16 }, stats)
        bench.equal(named(strong.WEAPON), "도씨검", "only the blade above the one owned")
        bench.equal(strong.SHIELD, nil, "nothing above the shield owned")
    end },
    { "a piece about to break that cannot be mended is not counted as owned", function()
        local stats = function(name)
            return ({ ["목도"] = { type = "WEAPON", damage = 3 }, ["초심자의남자갑주"] = { type = "ARMOR", defense = 3 } })[name]
        end
        local slots = { { type = "WEAPON", names = {} }, { type = "ARMOR", names = { "초심자의남자갑주" } } }
        local kit   = errand.kit(slots, { { name = "목도", type = "WEAPON" } }, stats, function(name)
            return name == "초심자의남자갑주"
        end)
        bench.equal(kit.WEAPON, "목도", "a blade in the bag is owned")
        bench.equal(kit.ARMOR, nil, "the failing armor is not")
    end },
    { "supplies that need a new slot are counted once each", function()
        local held = { ["동동주"] = 3 }
        local taken = errand.slots({ { name = "노란비서", count = 200 }, { name = "동동주", count = 2 }, { name = "노란비서", count = 5 } }, function(name)
            return held[name] or 0
        end)
        bench.equal(taken, 1, "only the scrolls take a new slot")
    end },
}
