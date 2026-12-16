local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 240000

cases.start(16, 103)

test_suite {
    name      = "Crew Solo Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.roaming(ctx, { "mage35", "warrior5" }, WATCH, true)
                end },
            },
        },
    },
}
