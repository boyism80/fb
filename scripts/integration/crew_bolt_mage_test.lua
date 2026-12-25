local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 300000

cases.start(16, 103)

test_suite {
    name      = "Crew Bolt Mage Test",
    bot_count = 1,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "mage4" }, "선비족1-2()", WATCH, 697)
                end },
            },
        },
    },
}
