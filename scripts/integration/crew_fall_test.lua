local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 90000

cases.start(16, 103)

test_suite {
    name      = "Crew Fall Test",
    bot_count = 4,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.arena(ctx, { "warrior4", "poet4", "poet4b" }, 1489, "흉노평민", 5, WATCH, "always", nil, { index = 1, at = 15000 })
                end },
            },
        },
    },
}
