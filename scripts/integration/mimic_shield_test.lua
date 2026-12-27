local lib = require("integration.lib")
local qd  = require("integration.lib.quest_dialog")

local QUIVER_LOOK = 10000

local check = qd.check

local function fail(fmt, ...)
    log("fatal", "mimic_shield: " .. string.format(fmt, ...))
    return false
end

test_suite {
    name      = "Mimic Shield Test",
    bot_count = 1,

    on_initialize = function(ctx)
        lib.formation.arrange_in_line(ctx)
    end,

    on_scenario_finished = function(ctx)
        check(ctx:bot(0), "clear_mimic", "clear")
    end,

    scenarios = {
        function(ctx)
            local bot = ctx:bot(0)
            if check(bot, "set_mimic_shield", "set", QUIVER_LOOK) == false
                or check(bot, "verify_mimic_shield", "before", QUIVER_LOOK) == false then
                return fail("could not copy the quiver look")
            end

            if bot:logout() == false then
                return fail("logout")
            end
            if bot:login() == false then
                return fail("relogin")
            end

            if check(ctx:bot(0), "verify_mimic_shield", "after", QUIVER_LOOK) == false then
                return fail("the copied shield changed across relogin")
            end
            return true
        end,
    },
}
