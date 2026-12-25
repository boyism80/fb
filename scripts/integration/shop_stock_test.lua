local lib      = require("integration.lib")
local resp     = require("integration.response")
local protocol = require("integration.protocol")

local SELLER        = "백삼"
local LIMITED       = "철단도"
local UNLIMITED     = "노란시약"
local STOCK         = 10
local RESTOCK       = "06:00:00"
local FIRST_BUYS    = 9
local MONEY         = 100000
local CLOCK_WAIT_MS = 1500
local RACE_WAIT_MS  = 3000

local g_npc = nil

local function fail(fmt, ...)
    log("fatal", "shop_stock: " .. string.format(fmt, ...))
    return false
end

local function ask(bot, message)
    local packet = bot:request(resp.chat, protocol.chat(false, message), function(p)
        return p.oid == g_npc.oid
    end)
    return packet and packet.text or ""
end

local function said(line, key, ...)
    return string.find(line, text(key, ...), 1, true) ~= nil
end

local function forward(ctx, bot)
    bot:chat("/시간가속 " .. RESTOCK)
    ctx:sleep(CLOCK_WAIT_MS)
end

test_suite {
    name      = "Shop Stock Test",
    bot_count = 2,

    on_initialize = function(ctx)
        lib.formation.arrange_in_line(ctx)
        local bot = ctx:bot(0)
        bot:direction("BOTTOM")
        bot:move("BOTTOM")
        g_npc = bot:create_npc(SELLER)
        bot:move("TOP")
        bot:direction("BOTTOM")
    end,

    on_scenario_finished = function(ctx)
        local bot = ctx:bot(0)
        bot:chat("/현재시간초기화")
        ctx:sleep(CLOCK_WAIT_MS)
        bot:chat("/엔피씨제거")
    end,

    scenarios = {
        function(ctx)
            local first, second = ctx:bot(0), ctx:bot(1)
            first:money(MONEY)
            ask(first, LIMITED .. " 줘")
            local owned = first:item_count(LIMITED)
            forward(ctx, first)

            first:money(0)
            local line = ask(first, LIMITED .. " 줘")
            if said(line, "SCRIPT_LIB_NPC_B89A5CCB") == false then
                return fail("a buyer without money heard '%s'", line)
            end

            first:money(MONEY)
            second:money(MONEY)
            for count = 1, FIRST_BUYS do
                ask(first, LIMITED .. " 줘")
                if first:item_count(LIMITED) ~= owned + count then
                    return fail("holds %d after buying %d", first:item_count(LIMITED) - owned, count)
                end
            end

            line = ask(first, LIMITED .. " 언제 들어오니")
            if said(line, "SCRIPT_LIB_NPC_IN_STOCK", LIMITED) == false then
                return fail("one left but the shop said '%s'", line)
            end

            first:send(protocol.chat(false, LIMITED .. " 줘"))
            second:send(protocol.chat(false, LIMITED .. " 줘"))
            ctx:sleep(RACE_WAIT_MS)
            local sold = first:item_count(LIMITED) + second:item_count(LIMITED) - owned
            if sold ~= STOCK then
                return fail("sold %d of %d when two bought the last one", sold, STOCK)
            end

            local money = second:money()
            line = ask(second, LIMITED .. " 줘")
            if said(line, "SCRIPT_LIB_NPC_SOLD_OUT", LIMITED) == false or second:money() ~= money then
                return fail("sold out but the shop said '%s'", line)
            end

            line = ask(second, LIMITED .. " 언제 들어오니")
            if said(line, "SCRIPT_LIB_NPC_IN_STOCK", LIMITED) or string.find(line, "뒤에 들어옵니다", 1, true) == nil then
                return fail("sold out but the restock answer was '%s'", line)
            end

            ask(second, UNLIMITED .. " 줘")
            if second:item_count(UNLIMITED) < 1 then
                return fail("an unlimited item was not sold")
            end

            local held = second:item_count(LIMITED)
            forward(ctx, first)
            ask(second, LIMITED .. " 줘")
            if second:item_count(LIMITED) ~= held + 1 then
                return fail("not restocked after %s", RESTOCK)
            end
            return true
        end,
    },
}
