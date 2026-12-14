local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 120000

cases.start(16, 103)

test_suite {
    name      = "Crew Choose Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4", "poet4b" }, nil, WATCH, 1489, nil, true)
                end },
            },
        },
    },
}
