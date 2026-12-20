local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 420000

cases.start(16, 103)

test_suite {
    name      = "Crew Ghost Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "mage60", "mage60" }, "부여유령굴", WATCH, 14)
                end },
            },
        },
    },
}
