local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Mage House Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "mage99", "mage99b" }, "국내성흉가", WATCH, 22, nil, nil, nil, { { "동동주" }, { "동동주" } })
                end },
            },
        },
    },
}
