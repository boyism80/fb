local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 360000

cases.start(16, 103)

test_suite {
    name      = "Crew Size WW Test",
    bot_count = 2,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    ctx:bot(0):chat("/리스폰 1")
                    ctx:sleep(3000)
                    return cases.forced_hunt(ctx, { "warrior63pre", "warrior63pre" }, "부여인형굴", WATCH, 139, nil, nil, { { "동동주" }, { "동동주" } })
                end },
            },
        },
    },
}
