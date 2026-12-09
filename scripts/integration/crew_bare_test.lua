local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 300000

cases.start(16, 103)

test_suite {
    name      = "Crew Bare Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.arena(ctx, { "warrior63", "poet63" }, 139, "목각인형", 3, WATCH, nil, "부여인형굴", { index = 1, at = 30000 })
                end },
            },
        },
    },
}
