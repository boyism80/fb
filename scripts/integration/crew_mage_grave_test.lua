local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000

cases.start(16, 103)

test_suite {
    name      = "Crew Mage Grave Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "mage99", "mage99b" }, "부여비밀세작의집", WATCH, 14, nil, nil, nil, { { "동동주" }, { "동동주" } }, { index = 2 })
                end },
            },
        },
    },
}
