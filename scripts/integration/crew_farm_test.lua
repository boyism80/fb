local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 1200000
local NAMES = { "rogue50pre", "poet50", "warrior63pre", "poet63" }

cases.start(16, 103)
cases.money = 8000
cases.stock = {
    { name = "동동주", count = 1, uses = 200 },
}

test_suite {
    name      = "Crew Farm Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true)
        end,
    },
}
