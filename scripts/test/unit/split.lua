local bench = require("test.bench")
local split = require("crew.split")

local function worth(prices)
    return function(name)
        return prices[name]
    end
end

local function total(deals, from, to, item)
    local count = 0
    for _, deal in ipairs(deals) do
        for _, entry in ipairs(deal.items) do
            if (from == nil or deal.from == from) and (to == nil or deal.to == to) and entry.name == item then
                count = count + entry.count
            end
        end
    end
    return count
end

return {
    { "only what the hunt added counts as spoils", function()
        local found = split.spoils({ ["호박"] = 20, ["동동주"] = 5, ["검"] = 1 }, { ["호박"] = 80, ["동동주"] = 2, ["검"] = 1, ["도토리"] = 3 })
        bench.equal(found["호박"], 60, "the sixty pumpkins gained, not the twenty brought")
        bench.equal(found["동동주"], nil, "drinks used up are not spoils")
        bench.equal(found["검"], nil, "what was brought and kept is not spoils")
        bench.equal(found["도토리"], 3, "a new item is spoils")
    end },
    { "a thing that cannot be traded stays out of the deals but its worth still counts", function()
        local price       = worth({ ["호박"] = 10, ["작은물병"] = 100 })
        local free, bound = split.tradable({ ["호박"] = 20, ["작은물병"] = 1 }, function(name)
            return name ~= "작은물병"
        end, price)
        bench.equal(free["작은물병"], nil, "the bottle is never offered")
        bench.equal(free["호박"], 20, "the pumpkins are")
        bench.equal(bound, 100, "its worth is known")
        local deals = split.plan({
            { name = "a", spoils = free, cash = bound },
            { name = "b", spoils = {}, cash = 0 },
        }, price)
        bench.equal(total(deals, "a", "b", "작은물병"), 0, "no deal names the bottle")
        bench.equal(total(deals, "a", "b", "호박"), 15, "the pumpkins make up for the bottle the first one keeps")
    end },
    { "spoils held by one member are spread evenly by price", function()
        local deals = split.plan({
            { name = "a", spoils = { ["호박"] = 60 }, cash = 0 },
            { name = "b", spoils = {}, cash = 0 },
            { name = "c", spoils = {}, cash = 0 },
        }, worth({ ["호박"] = 10 }))
        bench.equal(total(deals, "a", "b", "호박"), 20, "twenty to the second")
        bench.equal(total(deals, "a", "c", "호박"), 20, "twenty to the third")
        bench.equal(#deals, 2, "two trades")
    end },
    { "money picked up weighs in the share but is never handed over", function()
        local deals = split.plan({
            { name = "a", spoils = { ["호박"] = 10 }, cash = 0 },
            { name = "b", spoils = {}, cash = 100 },
        }, worth({ ["호박"] = 10 }))
        bench.equal(#deals, 0, "the one with the money takes no items")
        deals = split.plan({
            { name = "a", spoils = { ["호박"] = 10 }, cash = 0 },
            { name = "b", spoils = {}, cash = 40 },
        }, worth({ ["호박"] = 10 }))
        bench.equal(total(deals, "a", "b", "호박"), 3, "three pumpkins bring the shares to 70 and 70")
    end },
    { "an item no shop buys is split by count apart from the prices", function()
        local deals = split.plan({
            { name = "a", spoils = { ["증표"] = 5, ["호박"] = 10 }, cash = 0 },
            { name = "b", spoils = {}, cash = 0 },
        }, worth({ ["호박"] = 10 }))
        bench.equal(total(deals, "a", "b", "증표"), 2, "two of five tokens to the one with none")
        bench.equal(total(deals, "a", "b", "호박"), 5, "the priced item is still split by price")
    end },
    { "a split that cannot be even stops where no single item narrows the gap", function()
        local deals, share = split.plan({
            { name = "a", spoils = { ["검"] = 1, ["호박"] = 2 }, cash = 0 },
            { name = "b", spoils = {}, cash = 0 },
        }, worth({ ["검"] = 100, ["호박"] = 10 }))
        bench.equal(share.a + share.b, 120, "nothing is lost")
        bench.equal(math.abs(share.a - share.b), 80, "the gap of 120 comes down to 80 and no single item narrows it further")
        bench.equal(#deals, 1, "one trade does it")
    end },
    { "materials each member wants are swapped even when their prices match", function()
        local deals = split.plan({
            { name = "a", spoils = { ["해골죽창"] = 1 }, cash = 0, wants = { ["현철중검"] = 1 } },
            { name = "b", spoils = { ["현철중검"] = 1 }, cash = 0, wants = { ["해골죽창"] = 1 } },
        }, worth({ ["현철중검"] = 100, ["해골죽창"] = 100 }))
        bench.equal(total(deals, "b", "a", "현철중검"), 1, "the sword to the one that wants it")
        bench.equal(total(deals, "a", "b", "해골죽창"), 1, "the spear to the one that wants it")
        bench.equal(#deals, 2, "two trades")
    end },
    { "a short material goes first to the member nearest to its lesson", function()
        local deals = split.plan({
            { name = "a", spoils = {}, cash = 0, wants = { ["철도"] = 2 } },
            { name = "b", spoils = { ["철도"] = 1 }, cash = 0 },
            { name = "c", spoils = {}, cash = 0, wants = { ["철도"] = 1 } },
        }, worth({ ["철도"] = 50 }))
        bench.equal(total(deals, "b", "c", "철도"), 1, "the one short by one gets it")
        bench.equal(total(deals, "b", "a", "철도"), 0, "the one short by two waits")
    end },
    { "a wanted material stays with its taker when the shares are evened", function()
        local deals, share = split.plan({
            { name = "a", spoils = { ["호박"] = 10 }, cash = 0, wants = { ["호박"] = 10 } },
            { name = "b", spoils = {}, cash = 0 },
        }, worth({ ["호박"] = 10 }))
        bench.equal(#deals, 0, "nothing is taken from the member that needs it")
        bench.equal(share.a, 100, "its share still counts the price")
    end },
    { "items go straight from who holds them to who gets them", function()
        local deals = split.plan({
            { name = "a", spoils = { ["호박"] = 30 }, cash = 0 },
            { name = "b", spoils = { ["도토리"] = 30 }, cash = 0 },
            { name = "c", spoils = {}, cash = 0 },
        }, worth({ ["호박"] = 10, ["도토리"] = 10 }))
        for _, deal in ipairs(deals) do
            for _, entry in ipairs(deal.items) do
                bench.equal((deal.from == "a" and entry.name == "호박") or (deal.from == "b" and entry.name == "도토리"), true, "only its first holder gives an item")
            end
        end
        bench.equal(total(deals, nil, "c", "호박") + total(deals, nil, "c", "도토리"), 20, "the third gets a third")
    end },
    { "a trade waits for an earlier one that involves either side", function()
        local deals = { { from = "a", to = "b", items = {} }, { from = "a", to = "c", items = {} }, { from = "b", to = "c", items = {} } }
        bench.equal(split.next(deals, {}, "a"), deals[1], "the first is due for its giver")
        bench.equal(split.next(deals, {}, "c"), nil, "the third member waits for the first trade")
        bench.equal(split.next(deals, { [1] = true }, "c"), deals[2], "then takes the second")
        bench.equal(split.next(deals, { [1] = true }, "b"), nil, "while the third trade waits for it")
        bench.equal(split.next(deals, { [1] = true, [2] = true, [3] = true }, "a"), nil, "nothing is left")
    end },
    { "the meeting place is the member's spot the slowest member reaches soonest", function()
        local spots = { { name = "a", at = 0 }, { name = "b", at = 10 }, { name = "c", at = 14 } }
        local function steps(from, to)
            return math.abs(from.at - to.at)
        end
        local best, slow = split.meet(spots, steps)
        bench.equal(best.name, "b", "the middle one: nobody walks more than ten")
        bench.equal(slow, 10, "the slowest arrival")
        best = split.meet(spots, function(from, to)
            return to.name ~= "b" and steps(from, to) or nil
        end)
        bench.equal(best.name, "c", "a spot somebody cannot reach is left out")
    end },
    { "what is carried for the hunt itself is never counted", function()
        local held = split.count({ { name = "호박", count = 3 }, { name = "동동주", count = 50 }, { name = "호박", count = 2 } })
        bench.equal(held["호박"], 5, "stacks of one item add up")
        bench.equal(held["동동주"], nil, "a drink is bought for the hunt")
        bench.equal(split.count({ { name = "돼지고기", count = 4 } })["돼지고기"], 4, "food a mob dropped is loot")
    end },
}
