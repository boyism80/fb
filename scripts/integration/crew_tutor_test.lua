local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 900000

test_suite {
    name      = "Crew Tutor Test",
    bot_count = 1,

    scenarios = {
        function(ctx)
            return cases.tutoring(ctx, WATCH)
        end,
    },
}
