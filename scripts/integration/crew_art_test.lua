local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 1500000

test_suite {
    name      = "Crew Art Test",
    bot_count = 1,

    scenarios = {
        function(ctx)
            return cases.tutoring(ctx, WATCH, 2110, true)
        end,
    },
}
