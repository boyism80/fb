local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 300000

cases.start(16, 103)

test_suite {
    name      = "Crew Bolt Mages Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "mage4", "mage4b" }, "선비족2-2()", WATCH, 720)
                end },
            },
        },
    },
}
