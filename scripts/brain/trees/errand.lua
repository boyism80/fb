local errands = require("brain.tasks.errand")
local tree    = require("brain.tree")
local board   = require("brain.tasks.board")
local group   = require("brain.tasks.group")
local learn   = require("brain.tasks.learn")
local outfit  = require("brain.tasks.outfit")
local sell    = require("brain.tasks.sell")
local supply  = require("brain.tasks.supply")

local choose, when, act, pick = tree.select, tree.when, tree.act, tree.pick

local function alive(snap)
    return snap.self.ghost == false
end

local function no_group_record(snap)
    return snap.record.memory.group == nil
end

local function walk_pays(snap, facts)
    return sell.walk_worth(snap, facts) > 0
end

local function continues(snap, facts, found)
    return errands.weighed(snap, facts, found) ~= nil
end

local function certain(snap, facts, found)
    return errands.weighed(snap, facts, found) == math.huge
end

local function started(name)
    return function(snap)
        local errand = snap.record.memory.errand
        return errand ~= nil and errand.name == name
    end
end

local function servicing(snap)
    return snap.record.memory.servicing ~= nil
end

local function lesson_trip_ok(snap, facts)
    return learn.pays(snap, facts)
end

local function fit(snap, facts)
    return errands.alone(snap) or learn.low(snap, facts) == false
end

local function free_ground(snap)
    return require("brain.policies.party").pin(snap) == nil
end

local join = when(group.offered, when(group.free_now, act("GROUP", group.propose, "invite", group.value)), "join")

local ferry = when(board.wanted, choose({
    when(board.in_cabin, act("BOARD", board.land, "ferry_land", board.value)),
    when(board.at_sailor, act("BOARD", board.board, "ferry_board", board.value)),
    when(board.at_seller, act("BOARD", board.buy, "ferry_ticket", board.value)),
    when(board.needs_ticket, act("BOARD", board.to_seller, "to_ferry_ticket", board.value)),
    when(board.has_ticket, act("BOARD", board.to_sailor, "to_ferry_sailor", board.value)),
}), "ferry")

local supplies = when(free_ground, when(supply.ordered, when(supply.sold_somewhere, choose({
    when(supply.at_shop, act("SUPPLY", supply.buy, "buy_supply")),
    act("SUPPLY", supply.walk, "to_supply"),
}))), "supply")

local sale = when(free_ground, when(no_group_record, when(sell.has_goods, choose({
    when(sell.at_buyer, act("SELL", sell.sell, "sell", sell.sell_worth)),
    when(errands.alone, when(sell.has_route, when(walk_pays, act("SELL", sell.walk, "to_buyer", sell.walk_worth)))),
}))), "sell")

local servicing_sale = when(free_ground, when(servicing, when(sell.has_goods, choose({
    when(sell.at_buyer, act("SELL", sell.sell, "sell_servicing", sell.sell_worth)),
    when(sell.has_route, act("SELL", sell.walk, "to_buyer_servicing", sell.walk_worth)),
}))), "sell_servicing")

local gear = when(free_ground,
    when(outfit.has_plan, when(outfit.pays, act("OUTFIT", outfit.next_step, "buy_gear"))), "outfit")

local lesson = when(free_ground, when(learn.has_lesson,
    when(fit, when(lesson_trip_ok, act("LEARN", learn.next_step, "study")))), "learn")

return when(alive, choose({
    tree.only(ferry, certain),
    when(started("SUPPLY"), tree.only(supplies, continues), "resume_supply"),
    when(started("SELL"), choose({
        tree.only(sale, continues),
        tree.only(servicing_sale, continues),
    }), "resume_sell"),
    when(started("OUTFIT"), tree.only(gear, continues), "resume_outfit"),
    when(started("LEARN"), tree.only(lesson, continues), "resume_learn"),
    when(learn.essential, tree.only(lesson, certain), "essential"),
    pick({ join, ferry, supplies, sale, servicing_sale, gear, lesson }, errands.weighed),
}), "errand")
