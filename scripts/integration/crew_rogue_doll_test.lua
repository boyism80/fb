local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Rogue Doll Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "rogue63", "poet63" }, "국내인형굴", WATCH, 457, nil, nil, nil, { { "동동주" }, { "동동주" } })
                end },
            },
        },
    },
}
