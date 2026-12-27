local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Size WP BY Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior63", "poet63" }, "부여인형굴", WATCH, 139, nil, nil, { { "동동주" }, { "동동주" } })
                end },
            },
        },
    },
}
