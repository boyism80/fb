local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000
local NAMES = { "chain25_poet2", "chain26_mage12" }

cases.start(16, 103)

test_suite {
    name      = "Crew Stall Rat Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true, "졸본쥐굴")
        end,
    },
}
