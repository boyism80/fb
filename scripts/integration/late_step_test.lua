local lib      = require("integration.lib")
local resp     = require("integration.response")
local protocol = require("integration.protocol")
local expect   = require("integration.lib.expect")

local OUTSIDE = "국내성"
local INSIDE  = "국내성장터"
local BEFORE  = { 16, 1 }
local DOOR    = { 16, 0 }
local ARRIVAL = { 21, 42 }

local LATE_STEPS = 5
local TIMEOUT    = 5000
local SETTLE     = 1000

local function fail(fmt, ...)
    log("fatal", "late_step: " .. string.format(fmt, ...))
    return false
end

local function stands(bot, name, at)
    local model = id2map(bot:map())
    local here  = bot:position()
    return model ~= nil and model:name() == name and here[1] == at[1] and here[2] == at[2]
end

local function where(bot)
    local model = id2map(bot:map())
    local here  = bot:position()
    return string.format("%s %.0f,%.0f", model and model:name() or "?", here[1], here[2])
end

local function outside(ctx)
    ctx:bot(0):map_move(OUTSIDE, BEFORE[1], BEFORE[2])
    return expect.within(ctx, TIMEOUT, function()
        return stands(ctx:bot(0), OUTSIDE, BEFORE)
    end)
end

local function inside(ctx)
    return expect.within(ctx, TIMEOUT, function()
        return stands(ctx:bot(0), INSIDE, ARRIVAL)
    end)
end

test_suite {
    name      = "Late Step Test",
    bot_count = 1,

    on_scenario_finished = function(ctx)
        lib.formation.arrange_in_line(ctx)
    end,

    scenarios = {
        function(ctx)
            if outside(ctx) == false then
                return fail("could not stand before the door, at %s", where(ctx:bot(0)))
            end

            ctx:bot(0):send(protocol.move("TOP", 0, BEFORE))
            if inside(ctx) == false then
                return fail("the door did not open the way, at %s", where(ctx:bot(0)))
            end

            local packet = ctx:bot(0):request(resp.map_config, protocol.move("BOTTOM", 1, ARRIVAL), function(p)
                return id2map(p.id):name() == OUTSIDE
            end, TIMEOUT)
            if type(packet) ~= "table" then
                return fail("a step sent from the arrival tile did not go back, at %s", where(ctx:bot(0)))
            end
            return true
        end,

        function(ctx)
            for late = 1, LATE_STEPS do
                if outside(ctx) == false then
                    return fail("%d late steps: could not stand before the door, at %s", late, where(ctx:bot(0)))
                end

                local bot = ctx:bot(0)
                bot:send(protocol.move("TOP", 0, BEFORE))
                for slot = 1, late - 1 do
                    bot:send(protocol.move("BOTTOM", slot, DOOR))
                end

                local entered = {}
                bot:request(resp.map_config, protocol.move("BOTTOM", late, DOOR), function(p)
                    entered[#entered + 1] = id2map(p.id):name()
                    return false
                end, SETTLE)

                if stands(ctx:bot(0), INSIDE, ARRIVAL) == false then
                    return fail("%d late steps: went through [%s] and ended at %s", late, table.concat(entered, " > "), where(ctx:bot(0)))
                end
            end
            return true
        end,
    },
}
