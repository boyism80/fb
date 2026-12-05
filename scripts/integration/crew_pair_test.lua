local cases = require("integration.scenarios.brain.state.cases")

local FORM = 120000

cases.start(16, 103)

test_suite {
    name      = "Crew Pair Test",
    bot_count = 2,

    scenarios = {
        function(ctx)
            return cases.pairing(ctx, { "warrior4", "poet4" }, FORM)
        end,
    },
}
