local cases = require("integration.scenarios.brain.state.cases")

cases.start(16, 103)

test_suite {
    name      = "Crew Fetch Test",
    bot_count = 4,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.fetched(ctx, { "warrior4", "poet4", "poet4b" }, 1489, "흑암사슴", 4, 14, 3, 40000)
                end },
            },
        },
    },
}
