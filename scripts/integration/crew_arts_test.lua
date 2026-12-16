local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 90000

cases.start(16, 103)

local function judged(name)
    return function(ctx)
        return cases.roaming(ctx, { name }, WATCH, true, true)
    end
end

test_suite {
    name      = "Crew Arts Test",
    bot_count = 1,

    scenarios = {
        judged("warrior8bare"),
        judged("rogue8bare"),
        judged("poet8bare"),
        judged("mage8bare"),
    },
}
