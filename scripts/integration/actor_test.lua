local lib      = require("integration.lib")
local protocol = require("integration.protocol")
local qd       = require("integration.lib.quest_dialog")

local SCRIPT = "test/integration"
local BOSS = "파괴왕"
local BOSS_ITEMS = "i=해골왕의뼈=1,유성지의보패=1,불의수정=1,하선녀의실타래=1"
local SETTLE_MS = 4000

local function progress(bot, message)
    log("debug", message)
    bot:chat("=== " .. message .. " ===")
end

local function run(bot, func, step, ...)
    return lib.script_step.run_script(bot, SCRIPT, func, step, ...)
end

local function detail(text, step)
    return (text or ""):match("CL:PASS:" .. step .. " (.*)$")
end

local function fail(bot, message)
    progress(bot, "FAILED: " .. message)
    return false
end

test_suite {
    name      = "Actor Cell Test",
    bot_count = 1,

    on_initialize = function(ctx)
        local bot = ctx:bot(0)
        lib.formation.arrange_in_line(ctx)
        bot:set_max_hp_mp(1000000, 1000000)
        bot:level(10)
        progress(bot, "ACTOR TEST INITIALIZED")
    end,

    on_scenario_started = function(ctx)
        run(ctx:bot(0), "cleanup", "cleanup_start")
    end,

    on_scenario_finished = function(ctx)
        run(ctx:bot(0), "cleanup", "cleanup_end")
    end,

    scenarios = {
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO A: boss appears after its NPC is destroyed")
            if run(bot, "set_state", "boss_items", "clear;" .. BOSS_ITEMS) == false then
                return fail(bot, "boss items")
            end
            bot:direction("BOTTOM")
            bot:move("BOTTOM")
            local oid = bot:create_npc(BOSS).oid
            bot:move("TOP")
            local list = bot:request_dialog_ext(protocol.click(oid), qd.is_list)
            if list == nil or qd.choose(bot, list, list.list_lists[1]) == false then
                return fail(bot, "boss dialog")
            end
            bot:sleep(1000)
            if run(bot, "actor_count_named", "boss", BOSS, "1") == false then
                return fail(bot, "boss did not appear")
            end
            progress(bot, "SCENARIO A PASSED")
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO B: script reads the target after the last hit")
            if run(bot, "actor_last_hit", "last_hit") == false then
                return fail(bot, "last hit")
            end
            progress(bot, "SCENARIO B PASSED")
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO C: instance mobs and NPCs come back after recreation")
            for round = 1, 2 do
                if run(bot, "actor_instance_open", "instance_open") == false then
                    return fail(bot, "instance open " .. round)
                end
                bot:sleep(SETTLE_MS)
                if run(bot, "actor_instance_close", "instance_close") == false then
                    return fail(bot, "instance spawns " .. round)
                end
            end
            progress(bot, "SCENARIO C PASSED")
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO D: owner changes map while its summon kills")
            local pass, text = run(bot, "actor_summon_kill", "summon_kill")
            if pass == false then
                return fail(bot, "summon kill")
            end
            bot:sleep(SETTLE_MS)
            if run(bot, "actor_summon_check", "summon_check", detail(text, "summon_kill")) == false then
                return fail(bot, "owner reward")
            end
            progress(bot, "SCENARIO D PASSED")
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO E: mob moved to another executor keeps acting")
            local pass, text = run(bot, "actor_mob_move", "mob_move")
            if pass == false then
                return fail(bot, "mob move")
            end
            local walker, frozen, x, y = (detail(text, "mob_move") or ""):match("^(%d+) (%d+) (%d+) (%d+)$")
            bot:sleep(SETTLE_MS)
            if run(bot, "actor_mob_check", "mob_check", walker, frozen, x, y) == false then
                return fail(bot, "mob after move")
            end
            progress(bot, "SCENARIO E PASSED")
            return true
        end,
    },
}
