local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 330000
local AFTER = 170000
local AWAY  = 30000

cases.start(16, 103)

test_suite {
    name      = "Crew Away Test",
    bot_count = 3,

    scenarios = {
        {
            parallel = {
                [0] = { function(ctx)
                    return cases.forced_hunt(ctx, { "mage4", "mage4b" }, "흉노족2-", WATCH, 1489)
                end },
                [2] = { function(ctx)
                    ctx:sleep(AFTER)
                    log("debug", string.format("[crew:away] drop bot=%s away=%d", ctx:bot(0):name(), AWAY))
                    ctx:bot(0):drop(AWAY)
                    return true
                end },
            },
        },
    },
}
