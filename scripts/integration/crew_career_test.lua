local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 1200000
local BOTS  = 24

test_suite {
    name      = "Crew Career Test",
    bot_count = BOTS,

    scenarios = {
        function(ctx)
            return cases.careers(ctx, BOTS, WATCH, 4)
        end,
    },
}
