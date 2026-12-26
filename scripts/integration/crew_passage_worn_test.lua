local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 900000

cases.start(16, 103)
cases.stock = {
    { name = "노란비서", count = 5 },
    { name = "동동주", count = 1, uses = 200 },
    { name = "마법의시약", count = 20 },
    { name = "팔과탕", count = 20 },
}

test_suite {
    name      = "Crew Passage Worn Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.crossing(ctx, { "warrior4", "poet4" }, "부여흉가0-", WATCH, 17, nil, true)
                end },
            },
        },
    },
}
