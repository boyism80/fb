local lib      = require("integration.lib")
local resp     = require("integration.response")
local protocol = require("integration.protocol")

-- Merchants never stand on instance maps, so this suite uses an open field of a real map.
local MAP    = "부여성"
local OWNERS = { [0] = { x = 107, y = 11 }, [1] = { x = 113, y = 11 } }
local BUYER  = { x = 110, y = 11 }

local ITEM       = "도토리"
local LISTED     = 100
local BOUGHT     = 40
local PRICE      = 100
local FEE_RATE   = 0.05
local BUYER_CASH = 10000

local FILL     = 0
local ADD      = 0
local WITHDRAW = 1
local REPRICE  = 2
local DISMISS  = 4

local TIMEOUT = 10000

local tokens = {}

local function fail(format, ...)
    log("fatal", "hired_merchant_test FAILED: " .. string.format(format, ...))
    return false
end

local function money(sold)
    return sold * PRICE - math.floor(sold * PRICE * FEE_RATE)
end

local function click(bot, token, expected)
    return bot:request_dialog(protocol.click(token), function(packet)
        return packet.type == expected
    end)
end

local function choose(bot, option, expected)
    return bot:request_dialog(protocol.dialog("PURSUIT", 0, "", 0, 0, option), function(packet)
        return packet.type == expected
    end)
end

local function say(bot, option)
    return bot:request_dialog_ext(protocol.dialog("PURSUIT", 0, "", 0, 0, option), function(packet)
        return packet.type == "normal"
    end)
end

local function input(bot, text, expected)
    local ask = expected == "normal" and bot.request_dialog_ext or bot.request_dialog
    return ask(bot, protocol.dialog("INPUT", 0, tostring(text), 0, 0, "", "NEXT"), function(packet)
        return packet.type == expected
    end)
end

local function close(bot)
    bot:send(protocol.click(0xFFFFFFFD))
end

local function window(bot, request, predicate)
    return bot:request(resp.hired_merchant, request, function(packet)
        return packet.kind == FILL and (predicate == nil or predicate(packet))
    end, TIMEOUT) or nil
end

local function hire(ctx, index)
    local spot = OWNERS[index]
    local bot  = ctx:bot(index)
    local oid  = nil
    bot:request(resp.update, protocol.chat(false, "/고용상인생성"), function(packet)
        for _, object in ipairs(packet.objects_data) do
            if object.x == spot.x and object.y == spot.y + 1 then
                oid = object.oid
            end
        end
        return oid ~= nil
    end, TIMEOUT)
    if oid == nil then
        return fail("bot %d did not see its merchant: %s", index, table.concat(bot:take_messages(), " / "))
    end
    tokens[index] = oid
    return true
end

local function row(packet)
    for _, label in ipairs(packet ~= nil and packet.menu_menus or {}) do
        if label:find(ITEM, 1, true) ~= nil then
            return label
        end
    end
    return nil
end

local function buy(ctx, token)
    local bot   = ctx:bot(2)
    local label = row(click(bot, token, "pursuit"))
    if label == nil then
        return fail("the buyer saw nothing for sale")
    end
    if choose(bot, label, "input") == nil or input(bot, BOUGHT, "pursuit") == nil then
        return fail("the buyer could not choose a count")
    end
    local before = bot:money()
    local done   = say(bot, "예")
    if done == nil or done.message:find("감사합니다", 1, true) == nil then
        return fail("purchase answered %s", tostring(done ~= nil and done.message))
    end
    close(bot)
    if lib.wait.state(bot, resp.update_internal, function() return bot:money() == before - BOUGHT * PRICE end, TIMEOUT) == false then
        return fail("the buyer has %d, had %d", bot:money(), before)
    end
    return true
end

local function dismiss_by_dialog(bot, token)
    if click(bot, token, "pursuit") == nil or choose(bot, "철거", "pursuit") == nil then
        return false
    end
    return bot:request(resp.message, protocol.dialog("PURSUIT", 0, "", 0, 0, "예"), function(packet)
        return packet.text ~= nil and packet.text:find("철거했습니다", 1, true) ~= nil
    end, TIMEOUT) and true or false
end

local function reset(ctx, index)
    local bot = ctx:bot(index)
    bot:clear_inventory()
    bot:money(0)
end

test_suite({
    name    = "Hired Merchant Test",
    clients = { "651:new", 550, "651" },

    on_initialize = function(ctx)
        for index, spot in pairs({ [0] = OWNERS[0], [1] = OWNERS[1], [2] = BUYER }) do
            reset(ctx, index)
            ctx:bot(index):map_move(MAP, spot.x, spot.y)
            ctx:bot(index):direction("BOTTOM")
        end
        ctx:bot(0):create_item(ITEM, LISTED)
        ctx:bot(1):create_item(ITEM, LISTED)
        ctx:bot(2):money(BUYER_CASH)
    end,

    -- A merchant left behind by a failure would block its spot for a week.
    on_scenario_finished = function(ctx)
        if tokens[0] ~= nil then
            ctx:bot(0):send(protocol.hired_merchant_action(tokens[0], DISMISS, 0, 0))
        end
        if tokens[1] ~= nil then
            close(ctx:bot(1))
            dismiss_by_dialog(ctx:bot(1), tokens[1])
        end
        tokens = {}
    end,

    scenarios = {
        -- The owner on the new screen of 6.51 manages by the window, an older client buys by dialogs.
        function(ctx)
            if hire(ctx, 0) == false then
                return false
            end

            local bot    = ctx:bot(0)
            local token  = tokens[0]
            local opened = window(bot, protocol.click(token))
            if opened == nil or opened.token ~= token or opened.money ~= 0 or opened.cells == 0 or opened.expires ~= true then
                return fail("the window did not open")
            end

            local slot = bot:item_slot(ITEM)
            if window(bot, protocol.hired_merchant_action(token, ADD, slot + 1, LISTED)) == nil or bot:item_count(ITEM) ~= 0 then
                return fail("the item was not listed, %d left", bot:item_count(ITEM))
            end

            local empty = ctx:bot(2):request_dialog_ext(protocol.click(token), function(packet)
                return packet.type == "normal"
            end)
            if empty == nil or empty.message:find("파는 물건이 없습니다", 1, true) == nil then
                return fail("an item without a price is for sale")
            end
            close(ctx:bot(2))

            window(bot, protocol.hired_merchant_action(token, REPRICE, 1, PRICE))
            if buy(ctx, token) == false then
                return false
            end

            local paid = window(bot, protocol.click(token), function(packet) return packet.money == money(BOUGHT) end)
            if paid == nil then
                return fail("the window does not show %d", money(BOUGHT))
            end

            local emptied = window(bot, protocol.hired_merchant_action(token, WITHDRAW, 0, money(BOUGHT)), function(packet) return packet.money == 0 end)
            if emptied == nil then
                return fail("the money was not withdrawn")
            end

            bot:send(protocol.hired_merchant_action(token, DISMISS, 0, 0))
            tokens[0] = nil
            return true
        end,

        -- An owner whose client has no window gets the same work by dialogs.
        function(ctx)
            if hire(ctx, 1) == false then
                return false
            end

            local bot   = ctx:bot(1)
            local token = tokens[1]
            if click(bot, token, "pursuit") == nil or choose(bot, "물건 맡기기", "slot") == nil then
                return fail("the owner menu did not open")
            end

            local asked = bot:request_dialog(protocol.dialog("SLOT", 0, "", bot:item_slot(ITEM) + 1, 0, "", "NEXT"), function(packet)
                return packet.type == "input"
            end)
            if asked == nil or input(bot, LISTED, "input") == nil then
                return fail("the owner was not asked for a count and a price")
            end

            local listed = input(bot, PRICE, "normal")
            if listed == nil or listed.message:find("물건을 맡겼습니다", 1, true) == nil then
                return fail("listing answered %s", tostring(listed ~= nil and listed.message))
            end
            close(bot)

            if buy(ctx, token) == false then
                return false
            end

            local menu = click(bot, token, "pursuit")
            if menu == nil or menu.message:find(string.format("판매 대금 %d전", money(BOUGHT)), 1, true) == nil then
                return fail("the owner menu says %s", tostring(menu ~= nil and menu.message))
            end

            close(bot)

            if dismiss_by_dialog(bot, token) == false then
                return fail("the merchant was not dismissed")
            end
            tokens[1] = nil
            return true
        end,
    },
})
