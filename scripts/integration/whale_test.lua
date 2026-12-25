local script_step = require("integration.lib.script_step")

local SCRIPT = "test/integration"
local FIELD = 2389
local HP = 1000000
local WAVE = "해일"
local PATIENCE = 30000
local POLL = 300
local QUIET = 12000

local function fail(message)
    log("fatal", "Whale test: " .. message)
    return false
end

local function step(bot, name, ...)
    local pass, text = script_step.run_script(bot, SCRIPT, name, name, ...)
    if pass ~= true then
        return nil
    end
    return (text or ""):match("CL:PASS:" .. name .. " (%S+)") or ""
end

local function wait_struck(ctx, bots)
    local waited = 0
    while waited < PATIENCE do
        local struck = 0
        for _, bot in ipairs(bots) do
            if bot:hp() < HP then
                struck = struck + 1
            end
        end
        if struck == #bots then
            return true
        end
        ctx:sleep(POLL)
        waited = waited + POLL
    end
    return false
end

test_suite({
    name = "Whale Test",
    bot_count = 3,

    on_scenario_finished = function(ctx)
        step(ctx:bot(0), "whale_dismiss")
    end,

    scenarios = {
        function(ctx)
            local left, right, far = ctx:bot(0), ctx:bot(1), ctx:bot(2)
            local places = { { left, 0, 14 }, { right, 18, 23 }, { far, 9, 24 } }
            for _, place in ipairs(places) do
                place[1]:set_max_hp_mp(HP, HP)
                if step(place[1], "move_to_map", FIELD, place[2], place[3]) == nil then
                    return fail("cannot stand on the field")
                end
            end

            local oid = step(left, "whale_summon")
            if oid == nil then
                return fail("the whale did not appear")
            end
            if wait_struck(ctx, { left, right }) == false then
                return fail("the wave did not reach everyone in range")
            end
            if tonumber(step(left, "mob_skill_state", oid, WAVE)) == nil then
                return fail("the whale did not learn the wave")
            end
            if far:hp() ~= HP then
                return fail("the wave reached a bot out of range")
            end

            if step(left, "whale_dismiss") ~= "0" then
                return fail("something of the whale stayed")
            end
            local before = left:hp()
            ctx:sleep(QUIET)
            return left:hp() >= before or fail("the wave went on without the whale")
        end,
    },
})
