local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 300000

cases.start(16, 103)

test_suite {
    name      = "Crew Bolt Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4", "poet4b" }, "선비족3-2()", WATCH, 756)
                end },
            },
        },
    },
}
