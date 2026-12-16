local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 1200000
local NAMES = { "warrior35", "warrior35", "poet35", "poet35", "rogue35", "rogue35", "mage35", "mage35" }

cases.start(16, 103)
cases.money = 8000
cases.stock = {
    { name = "동동주", count = 1, uses = 200 },
}

test_suite {
    name      = "Crew Band35 Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true)
        end,
    },
}
