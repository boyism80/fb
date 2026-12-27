local lib = require("integration.lib")
local script_step = require("integration.lib.script_step")

local SCRIPT = "test/integration"
local CHASER = "흑묘"
local RUNNER = "불여우"
local HP = 1000000

local function check(func, mob, message)
    return function(ctx)
        local pass, text = script_step.run_script(ctx:bot(0), SCRIPT, func, func, mob)
        if pass ~= true then
            log("fatal", string.format("Mob blind test: %s: %s", message, tostring(text)))
            return false
        end
        return true
    end
end

test_suite({
    name = "Mob Blind Test",
    bot_count = 1,

    on_initialize = function(ctx)
        lib.formation.arrange_in_line(ctx)
        ctx:bot(0):set_max_hp_mp(HP, HP)
    end,

    on_scenario_finished = function(ctx)
        script_step.run_script(ctx:bot(0), SCRIPT, "cleanup", "cleanup_end")
    end,

    scenarios = {
        check("verify_blind_character", CHASER, "a blind mob did not strike the character beside it"),
        check("verify_blind_summon", CHASER, "a blind mob did not strike the summon beside it"),
        check("verify_blind_bystander", RUNNER, "a blind mob with a far target did not strike the character beside it"),
        check("verify_sighted_bystander", RUNNER, "a mob that sees struck the character beside it instead of its target"),
        check("verify_blind_alone", CHASER, "a blind mob with nobody beside it did not wait for its sight"),
    },
})
