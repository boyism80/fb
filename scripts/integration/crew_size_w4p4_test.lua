local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Size W4P4 Test",
    bot_count = 5,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    ctx:bot(0):chat("/리스폰 1")
                    ctx:sleep(3000)
                    return cases.forced_hunt(ctx, { "warrior4", "poet4", "poet4b", "poet4", "poet4b" }, "흉노족4-", WATCH, 1489)
                end },
            },
        },
    },
}
