local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 480000

cases.start(16, 103)

test_suite {
    name      = "Crew Snake Test",
    bot_count = 1,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, { "warrior20art" }, WATCH, true, nil, "부여뱀굴")
        end,
    },
}
