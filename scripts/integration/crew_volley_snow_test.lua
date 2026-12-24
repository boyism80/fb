local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000

cases.start(16, 103)

test_suite {
    name      = "Crew Volley Snow Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.volleys(ctx, { "warrior4", "poet4", "poet4b", "poet4", "poet4b" }, "설원지방1-", WATCH, 12242, { "포효검황", "혈겁만파" }, 2)
                end },
            },
        },
    },
}
