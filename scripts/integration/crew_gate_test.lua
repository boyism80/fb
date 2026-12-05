local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 180000

cases.start(16, 103)

test_suite {
    name      = "Crew Gate Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.gathering(ctx, { "warrior4", "poet4", "poet4b" }, 1575, "흉노족5-", WATCH)
                end },
            },
        },
    },
}
