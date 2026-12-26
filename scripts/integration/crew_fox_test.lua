local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 240000
local PACES = 12

cases.start(16, 103)

test_suite {
    name      = "Crew Fox Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4" }, "부여여우굴", WATCH, 14, nil, nil, nil, nil, nil, PACES)
                end },
            },
        },
    },
}
