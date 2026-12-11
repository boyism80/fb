local bench  = require("test.bench")
local engine = require("crew.engine")
local watch  = require("crew.activity")
local tree   = watch.tree

local function hunting(place)
    local activity = engine.activity(tree)
    engine.fact(activity, "ground", true)
    engine.fact(activity, "crew", "formed")
    engine.fact(activity, "place", place)
    engine.fact(activity, "onward", true)
    return activity
end

return {
    { "with no fact the bot chooses an activity", function()
        local activity = engine.activity(tree)
        local rounds, stable = engine.settle(activity)
        bench.equal(rounds, 1, "rounds")
        bench.equal(stable, true, "stable")
        bench.equal(engine.node(activity), "choose", "node")
    end },
    { "a fact set to the value it has does not count as a change", function()
        local activity = hunting("floor")
        engine.settle(activity)
        bench.equal(engine.fact(activity, "place", "floor"), false, "same value")
        bench.equal(engine.fact(activity, "swept", false), false, "unset is false")
        bench.equal(engine.settle(activity), 0, "rounds")
    end },
    { "a changed fact that leaves the node where it is makes no transition", function()
        local activity = hunting("floor")
        engine.settle(activity)
        local seen = 0
        engine.fact(activity, "foes", true)
        engine.settle(activity, function() seen = seen + 1 end)
        bench.equal(seen, 0, "transitions")
        bench.equal(engine.node(activity), "hunt/field/fight", "node")
    end },
    { "the hunt runs from the town to the floor and out", function()
        local activity = hunting("outside")
        engine.fact(activity, "crew", "seeking")
        engine.fact(activity, "short", true)
        local walked = {}
        local note   = function(to) table.insert(walked, to) end
        engine.settle(activity, note)
        engine.fact(activity, "crew", "formed")
        engine.settle(activity, note)
        engine.fact(activity, "short", false)
        engine.settle(activity, note)
        engine.fact(activity, "place", "gate")
        engine.settle(activity, note)
        engine.fact(activity, "door", true)
        engine.settle(activity, note)
        engine.fact(activity, "gathered", true)
        engine.settle(activity, note)
        engine.fact(activity, "place", "floor")
        engine.settle(activity, note)
        engine.fact(activity, "swept", true)
        engine.settle(activity, note)
        engine.fact(activity, "leaving", true)
        engine.settle(activity, note)
        bench.equal(table.concat(walked, " "),
            "hunt/ready/crew hunt/ready/service hunt/ready/muster hunt/ready/wait hunt/field/march hunt/field/fight hunt/field/march hunt/field/leave", "walk")
    end },
    { "a mob that shows up on the way to the next floor turns the march into a fight and back", function()
        local activity = hunting("floor")
        engine.fact(activity, "swept", true)
        engine.settle(activity)
        bench.equal(engine.node(activity), "hunt/field/march", "before")
        engine.fact(activity, "foes", true)
        engine.settle(activity)
        bench.equal(engine.node(activity), "hunt/field/fight", "mob")
        engine.fact(activity, "foes", false)
        engine.settle(activity)
        bench.equal(engine.node(activity), "hunt/field/march", "after")
    end },
    { "a member raised on the floor settles straight on the fight with its ground kept", function()
        local activity = hunting("floor")
        engine.settle(activity)
        local lines = {}
        local note  = function(to, from, why) table.insert(lines, from .. " > " .. to .. " by " .. why) end
        engine.fact(activity, "dead", true)
        engine.fact(activity, "raiser", true)
        engine.settle(activity, note)
        engine.fact(activity, "dead", false)
        engine.fact(activity, "raiser", false)
        engine.settle(activity, note)
        bench.equal(lines[1], "hunt/field/fight > revive/await by dead=true raiser=true", "fallen")
        bench.equal(lines[2], "revive/await > hunt/field/fight by dead=false raiser=false", "raised")
        bench.equal(engine.read(activity, "ground"), true, "ground")
    end },
    { "a member raised at the shrine recovers its gear and then makes ready with its ground kept", function()
        local activity = hunting("floor")
        engine.settle(activity)
        engine.fact(activity, "dead", true)
        engine.settle(activity)
        bench.equal(engine.node(activity), "revive/shrine", "fallen")
        engine.fact(activity, "dead", false)
        engine.fact(activity, "place", "outside")
        engine.fact(activity, "bare", true)
        engine.settle(activity)
        bench.equal(engine.node(activity), "recover/equip", "bare")
        engine.fact(activity, "bare", false)
        engine.settle(activity)
        bench.equal(engine.node(activity), "hunt/ready/muster", "ready")
    end },
    { "the ground released by the end of the lap or a broken crew sends the bot to choose", function()
        local activity = hunting("outside")
        engine.settle(activity)
        engine.fact(activity, "ground", false)
        engine.settle(activity)
        bench.equal(engine.node(activity), "choose", "node")
    end },
    { "a fact changed on entering a node is settled in the same call", function()
        local activity = engine.activity(tree)
        engine.fact(activity, "place", "outside")
        local walked = {}
        local rounds = engine.settle(activity, function(to)
            table.insert(walked, to)
            if to == "choose" then
                engine.fact(activity, "ground", true)
            end
        end)
        bench.equal(rounds, 2, "rounds")
        bench.equal(table.concat(walked, " "), "choose hunt/ready/muster", "walk")
    end },
    { "facts that push the node back and forth stop at the size of the tree and say so", function()
        local activity = engine.activity(tree)
        engine.fact(activity, "place", "outside")
        local rounds, stable = engine.settle(activity, function(to)
            engine.fact(activity, "ground", to == "choose")
        end)
        bench.equal(stable, false, "stable")
        bench.equal(rounds, 19, "rounds")
    end },
    { "a branch none of whose children holds is reported as not a leaf", function()
        local activity = hunting("floor")
        engine.fact(activity, "swept", true)
        engine.fact(activity, "onward", false)
        engine.settle(activity)
        local path, leaf = engine.node(activity)
        bench.equal(path, "hunt/field", "path")
        bench.equal(leaf, false, "leaf")
    end },
    { "a crew member on the floor is noted once per change and not again while nothing changes", function()
        local lines      = {}
        local tell       = watch.tell
        watch.tell       = function(line) table.insert(lines, line) end
        watch.kept["me"] = nil
        local crew       = bench.crew()
        bench.join(crew, "me", "warrior4", 10, 10)
        local me = crew.members["me"]
        watch.floor("me", crew, me, false)
        watch.floor("me", crew, me, false)
        bench.mob(crew, 1, 12, 10)
        watch.floor("me", crew, me, false)
        crew.mobs = {}
        crew.onward = { map = 2 }
        watch.floor("me", crew, me, true)
        me.dead     = true
        crew.rising = { me = "healer" }
        watch.floor("me", crew, me, true)
        watch.tell = tell
        bench.equal(#lines, 3, "lines")
        bench.equal(lines[1], "[activity] bot=me - > hunt/field/fight by ground=true place=floor gathered=true from=crew", "first")
        bench.equal(lines[2], "[activity] bot=me hunt/field/fight > hunt/field/march by foes=false swept=true onward=true from=crew", "march")
        bench.equal(lines[3], "[activity] bot=me hunt/field/march > revive/await by dead=true raiser=true from=crew", "fallen")
    end },
    { "a crew on its way to the floor where a mate's things lie marches past the mobs instead of sweeping the floor", function()
        local lines = {}
        local tell  = watch.tell
        watch.tell  = function(line) table.insert(lines, line) end
        watch.kept  = {}
        local crew  = bench.crew()
        bench.join(crew, "me", "warrior4", 10, 10)
        local me = crew.members["me"]
        bench.mob(crew, 1, 12, 10)
        watch.floor("me", crew, me, false)
        crew.onward, crew.graves, crew.advance = { map = 2, target = 5 }, { [5] = true }, true
        watch.floor("me", crew, me, false)
        crew.graves, crew.advance = {}, false
        watch.floor("me", crew, me, false)
        watch.tell = tell
        bench.equal(#lines, 3, "lines")
        bench.equal(lines[2]:find("hunt/field/fight > hunt/field/march", 1, true) ~= nil, true, "marches on")
        bench.equal(lines[3]:find("hunt/field/march > hunt/field/fight", 1, true) ~= nil, true, "hunts again")
    end },
    { "a decision off the floor is noted with the old decision it came from", function()
        local lines      = {}
        local tell       = watch.tell
        watch.tell       = function(line) table.insert(lines, line) end
        watch.kept["me"] = nil
        watch.outside("me", { ground = true, place = "outside", short = true }, "from=PREPARE/SUPPLY")
        watch.outside("me", { place = "outside" }, "from=PREPARE/REST")
        watch.tell = tell
        bench.equal(lines[1], "[activity] bot=me - > hunt/ready/service by ground=true short=true place=outside from=PREPARE/SUPPLY", "service")
        bench.equal(lines[2], "[activity] bot=me hunt/ready/service > choose by ground=false short=false from=PREPARE/REST", "choose")
    end },
}
