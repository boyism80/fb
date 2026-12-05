local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 120000

cases.start(16, 103)

test_suite {
    name      = "Crew Floor Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.arena(ctx, { "warrior4", "poet4", "poet4b" }, 1554, "흉노평민", 0, WATCH, "always")
                end },
            },
        },
    },
}
