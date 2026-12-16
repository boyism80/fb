local cases = require("integration.scenarios.brain.state.cases")

local WATCH    = 1200000
local PROFILES = require("integration.scenarios.brain.state.chain")
local NAMES    = {}
for index = 1, math.min(1 + 7, #PROFILES) do
    NAMES[#NAMES + 1] = PROFILES[index].name
end

cases.start(16, 103)

test_suite {
    name      = "Crew Chain Test 3",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true)
        end,
    },
}
