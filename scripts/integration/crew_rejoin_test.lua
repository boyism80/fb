local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 60000

cases.start(16, 103)

test_suite {
    name      = "Crew Rejoin Test",
    bot_count = 4,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.rejoined(ctx, { "warrior4", "poet4", "poet4b" }, "흉노족5-", 1574, 2, 4, WATCH)
                end },
            },
        },
    },
}
