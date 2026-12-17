local cases = require("integration.scenarios.brain.state.cases")

local WATCH    = 1200000
local PROFILES = require("integration.scenarios.brain.state.chain")
local NAMES    = {}
for _, index in ipairs({ 1, 7, 9, 15 }) do
    NAMES[#NAMES + 1] = PROFILES[index].name
end

cases.wear = 6
cases.start(16, 103)

test_suite {
    name      = "Crew Mend Test",
    bot_count = #NAMES,

    scenarios = {
        function(ctx)
            return cases.roaming(ctx, NAMES, WATCH, false, true)
        end,
    },
}
