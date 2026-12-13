local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 480000

cases.start(16, 103)

test_suite {
    name      = "Crew Roam Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.roaming(ctx, { "warrior63", "poet63", "warrior4", "poet4", "poet4b" }, WATCH)
                end },
            },
        },
    },
}
