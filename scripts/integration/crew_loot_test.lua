local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 60000

cases.start(16, 103)

test_suite {
    name      = "Crew Loot Test",
    bot_count = 4,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.arena(ctx, { "warrior4", "poet4", "poet4b" }, 1489, "흉노평민", 5, WATCH, "always", nil, nil, nil, "호박")
                end },
            },
        },
    },
}
