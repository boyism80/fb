local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000

cases.start(16, 103)

test_suite {
    name      = "Crew Volley 4 Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.volleys(ctx, { "warrior4", "poet4", "poet4b", "poet4", "poet4b" }, "흉노족4-", WATCH, 1553, { "포효검황", "혈겁만파" })
                end },
            },
        },
    },
}
