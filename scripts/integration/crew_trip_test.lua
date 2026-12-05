local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 120000

cases.start(16, 103)

test_suite {
    name      = "Crew Trip Test",
    bot_count = 1,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.tripper(ctx, 0, WATCH)
                end },
            },
        },
    },
}
