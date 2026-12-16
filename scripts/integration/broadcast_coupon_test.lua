local protocol     = require("integration.protocol")
local quest_dialog = require("integration.lib.quest_dialog")

local NPC    = "방송"
local COUPON = "방송쿠폰"

local function fail(message)
    log("fatal", "Broadcast coupon test: " .. message)
    return false
end

local function is_type(name)
    return function(p)
        return p.type == name
    end
end

local function open_input(bot)
    if quest_dialog.click(bot, NPC, is_type("normal")) == nil then
        return "the greeting did not open"
    end
    if quest_dialog.next_dialog(bot, is_type("input_ext")) == nil then
        return "the message input did not open"
    end
    return nil
end

local function prepare(bot)
    bot:clear_inventory()
    bot:create_item(COUPON, 1)
    return bot:has_item_by_name(COUPON)
end

test_suite {
    name      = "Broadcast Coupon Test",
    bot_count = 1,

    on_scenario_finished = function(ctx)
        local bot = ctx:bot(0)
        quest_dialog.close(bot)
        quest_dialog.remove_npc(bot)
        bot:clear_inventory()
    end,

    scenarios = {
        function(ctx)
            local bot = ctx:bot(0)
            if prepare(bot) == false then
                return fail("the coupon was not created")
            end

            local err = open_input(bot)
            if err ~= nil then
                return fail(err)
            end

            bot:send(protocol.dialog("INPUT_EX", 2, string.rep("가", 17), 0, 0, "", "NEXT"))
            ctx:sleep(500)
            if bot:has_item_by_name(COUPON) then
                return fail("a message of 34 CP949 bytes was refused")
            end
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            if prepare(bot) == false then
                return fail("the coupon was not created")
            end

            local err = open_input(bot)
            if err ~= nil then
                return fail(err)
            end

            bot:send(protocol.dialog("INPUT_EX", 2, string.rep("가", 18), 0, 0, "", "NEXT"))
            ctx:sleep(500)
            if bot:has_item_by_name(COUPON) == false then
                return fail("a message of 36 CP949 bytes used the coupon")
            end
            return true
        end,
    },
}
