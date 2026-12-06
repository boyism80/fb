local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Pig Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior35", "poet35" }, "개주돼지굴", WATCH, 6341, nil, nil, nil, { { "동동주" }, { "동동주" } })
                end },
            },
        },
    },
}
