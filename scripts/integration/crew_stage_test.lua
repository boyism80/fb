local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 1200000
local NAMES = { "warrior35", "poet35", "rogue35", "poet35", "mage35", "warrior35", "poet35", "rogue35" }

cases.start(16, 103)
cases.money = 5000
cases.stock = {
    { name = "동동주", count = 1, uses = 200 },
}

test_suite {
    name      = "Crew Stage Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true)
        end,
    },
}
