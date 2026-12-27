local cases = require("integration.scenarios.brain.state.cases")

cases.start(16, 103)

test_suite {
    name      = "Crew Wiped B Test",
    bot_count = 4,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.wiped(ctx, { "warrior4", "poet4", "poet4b" }, "선비족3-3()", 763, 820, 120000)
                end },
            },
        },
    },
}
