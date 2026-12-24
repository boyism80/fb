local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000

cases.start(16, 103)

test_suite {
    name      = "Crew Volley Shrine Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.volleys(ctx, { "warrior4", "poet4", "poet4b", "poet4", "poet4b" }, "일본신전", WATCH, 1966, { "포효검황", "혈겁만파" })
                end },
            },
        },
    },
}
