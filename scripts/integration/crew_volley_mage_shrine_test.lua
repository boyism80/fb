local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000

cases.start(16, 103)

test_suite {
    name      = "Crew Volley Mage Shrine Test",
    bot_count = 1,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.volleys(ctx, { "mage4" }, "일본신전", WATCH, 1966, { "지폭지술", "폭류유성" })
                end },
            },
        },
    },
}
