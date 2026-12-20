local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 240000

cases.start(16, 103)
cases.money = 30000

test_suite {
    name      = "Crew Ring Test",
    bot_count = 1,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.roaming(ctx, { "rogue35" }, WATCH, true, true)
                end },
            },
        },
    },
}
