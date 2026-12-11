local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Mixed Dry Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "rogue4", "monk", "monkb" }, "흉노족2-", WATCH, 1489)
                end },
            },
        },
    },
}
