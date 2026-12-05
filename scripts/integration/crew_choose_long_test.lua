local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 720000

cases.start(16, 103)

test_suite {
    name      = "Crew Choose Long Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4", "poet4b" }, "천상계제이계", WATCH, 1489, nil, true)
                end },
            },
        },
    },
}
