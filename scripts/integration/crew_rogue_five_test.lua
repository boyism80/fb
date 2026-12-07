local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Rogue Five Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "rogue3", "poet4", "poet4b", "poet4", "poet4b" }, "흉노족4-", WATCH, 1489)
                end },
            },
        },
    },
}
