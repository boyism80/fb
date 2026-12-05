local bench   = require("test.bench")
local traffic = require("crew.traffic")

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
}
