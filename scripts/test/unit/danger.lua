local bench  = require("test.bench")
local danger = require("crew.danger")

return {
    { "a tile beside a mob is hit at its next action", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now - 250 })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 10, 11), crew.now + 500, "beside")
    end },
    { "a mob that already waited a period can act now", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now - 2000 })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 11, 10), crew.now, "overdue")
    end },
    { "a chasing mob reaches a far tile one period per step", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 10, 14), crew.now + 750 + 3 * 750, "four tiles away")
    end },
    { "a mob chasing someone else only hits the tiles beside it", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now, aims = "other" })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 10, 14), math.huge, "far")
        bench.equal(danger.at(view, 10, 11), crew.now + 750, "beside")
    end },
    { "blows counts each mob once inside the window", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now })
        bench.mob(crew, 2, 10, 12, { acted = crew.now })
        bench.mob(crew, 3, 3, 3, { acted = crew.now, aims = "other" })
        local view = danger.view(crew, "me")
        bench.equal(danger.blows(view, 10, 11, crew.now, crew.now + 1000), 2, "two beside")
        bench.equal(danger.blows(view, 10, 11, crew.now, crew.now + 500), 0, "before they act")
    end },
    { "threat counts the mobs that aim at me within reach", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10)
        bench.mob(crew, 2, 10, 13)
        bench.mob(crew, 3, 11, 11, { aims = "other" })
        local view = danger.view(crew, "me")
        bench.equal(danger.threat(view, 10, 11, 2), 2, "threat")
    end },
}
