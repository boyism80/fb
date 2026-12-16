local cases = require("integration.scenarios.brain.state.cases")

local WATCH = 1200000
local NAMES = {}
for _ = 1, 2 do
    for _, profile in ipairs(require("integration.scenarios.brain.state.chain")) do
        NAMES[#NAMES + 1] = profile.name
    end
end

cases.start(16, 103)

test_suite {
    name      = "Crew Chain Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true)
        end,
    },
}
