local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 60000

cases.start(16, 103)

test_suite {
    name      = "Crew Arena Five Test",
    bot_count = 6,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.arena(ctx, { "warrior4", "poet4", "poet4b", "poet4", "poet4b" }, 1489, "흉노평민", 10, WATCH, "always")
                end },
            },
        },
    },
}
