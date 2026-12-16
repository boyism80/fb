local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000
local NAMES = { "chain27_poet11", "chain26_mage12" }

cases.start(16, 103)

test_suite {
    name      = "Crew Stall Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true, "동부여곰굴")
        end,
    },
}
