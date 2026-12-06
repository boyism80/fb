local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Spy Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior99", "poet99" }, "부여비밀세작의집", WATCH, 14, nil, nil, nil, { { "동동주" }, { "동동주" } })
                end },
            },
        },
    },
}
