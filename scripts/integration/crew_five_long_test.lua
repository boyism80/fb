local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Five Long Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4", "poet4b", "poet4", "poet4b" }, "흉노족5-", WATCH, 1489)
                end },
            },
        },
    },
}
