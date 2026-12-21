local lib = require("integration.lib")

local SCRIPT = "test/integration"
local MOBS = 2000
local IDLE_MS = 30000
local BUSY_MS = 60000

local function run(bot, func, step, ...)
    return lib.script_step.run_script(bot, SCRIPT, func, step, ...)
end

test_suite {
    name      = "Actor Bench",
    bot_count = 1,

    on_initialize = function(ctx)
        local bot = ctx:bot(0)
        lib.formation.arrange_in_line(ctx)
        bot:set_max_hp_mp(1000000, 1000000)
    end,

    scenarios = {
        function(ctx)
            local bot = ctx:bot(0)
            if run(bot, "actor_bench_enter", "bench_enter") == false then
                return false
            end
            log("info", "BENCH IDLE START")
            bot:sleep(IDLE_MS)
            log("info", "BENCH IDLE END")
            if run(bot, "actor_bench_spawn", "bench_spawn", MOBS) == false then
                return false
            end
            log("info", "BENCH BUSY START")
            bot:sleep(BUSY_MS)
            log("info", "BENCH BUSY END")
            run(bot, "cleanup", "bench_cleanup")
            return true
        end,
    },
}
