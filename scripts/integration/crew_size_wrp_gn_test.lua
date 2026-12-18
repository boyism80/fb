local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Size WRP GN Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    ctx:bot(0):chat("/리스폰 1")
                    ctx:sleep(3000)
                    return cases.forced_hunt(ctx, { "warrior63", "rogue63", "poet63" }, "국내인형굴", WATCH, 457, nil, nil, { { "동동주" }, { "동동주" }, { "동동주" } })
                end },
            },
        },
    },
}
