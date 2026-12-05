local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 90000

cases.start(16, 103)

test_suite {
    name      = "Crew Onward Test",
    bot_count = 4,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.arena(ctx, { "warrior4", "poet4", "poet4b" }, 1575, "흉노평민", 3, WATCH, nil, "흉노족5-", nil, true)
                end },
            },
        },
    },
}
