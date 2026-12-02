local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 600000
local FORM  = 480000

cases.start(16, 103)

test_suite {
    name      = "Brain High Fourth Warrior Four Poets Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4", "poet4b", "poet4", "poet4b" }, "흉노족5-", WATCH, 1489)
                end },
            },
        },
    },
}
