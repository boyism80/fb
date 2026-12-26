local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000
local PACES = 12

cases.start(16, 103)

test_suite {
    name      = "Crew Pace Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4" }, nil, WATCH, 1489, nil, true, nil, nil, nil, PACES)
                end },
            },
        },
    },
}
