local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 1200000
local NAMES = { "warrior45", "warrior45", "poet50", "poet50", "rogue50pre", "rogue50pre", "mage60", "mage60" }

cases.start(16, 103)
cases.money = 8000
cases.stock = {
    { name = "동동주", count = 1, uses = 200 },
}

test_suite {
    name      = "Crew Band50 Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true)
        end,
    },
}
