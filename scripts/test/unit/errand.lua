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
        bench.equal(errand.insured({}, errand.guard({})), true, "the price of a scroll at the bank")
        bench.equal(errand.insured({}, errand.guard({}) - 1), false, "short of it")
        bench.equal(errand.insured({ ["귀환"] = true }, 0), true, "the return spell needs no money")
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
    { "the mana a drink gives is the best carried one, else the one a lap is stocked with", function()
        bench.equal(errand.sip(1000, 0, function(name)
            return (name == "홍주" or name == "동동주") and 1 or 0
        end), 300, "the best carried")
        bench.equal(errand.sip(1000, 3000 * 20, none), 30, "a full purse still stocks the plain one")
        bench.equal(errand.sip(1000, 10, none), 30, "one pack paid for")
        bench.equal(errand.sip(1000, 9, none), 0, "none")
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
            said = order.item == "가죽도포" and order.count or said
        end
        bench.equal(said, 20, "the sale names the count")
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
        bench.equal(worn.ARMOR, "누더기", "worn")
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
        bench.equal(batch[4].kind, "trade", "then bought")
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
        bench.equal(table.concat(told, ","), "옥이,trade,떡쇠,repair,털보,trade", "sell, mend, then buy")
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
    { "gear is ranked by the hunting rate it gives, and a second ring slot is filled", function()
        local stats = function(name)
            return ({ ["붉은색반지"] = { type = "RING", hit = 2, bonus = 2 }, ["흑심반지"] = { type = "RING", defense = 10, bonus = 3 } })[name]
        end
        local rates = { ["붉은색반지"] = 1665, ["흑심반지"] = 1581 }
        local worth = function(name)
            return rates[name] or 0
        end
        local sound = function()
            return false
        end
        bench.equal(errand.above("흑심반지", "붉은색반지", stats), true, "with no rate the defense decides")
        bench.equal(errand.above("붉은색반지", "흑심반지", stats, worth), true, "the faster hunt wins over the defense")
        local one = { { type = "RING", names = { "흑심반지" } }, { type = "RING", names = {} } }
        local two = { { type = "RING", names = { "흑심반지" } }, { type = "RING", names = { "흑심반지" } } }
        bench.equal(errand.kit(one, {}, stats, sound, worth).RING, nil, "an open ring slot leaves nothing to replace")
        bench.equal(errand.kit(two, {}, stats, sound, worth).RING, "흑심반지", "two worn rings leave the lesser one to replace")
        bench.equal(errand.kit(one, { { name = "붉은색반지", type = "RING" } }, stats, sound, worth).RING, "흑심반지", "a ring in the bag fills the open slot")
        bench.equal(errand.lost(one, { { name = "흑심반지", type = "RING" } }, {}, { level = 50 }, stats, worth), "흑심반지", "the same ring goes into the open slot")
        bench.equal(errand.lost(two, { { name = "붉은색반지", type = "RING" } }, {}, { level = 50 }, stats, worth), "붉은색반지", "a faster ring replaces a worn one")
        bench.equal(errand.lost(two, { { name = "붉은색반지", type = "RING" } }, {}, { level = 50 }, stats), nil, "with no rate the worn defense stays")
        local outfits = { ["붉은색반지"] = { type = "RING", price = 1200, npcs = { "털보" } }, ["흑심반지"] = { type = "RING", price = 2200, npcs = { "털보" } } }
        local picks   = errand.outfits({}, outfits, { level = 50 }, stats, worth).RING
        bench.equal(#picks, 1, "the dearer and slower ring is dropped")
        bench.equal(picks[1].name, "붉은색반지", "the cheaper and faster ring is offered")
        bench.equal(errand.worn(one, stats, worth).RING, false, "an open slot takes any ring")
        bench.equal(#errand.goods({ { name = "붉은색반지", count = 1 } }, {}, stats, errand.worn(two, stats, worth), nil, worth), 0, "a faster ring than the worn one is not listed")
    end },
    { "a stacked supply takes one new slot and each pack of drink its own", function()
        local held = { ["동동주"] = 3 }
        local taken = errand.slots({ { name = "노란비서", count = 200 }, { name = "동동주", count = 2 }, { name = "노란비서", count = 5 } }, function(name)
            return held[name] or 0
        end)
        bench.equal(taken, 3, "the scrolls take one slot and the two packs one each")
    end },
    { "a lap's drink is counted from the spells held, and the kind bought is the one that costs the lap least", function()
        local beat    = 1000 / 3
        local warrior = { max_mp = 733, max_hp = 3228, int = 0, spells = { ["백열장"] = true } }
        local poet    = { max_mp = 1300, max_hp = 1400, int = 100, spells = { ["공력증강"] = true, ["현자의기원"] = true } }
        local giver   = { max_mp = 1300, max_hp = 1400, int = 100, spells = { ["공력증강"] = true, ["공력주입"] = true, ["현자의기원"] = true } }
        local idle    = { max_mp = 100, max_hp = 100, int = 0, spells = {} }
        bench.equal(errand.thirst(warrior, 30, beat) > errand.thirst(warrior, 300, beat), true, "a larger sip is drunk less often")
        bench.equal(errand.thirst(poet, 30, beat), errand.thirst(poet, 300, beat), "a charge takes the same sips of any drink")
        bench.equal(errand.thirst(poet, 30, beat) < errand.thirst(warrior, 30, beat), true, "a charge drinks only for its failures")
        bench.equal(errand.thirst(giver, 30, beat) > errand.thirst(poet, 30, beat), true, "pouring all the mana away drinks more")
        bench.equal(errand.thirst(idle, 30, beat), 0, "nothing spent, nothing drunk")
        local name, count = errand.brew(warrior, 567, 1, 60, beat, 100000, 100000, 20, none)
        bench.equal(name, "동동주", "poor takings buy the cheapest")
        bench.equal(count > 1, true, "more than one pack for the lap")
        bench.equal(errand.brew(warrior, 567, 200, 60, beat, 100000, 100000, 20, none), "홍주", "rich takings buy the sips saved")
        bench.equal(errand.brew(warrior, 567, 200, 60, beat, 499, 499, 20, none), "동동주", "the purse cannot pay for a dearer one")
        bench.equal(errand.brew(poet, 567, 200, 60, beat, 100000, 100000, 20, none), "동동주", "a charge wastes a larger sip")
        local tight, packs = errand.brew(warrior, 567, 200, 600, beat, 100000, 100000, 2, none)
        bench.equal(tight, "홍주", "a full bag far from town carries the densest")
        bench.equal(packs, 2, "as many as the bag holds")
        local _, few = errand.brew(warrior, 567, 1, 60, beat, 25, 25, 20, none)
        bench.equal(few, 2, "as many as the purse pays for")
        bench.equal(errand.brew(warrior, 567, 1, 60, beat, 9, 9, 20, none), nil, "nothing paid for")
        bench.equal(errand.brew(warrior, 567, 1, 60, beat, 100000, 100000, 20, function(held)
            return held == "동동주" and 10000 or 0
        end), nil, "the lap is already carried")
        local _, rest = errand.brew(warrior, 567, 1, 60, beat, 100000, 100000, 20, function(held)
            return held == "동동주" and 700 or 0
        end)
        bench.equal(rest < count, true, "only what is missing")
        bench.equal(errand.brew(idle, 567, 50, 60, beat, 1000, 1000, 20, none), nil, "no spell to drink for")
        bench.equal(errand.brew(warrior, 567, 200, 60, beat, 100000, 0, 20, none), "동동주", "savings pay only for the plain drink")
        local found = errand.orders({ ["귀환"] = true }, 733, none, 100000, 20, nil, nil, nil, true, function(money, owned)
            return errand.brew(warrior, 567, 1, 60, beat, money, money, 20, owned)
        end)
        bench.equal(found[1].name, "동동주", "the order")
        bench.equal(found[1].count, count, "the packs")
    end },
    { "each pack of drink is asked for on its own, a stacked supply at once", function()
        local said = {}
        for _, act in ipairs(errand.plan({}, {
            { name = "동동주", count = 3, price = 10, capacity = 1, npcs = { "주모" } },
            { name = "노란비서", count = 200, price = 1, capacity = 200, npcs = { "주모" } }
        })) do
            if act.kind == "trade" then
                said[#said + 1] = string.format("%s %d", act.item, act.change * act.count)
            end
        end
        bench.equal(table.concat(said, "/"), "동동주 1/동동주 1/동동주 1/노란비서 200", "the orders")
    end },
    { "drink beyond the lap is sold back by the pack, and more of it when the bag has no room for the loot", function()
        local beat    = 1000 / 3
        local warrior = { max_mp = 733, max_hp = 3228, int = 0, spells = { ["백열장"] = true } }
        local poet    = { max_mp = 1300, max_hp = 1400, int = 100, spells = { ["공력증강"] = true, ["현자의기원"] = true } }
        local idle    = { max_mp = 100, max_hp = 100, int = 0, spells = {} }
        local function holds(stock)
            return function(name)
                return stock[name] or 0
            end
        end
        local _, lap = errand.brew(warrior, 567, 1, 60, beat, 100000, 100000, 40, none)
        bench.equal(next(errand.dregs(warrior, 567, beat, 0, holds({ ["동동주"] = lap * 200 }))), nil, "what was bought for the lap is kept")
        bench.equal(errand.dregs(warrior, 567, beat, 0, holds({ ["동동주"] = (lap + 3) * 200 }))["동동주"], 3, "the packs beyond it are sold")
        bench.equal(errand.dregs(warrior, 567, beat, 2, holds({ ["동동주"] = lap * 200 }))["동동주"], 2, "a bag short of two slots sells two more")
        bench.equal(errand.dregs(warrior, 567, beat, 99, holds({ ["동동주"] = 3 * 200 }))["동동주"], 2, "the last pack is never sold")
        local mixed = errand.dregs(poet, 567, beat, 0, holds({ ["동동주"] = 4000, ["홍주"] = 300 }))
        bench.equal(mixed["홍주"], 3, "a charge keeps the drink that lasts longest and sells the dear one")
        bench.equal(errand.dregs(idle, 567, beat, 0, holds({ ["동동주"] = 600 }))["동동주"], 2, "with no spell to drink for one pack stays")
        local found = errand.goods({ { name = "동동주 [200]잔", count = 1 }, { name = "동동주 [200]잔", count = 1 }, { name = "동동주 [200]잔", count = 1 } }, {}, function()
            return nil
        end, {}, { ["동동주"] = 2 })
        bench.equal(#found, 1, "one sale")
        bench.equal(found[1].packs, 2, "of two packs")
        local said = {}
        for _, act in ipairs(errand.plan(found, {})) do
            if act.kind == "trade" then
                said[#said + 1] = string.format("%s %d", act.item, act.change * act.count)
            end
        end
        bench.equal(table.concat(said, "/"), "동동주 -1/동동주 -1", "each pack is sold on its own")
        bench.equal(#errand.goods({ { name = "동동주 [200]잔", count = 1 } }, {}, function()
            return nil
        end, {}), 0, "drink is otherwise kept")
    end },
    { "gleaning drops only the slot it filled with a worthless item and leaves what was carried", function()
        local function gleaned(bag, ground)
            local sent, synced = {}, 0
            local brain, bot   = {}, {}
            function brain:inventory()
                local list = {}
                for slot = 0, 9 do
                    if bag[slot] ~= nil then
                        list[#list + 1] = { slot = slot, name = bag[slot], count = 1 }
                    end
                end
                return list
            end
            function brain:items()
                local list = {}
                for index, name in ipairs(ground) do
                    list[index] = { oid = index, x = 8, y = 21, names = { name } }
                end
                return list
            end
            function brain:active()
                return true
            end
            function brain:sync()
                synced = synced + 1
                return true
            end
            function brain:loot()
                local slot = 0
                while bag[slot] ~= nil do
                    slot = slot + 1
                end
                bag[slot] = table.remove(ground, 1)
                return true
            end
            function bot:send(packet)
                sent[#sent + 1] = bag[packet.index - 1]
            end
            local real                             = package.loaded["integration.protocol"]
            package.loaded["integration.protocol"] = {
                item_drop = function(index, all)
                    return { index = index, all = all }
                end
            }
            local ok, reason                       = pcall(errand.glean, brain, bot, 8, 21, {})
            package.loaded["integration.protocol"] = real
            bench.equal(ok, true, tostring(reason))
            return table.concat(sent, "/"), synced
        end
        local sent, synced = gleaned({ [0] = "동동주", [1] = "노란비서", [3] = "귀환비서" }, { "귀환비서", "자호의가죽" })
        bench.equal(sent, "귀환비서", "one worthless item goes back, not the scrolls beside it nor the one carried")
        bench.equal(synced, 1, "the drop is answered before the next step")
        sent, synced = gleaned({ [0] = "동동주" }, { "자호의가죽" })
        bench.equal(sent, "", "nothing worthless, nothing dropped")
        bench.equal(synced, 0, "and nothing to wait for")
    end }
}
