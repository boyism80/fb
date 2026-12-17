local bench = require("test.bench")
local lap   = require("crew.lap")

local plan = { name = "ground", floors = { 1, 2, 3 } }

local function links(map)
    return ({ [1] = { 9, 2 }, [2] = { 1, 3 }, [3] = { 2 } })[map] or {}
end

return {
    { "the next floor in order is the one onward", function()
        bench.equal(lap.onward(plan, 1, nil), 2, "from the first")
        bench.equal(lap.onward(plan, 3, nil), 1, "from the last")
    end },
    { "a floor already left this lap is passed over", function()
        bench.equal(lap.onward(plan, 2, { name = "ground", map = 2, left = { [1] = 5 } }), 3, "onward")
        bench.equal(lap.onward(plan, 3, { name = "ground", map = 3, left = { [1] = 5, [2] = 9 } }), nil, "lap over")
    end },
    { "a floor no door inside the ground leads to is passed over", function()
        local apart = { name = "ground", floors = { 1, 2, 5, 3 } }
        local route = function(target)
            return lap.hop(links, apart.floors, 2, target)
        end
        bench.equal(lap.onward(apart, 2, { name = "ground", map = 2, left = { [1] = 5 } }, route), 3, "the next one a door leads to")
        bench.equal(lap.onward(apart, 2, { name = "ground", map = 2, left = { [1] = 5, [3] = 6 } }, route), nil, "lap over")
    end },
    { "a hunting floor between two floors of the ground is walked as one of them", function()
        local doors = { [1] = { 2 }, [2] = { 1, 8 }, [8] = { 2, 3, 9 }, [9] = { 8, 3 }, [3] = { 8 } }
        local ranks = { [1] = 10, [2] = 20, [3] = 20, [8] = 15, [9] = 5 }
        local reach = function(map)
            return doors[map] or {}
        end
        local found = lap.through(reach, { 1, 2, 3 }, function(map)
            return ranks[map]
        end)
        bench.equal(table.concat(found, ","), "1,2,8,3", "the passage joins the lap")
        ranks[8] = 30
        found    = lap.through(reach, { 1, 2, 3 }, function(map)
            return ranks[map]
        end)
        bench.equal(table.concat(found, ","), "1,2,3", "a passage that hits harder than the ground stays out")
        ranks[8] = nil
        found    = lap.through(reach, { 1, 2, 3 }, function(map)
            return ranks[map]
        end)
        bench.equal(table.concat(found, ","), "1,2,3", "a map that is no hunting floor stays out")
    end },
    { "hunting floors between the outside and the first floor are passed, not hunted", function()
        local doors = { [9] = { 5 }, [5] = { 9, 6 }, [6] = { 5, 1 }, [1] = { 6, 2 }, [2] = { 1 } }
        local ranks = { [5] = 10, [6] = 10, [1] = 20, [2] = 20 }
        local function reach(map)
            return doors[map] or {}
        end
        local function rank(map)
            return ranks[map]
        end
        bench.equal(table.concat(lap.approach(reach, { 1, 2 }, rank), ","), "5,6", "from the outside in")
        bench.equal(#lap.approach(reach, { 5, 6 }, rank), 0, "a first floor beside the outside needs none")
        ranks[6] = 30
        bench.equal(table.concat(lap.approach(reach, { 1, 2 }, rank), ","), "5,6", "a harder floor on the way is still only passed")
        local passing = lap.passing({ 5, 6, 1, 2 }, { [1] = true, [2] = true })
        bench.equal(passing[5] == true and passing[6] == true and passing[1] == nil, true, "only the floors before the ground's own")
    end },
    { "a floor still being walked to stays the one onward", function()
        bench.equal(lap.onward(plan, 2, { name = "ground", map = 3, left = { [3] = 1, [1] = 5 } }), 3, "onward")
    end },
    { "what was left on another ground does not count", function()
        bench.equal(lap.onward(plan, 1, { name = "other", map = 7, left = { [2] = 5 } }), 2, "onward")
    end },
    { "the gate is a map outside the ground with a door to its first floor", function()
        bench.equal(lap.gate(plan, 9, { 4, 1 }, nil), true, "beside the first floor")
        bench.equal(lap.gate(plan, 9, { 4, 2 }, nil), false, "beside another floor")
        bench.equal(lap.gate(plan, 1, { 9, 2 }, nil), false, "a floor of the ground")
    end },
    { "a hunting map is never the gate, and once the leader picked one no other map is", function()
        bench.equal(lap.gate(plan, 9, { 4, 1 }, nil, true), false, "a hunting map")
        local picked = { floors = plan.floors, gate = 8 }
        bench.equal(lap.gate(picked, 9, { 4, 1 }, nil, false), false, "not the picked one")
        bench.equal(lap.gate(picked, 8, { 1 }, nil, false), true, "the picked one")
    end },
    { "a map walked through on the way elsewhere is not the gate", function()
        bench.equal(lap.gate(plan, 9, { 4, 1 }, { 4 }), false, "heading away")
        bench.equal(lap.gate(plan, 9, { 4, 1 }, { 1 }), true, "heading in")
        bench.equal(lap.gate(plan, 9, { 4, 1 }, { 9 }), true, "walking on the gate")
    end },
    { "a map that is no floor of the ground has no floor onward", function()
        bench.equal(lap.onward(plan, 9, nil), nil, "onward")
    end },
    { "the first hop toward a floor two doors away stays inside the ground", function()
        bench.equal(lap.hop(links, plan.floors, 1, 3), 2, "hop")
        bench.equal(lap.hop(links, plan.floors, 3, 1), 2, "hop back")
        bench.equal(lap.hop(links, plan.floors, 1, 9), nil, "outside")
    end },
    { "leaving a floor records it with the floors left before", function()
        local leg = lap.leg(plan, 2, { name = "ground", map = 2, left = { [1] = 5 } }, 3, 9)
        bench.equal(leg.map, 3, "map")
        bench.equal(leg.left[1], 5, "kept")
        bench.equal(leg.left[2], 9, "added")
        bench.equal(lap.leg(plan, 2, { name = "other", map = 2, left = { [1] = 5 } }, 3, 9).left[1], nil, "other ground")
    end },
    { "the lead fixes the floors once its plan was made for the whole crew and keeps them when the plan changes", function()
        local early = { name = "cave", floors = { 1 }, team = 1 }
        local plan, keep = lap.course(early, nil, nil, true, false)
        bench.equal(plan, nil, "open while the crew is not whole")
        bench.equal(keep, nil, "nothing kept")
        local whole = { name = "cave", floors = { 1, 2, 3 }, team = 3 }
        plan, keep = lap.course(whole, nil, nil, true, true)
        bench.equal(table.concat(plan.floors, ","), "1,2,3", "fixed")
        local later = { name = "cave", floors = { 1, 2 }, team = 3 }
        local again, held = lap.course(later, keep, nil, true, true)
        bench.equal(again, keep, "kept plan")
        bench.equal(held, keep, "kept course")
    end },
    { "the lead drops the kept floors with the ground", function()
        local kept       = { name = "cave", floors = { 1, 2, 3 } }
        local plan, keep = lap.course(nil, kept, nil, true, true)
        bench.equal(plan, nil, "plan")
        bench.equal(keep, nil, "course")
        plan, keep = lap.course({ name = "moor", floors = { 7 }, team = 1 }, kept, nil, true, false)
        bench.equal(plan, nil, "other ground, crew not whole")
        bench.equal(keep, nil, "old course dropped")
    end },
    { "a member walks by the floors the lead posted and by none until it posts", function()
        local mine       = { name = "cave", floors = { 1 }, team = 2 }
        local plan, keep = lap.course(mine, nil, nil, false, true)
        bench.equal(plan, nil, "open")
        local posted = { name = "cave", floors = { 1, 2, 3 } }
        plan, keep   = lap.course(mine, nil, posted, false, false)
        bench.equal(plan, posted, "posted")
        bench.equal(keep, nil, "a member keeps nothing")
        plan = lap.course(mine, nil, { name = "moor", floors = { 7 } }, false, false)
        bench.equal(plan, nil, "another ground")
    end },
    { "a floor is as far from outside as the fewest doors to a map that is not hunted", function()
        local joined = { [1] = { 2 }, [2] = { 1, 3 }, [3] = { 2, 9 }, [9] = {}, [5] = { 5 } }
        local function links(map)
            return joined[map] or {}
        end
        local function outside(map)
            return map == 9
        end
        bench.equal(lap.far(links, 9, outside), 0, "outside itself")
        bench.equal(lap.far(links, 3, outside), 1, "one door")
        bench.equal(lap.far(links, 1, outside), 3, "three doors")
        bench.equal(lap.far(links, 5, outside), nil, "no way out")
    end },
}
