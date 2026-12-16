local bench  = require("test.bench")
local orders = require("crew.orders")

local function smith()
    local list = orders.new()
    orders.put(list, {
        { kind = "walk", to = "smith" },
        { kind = "say", text = "buy", needs = { 1 } },
        { kind = "talk", text = "repair", needs = { 1 } },
    }, "back", "bot")
    return list
end

local function run(list, results)
    local ran = {}
    while true do
        local order = orders.next(list)
        if order == nil then
            return ran
        end
        ran[#ran + 1] = order.text or order.to
        orders.finish(list, order.id, results[order.text or order.to] or "done")
    end
end

return {
    { "an order with no needs runs, the others run once what they need is done", function()
        local ran = run(smith(), {})
        bench.equal(table.concat(ran, ","), "smith,buy,repair", "ran")
    end },
    { "a failed order skips only the orders that need it", function()
        bench.equal(table.concat(run(smith(), { buy = "failed" }), ","), "smith,buy,repair", "independent acts")
        local list = smith()
        bench.equal(table.concat(run(list, { smith = "failed" }), ","), "smith", "nothing after a failed walk")
        bench.equal(orders.view(list)[2].state, "skipped", "skipped")
        bench.equal(orders.idle(list), true, "idle")
    end },
    { "an order that needs two runs only after both are done", function()
        local list = orders.new()
        orders.put(list, { { text = "a" }, { text = "b" }, { text = "learn", needs = { 1, 2 } } }, "back", "bot")
        bench.equal(table.concat(run(list, { b = "failed" }), ","), "a,b", "ran")
    end },
    { "orders put at the back wait, orders put next run after the one in hand", function()
        local list = smith()
        local walk = orders.next(list)
        orders.put(list, { { text = "later" } }, "back", "bot")
        orders.put(list, { { text = "soon" } }, "next", "bot")
        orders.finish(list, walk.id, "done")
        bench.equal(table.concat(run(list, {}), ","), "soon,buy,repair,later", "ran")
    end },
    { "orders put in front run first and the one in hand is put off, not failed", function()
        local list = smith()
        orders.finish(list, orders.next(list).id, "done")
        local buy = orders.next(list)
        orders.put(list, { { text = "fight" } }, "front", "bot", "mob")
        bench.equal(buy.state, "waiting", "put off")
        bench.equal(buy.paused[1], "mob", "why")
        bench.equal(table.concat(run(list, {}), ","), "fight,smith,buy,repair", "the walk is walked again, then the acts")
    end },
    { "an act whose walk was left for another walk is walked to again", function()
        local list = orders.new()
        orders.put(list, {
            { kind = "walk", to = "butcher" },
            { kind = "say", text = "sell", needs = { 1 } },
            { kind = "walk", to = "inn" },
            { kind = "say", text = "scroll", needs = { 3 } },
            { kind = "say", text = "acorn", needs = { 1 } },
        }, "back", "bot")
        bench.equal(table.concat(run(list, {}), ","), "butcher,sell,inn,scroll,butcher,acorn", "back to the butcher before the acorn")
        list = orders.new()
        orders.put(list, {
            { kind = "walk", to = "butcher" },
            { kind = "walk", to = "inn" },
            { kind = "say", text = "acorn", needs = { 1 } },
        }, "back", "bot")
        bench.equal(table.concat(run(list, { butcher = "failed" }), ","), "butcher,inn", "no act without its place")
    end },
    { "an act already done is not done again after coming back", function()
        local list = smith()
        orders.finish(list, orders.next(list).id, "done")
        orders.finish(list, orders.next(list).id, "done")
        orders.put(list, { { text = "fight" } }, "front", "bot", "mob")
        bench.equal(table.concat(run(list, {}), ","), "fight,smith,repair", "ran")
    end },
    { "cancelling an order takes the orders that need it", function()
        local list = smith()
        bench.equal(orders.cancel(list, "current", "bot"), 3, "removed")
        bench.equal(orders.idle(list), true, "idle")
    end },
    { "a bot cancels only its own orders, the group cancels any", function()
        local list = smith()
        orders.put(list, { { text = "cross", source = "cross" } }, "front", "group")
        bench.equal(orders.cancel(list, "all", "bot"), 3, "the bot's own")
        bench.equal(#orders.view(list), 1, "the group's order stays")
        bench.equal(orders.cancel(list, { source = "cross" }, "group"), 1, "the group's")
    end },
    { "an order may need many orders done but only one place to stand", function()
        local list = orders.new()
        orders.put(list, { { kind = "say", text = "a" }, { kind = "say", text = "b" }, { kind = "walk", text = "c" }, { kind = "say", needs = { 1, 2, 3 } } }, "back", "bot")
        bench.equal(#orders.view(list), 4, "many needs, one walk")
        local put = pcall(orders.put, list, { { kind = "walk" }, { kind = "walk" }, { kind = "say", needs = { 1, 2 } } }, "back", "bot")
        bench.equal(put, false, "two places refused")
        bench.equal(#orders.view(list), 4, "nothing put")
    end },
}
