local bench   = require("test.bench")
local traffic = require("crew.traffic")

log = log or function()
end

local function heals()
    for name, spell in pairs(require("crew.data.spells").spells) do
        if spell.role == "HEAL" and spell.self ~= true then
            return name
        end
    end
end

local function cover()
    for name, spell in pairs(require("crew.data.spells").spells) do
        if spell.trigger == "COVER" then
            return name
        end
    end
end

local function lane(spots, open)
    local walls = {}
    for y = 0, 20 do
        for x = 0, 20 do
            local clear = x == 10 or y == 9 and x >= 5 and x <= 10 or open == true and (x == 12 and y >= 2 and y <= 8 or x == 11 and (y == 2 or y == 8))
            if clear == false then
                walls[#walls + 1] = { x, y }
            end
        end
    end
    local crew  = bench.crew(21, 21, walls, { { 10, 0, true, 7 } })
    crew.onward = { map = 7 }
    crew.route  = function(map)
        return map
    end
    for _, spot in ipairs(spots) do
        bench.join(crew, spot[1], spot[2], spot[3], spot[4])
    end
    return bench.ready(crew)
end

local function solver(crew, paths)
    local brain = { asked = 0, plans = {}, at = crew.now }
    function brain:occupied()
        return {}
    end
    function brain:untangle()
        self.asked = self.asked + 1
        return paths
    end
    function brain:warp_at()
        return false
    end
    function brain:observe()
        return { now = crew.now }
    end
    function brain:direct(name, plan)
        self.plans[name] = plan
    end
    return brain, {
        name = function()
            return crew.lead
        end
    }
end

local queue = { { "lead", "rogue63", 10, 5 }, { "mend", "poet63", 10, 4 }, { "more", "poet63", 10, 3 } }

local me    = { name = "me", x = 5, y = 5 }
local event = { x = 5, y = 6, gx = 5, gy = 9 }

return {
    { "I go first, a walking bot next and a waiting bot only when pushed; the lead goes before all", function()
        local found = traffic.gather(me, event, 0, "lead", 8, {
            { name = "stopper", at = { x = 5, y = 6 } },
            { name = "walker", at = { x = 4, y = 5 }, going = { x = 1, y = 1 } },
            { name = "lead", at = { x = 6, y = 5 } },
            { name = "far", at = { x = 5, y = 20 } },
            { name = "stopper", at = { x = 9, y = 9 } },
        })
        bench.equal(#found.movers, 4, "the far bot and the bot listed twice are left out")
        bench.equal(found.movers[1].priority, 2, "me")
        bench.equal(found.movers[1].gy, 9, "my walk's tile")
        bench.equal(found.movers[2].priority, 0, "waiting")
        bench.equal(found.movers[3].priority, 1, "walking")
        bench.equal(found.movers[3].gx, 1, "its walk's tile")
        bench.equal(found.movers[4].priority, 3, "the lead")
        bench.equal(found.held, true, "the stopper is a bot of ours")
    end },
    { "a standing healer is left in place unless my walk stopped at it, and a bot under cover is a wall", function()
        local healer = { spells = { { name = heals() } } }
        local found  = traffic.gather(me, event, 0, nil, 8, {
            { name = "aside", at = { x = 4, y = 5 }, profile = healer },
            { name = "stopper", at = { x = 5, y = 6 }, profile = healer },
            { name = "walking", at = { x = 6, y = 5 }, profile = healer, going = { x = 1, y = 1 } },
            { name = "covered", at = { x = 6, y = 6 }, profile = { buffs = { cover() } } },
        })
        bench.equal(#found.stood, 1, "the healer aside stands")
        bench.equal(found.stood[1].name, "aside", "aside")
        bench.equal(#found.movers, 3, "the stopper and the walking healer move")
        bench.equal(#found.bound, 1, "under cover")
        local fixed = traffic.shut({ { x = 7, y = 7 } }, { { x = 5, y = 6 }, { x = 8, y = 8 }, { x = 7, y = 7 } }, found)
        bench.equal(#fixed, 4, "the mob, the stranger, the covered bot and the standing healer")
    end },
    { "a stopper that is no bot of ours makes no plan", function()
        local found = traffic.gather(me, event, 0, nil, 8, { { name = "walker", at = { x = 4, y = 5 } } })
        bench.equal(found.held, false, "not held by ours")
    end },
    { "a plan ends once I am on the tile my walk stopped at and every bot that made way has made its last step", function()
        local movers = { { gx = 5, gy = 9 }, {} }
        local paths  = {
            { { x = 5, y = 5 }, { x = 5, y = 6 }, { x = 5, y = 7 }, { x = 5, y = 8 } },
            { { x = 5, y = 6 }, { x = 6, y = 6 }, { x = 6, y = 6 }, { x = 6, y = 6 } },
        }
        bench.equal(traffic.through(paths, movers, event), 2, "cut where the knot is undone")
        paths[2] = { { x = 5, y = 6 }, { x = 5, y = 7 }, { x = 6, y = 7 }, { x = 6, y = 7 } }
        bench.equal(traffic.through(paths, movers, event), 3, "the bot that made way walks two steps")
        paths = { { { x = 5, y = 5 }, { x = 4, y = 5 }, { x = 4, y = 6 } }, { { x = 5, y = 6 }, { x = 5, y = 6 }, { x = 5, y = 6 } } }
        bench.equal(traffic.through(paths, movers, event), 1, "a way round on which no bot makes way is no plan")
    end },
    { "steps that no order of walking can make are no plan", function()
        local function open()
            return false
        end
        local swap = { { { x = 1, y = 1 }, { x = 2, y = 1 } }, { { x = 2, y = 1 }, { x = 1, y = 1 } } }
        bench.equal(traffic.walkable(open, swap), false, "two bots trading tiles")
        local train = { { { x = 1, y = 1 }, { x = 2, y = 1 } }, { { x = 2, y = 1 }, { x = 3, y = 1 } } }
        bench.equal(traffic.walkable(open, train), true, "one behind the other")
        bench.equal(traffic.walkable(function()
            return true
        end, swap), true, "a bot gone through a warp is in no bot's way")
    end },
    { "a striker boxed in a dead end by its own healers plans to reach the nearest tile beside a mob with every crewmate free to move", function()
        local crew = bench.crew(21, 21, { { 11, 10 }, { 10, 11 } })
        local lead = bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 10, 9)
        bench.join(crew, "more", "poet4", 9, 10)
        bench.mob(crew, 1, 10, 8)
        bench.mob(crew, 2, 8, 10)
        bench.ready(crew)
        bench.equal(crew.lead, lead.name, "the striker leads")
        bench.equal(crew.pocket ~= nil, true, "boxed")
        local jam = traffic.jam(crew)
        bench.equal(jam ~= nil, true, "a plan is asked for")
        bench.equal(jam.names[1], "lead", "the striker first")
        bench.equal(jam.movers[1].priority > jam.movers[2].priority, true, "the striker goes before its healers")
        bench.equal(#jam.movers, 3, "both healers may move")
        bench.equal(jam.movers[1].gx ~= nil and math.abs(jam.movers[1].gx - 10) + math.abs(jam.movers[1].gy - 10), 1, "its goal is a side of its own tile beside a mob")
        bench.equal(#jam.fixed, 2, "the mobs are walls")
    end },
    { "no plan when nothing of ours closes the dead end", function()
        local crew = bench.crew(21, 21, { { 11, 10 }, { 10, 11 }, { 10, 9 }, { 9, 10 } })
        bench.join(crew, "lead", "warrior4", 10, 10)
        bench.join(crew, "mend", "poet4", 15, 15)
        bench.mob(crew, 1, 3, 3)
        bench.ready(crew)
        bench.equal(traffic.jam(crew), nil, "walled in, not jammed")
    end },
    { "a bot of a plan steps when its tile is free, waits for a bot still on it, and ends at its last step", function()
        local plans = {
            a = { id = "p", map = 1, done = 1, members = { "a", "b" }, steps = { { x = 1, y = 1 }, { x = 2, y = 1 } } },
            b = { id = "p", map = 1, done = 1, members = { "a", "b" }, steps = { { x = 2, y = 1 }, { x = 2, y = 2 } } },
        }
        local at    = { a = { x = 1, y = 1 }, b = { x = 2, y = 1 } }
        local query = {
            warp     = function() return false end,
            directed = function(name) return plans[name] end,
            where    = function(name) return at[name] end,
            fallen   = function() return false end,
            mob      = function() return false end,
            stood    = function() return false end,
        }
        bench.equal(traffic.follow(plans.a, "a", 1, 1, query).kind, "wait", "b still stands on my next tile")
        local step = traffic.follow(plans.b, "b", 2, 1, query)
        bench.equal(step.kind == "step" and step.x == 2 and step.y == 2, true, "b steps aside")
        at.b = { x = 2, y = 2 }
        plans.b.done = 2
        local go = traffic.follow(plans.a, "a", 1, 1, query)
        bench.equal(go.kind == "step" and go.x == 2 and go.y == 1, true, "then a steps")
        bench.equal(traffic.follow(plans.a, "a", 2, 1, query).kind, "done", "a ends on its last tile")
        bench.equal(traffic.follow(plans.a, "a", 5, 5, query).kind, "cancel", "a bot off its part calls the plan off")
        query.rooted = true
        plans.a.done = 1
        bench.equal(traffic.follow(plans.a, "a", 1, 1, query).kind, "cancel", "under cover with a step left")
    end },
    { "a mob that came onto my next tile after the plan calls the plan off, and one on a tile I already left does not", function()
        local plans = {
            a = { id = "p", map = 1, done = 1, members = { "a", "b" }, steps = { { x = 1, y = 1 }, { x = 2, y = 1 }, { x = 3, y = 1 } } },
            b = { id = "p", map = 1, done = 1, members = { "a", "b" }, steps = { { x = 5, y = 5 }, { x = 5, y = 6 } } },
        }
        local at    = { a = { x = 1, y = 1 }, b = { x = 5, y = 5 } }
        local mobs  = {}
        local query = {
            warp     = function() return false end,
            directed = function(name) return plans[name] end,
            where    = function(name) return at[name] end,
            fallen   = function() return false end,
            mob      = function(x, y) return mobs[x .. "," .. y] == true end,
            stood    = function() return false end,
        }
        local go    = traffic.follow(plans.a, "a", 1, 1, query)
        bench.equal(go.kind == "step" and go.x == 2 and go.y == 1, true, "the way is free")
        mobs["2,1"] = true
        local stop = traffic.follow(plans.a, "a", 1, 1, query)
        bench.equal(stop.kind == "cancel" and stop.why == "mob", true, "a mob on my next tile")
        mobs = { ["1,1"] = true }
        at.a = { x = 2, y = 1 }
        at.b = { x = 5, y = 6 }
        plans.b.done = 2
        local on = traffic.follow(plans.a, "a", 2, 1, query)
        bench.equal(on.kind == "step" and on.x == 3 and on.y == 1, true, "a mob behind me holds nothing")
    end },
    { "a bot outside the plan that came onto my next tile calls the plan off for every bot of it", function()
        local plans = {
            a = { id = "p", map = 1, done = 1, members = { "a", "b" }, steps = { { x = 1, y = 1 }, { x = 2, y = 1 } } },
            b = { id = "p", map = 1, done = 1, members = { "a", "b" }, steps = { { x = 2, y = 1 }, { x = 2, y = 2 } } },
        }
        local at    = { a = { x = 1, y = 1 }, b = { x = 2, y = 1 } }
        local stood = { ["2,1"] = true, ["2,2"] = true }
        local query = {
            warp     = function() return false end,
            directed = function(name) return plans[name] end,
            where    = function(name) return at[name] end,
            fallen   = function() return false end,
            mob      = function() return false end,
            stood    = function(x, y) return stood[x .. "," .. y] == true end,
        }
        bench.equal(traffic.follow(plans.a, "a", 1, 1, query).kind, "wait", "a bot of the plan on my next tile is waited for")
        local stop = traffic.follow(plans.b, "b", 2, 1, query)
        bench.equal(stop.kind == "cancel" and stop.why == "stood", true, "another bot took the tile b was to step to")
    end },
    { "with no mob on the floor a lead held in a corridor by its own crew plans to reach the tile before the door", function()
        local crew = lane(queue)
        bench.equal(crew.lead, "lead", "the striker leads")
        bench.equal(crew.pocket, nil, "no mob, so not boxed from one")
        local jam = traffic.jam(crew)
        bench.equal(jam ~= nil, true, "a plan is asked for")
        bench.equal(jam.names[1], "lead", "the lead first")
        bench.equal(jam.movers[1].gx == 10 and jam.movers[1].gy == 1, true, "the tile before the door")
        bench.equal(#jam.movers, 3, "both healers may move")
        bench.equal(jam.movers[2].gx, nil, "a healer only makes way")
    end },
    { "a lead with a free tile nearer the door, another way round, a mob on the floor or its place before the door makes no such plan", function()
        local ahead = lane({ { "lead", "rogue63", 10, 3 }, { "mend", "poet63", 10, 4 } })
        local round = lane(queue, true)
        local door  = lane({ { "lead", "rogue63", 10, 1 }, { "mend", "poet63", 10, 2 } })
        for what, crew in pairs({ ["ahead of its healer"] = ahead, ["a way round"] = round, ["before the door"] = door }) do
            bench.equal(crew.settled ~= nil, true, what .. ", ready to go on")
            bench.equal(traffic.jam(crew), nil, what)
        end
        local crew = lane(queue)
        bench.mob(crew, 1, 6, 9)
        bench.ready(crew)
        bench.equal(traffic.held(crew, crew.members.lead), nil, "a mob on the floor")
    end },
    { "a plan called off is made again from the same tiles, and one that could not be made is not asked for again until somebody moves", function()
        local crew       = lane(queue)
        local paths      = {
            { { x = 10, y = 5 }, { x = 10, y = 4 } },
            { { x = 10, y = 4 }, { x = 10, y = 3 } },
            { { x = 10, y = 3 }, { x = 10, y = 2 } },
        }
        local brain, bot = solver(crew, paths)
        local failed     = traffic.loosen(brain, bot, 1, crew, nil)
        bench.equal(brain.plans.lead ~= nil and brain.plans.more ~= nil, true, "planned for all")
        failed = traffic.loosen(brain, bot, 1, crew, failed)
        bench.equal(brain.asked, 2, "made again")
        brain, bot = solver(crew, nil)
        failed     = traffic.loosen(brain, bot, 1, crew, nil)
        failed     = traffic.loosen(brain, bot, 1, crew, failed)
        bench.equal(brain.asked, 1, "asked once")
        crew.members.more.y = 2
        bench.ready(crew)
        failed = traffic.loosen(brain, bot, 1, crew, failed)
        bench.equal(brain.asked, 2, "asked again once a healer moved")
    end },
}
