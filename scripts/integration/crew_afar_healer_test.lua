local cases = require("integration.scenarios.brain.state.cases")

local FORM = 120000

cases.start(16, 103)

test_suite {
    name      = "Crew Afar Healer Test",
    bot_count = 1,

    scenarios = {
        function(ctx)
            return cases.afar(ctx, "poet4", FORM)
        end,
    },
}
