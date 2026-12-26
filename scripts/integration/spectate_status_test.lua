local lib = require("integration.lib")
local protocol = require("integration.protocol")
local trade = require("integration.lib.trade")

local WAIT_STEPS = 50
local WAIT_INTERVAL = 100
local QUIET = 1000
local KEEP_CLASS = 0xFF
local MAX_TITLE_LENGTH = 15
local F1_OID = 0xFFFFFFFF
local DROP_MONEY = 10
local ITEM = "도토리"
local ITEM_COUNT = 5
local DIALOG_WAIT = 3000
local CLASS_IDS = { ["전사"] = 1, ["도적"] = 2 }

local TARGET = { class = "전사", level = 60, money = 12345, hp = 5000, mp = 700 }
local WATCHER = { class = "도적", level = 20, money = 77, hp = 900, mp = 300 }

local seen = {}

local function describe(bot)
    return string.format("slot=%d client=%d", bot:slot(), bot:client_version())
end

local function fail(message)
    log("fatal", "spectate_status_test FAILED: " .. message)
    return false
end

local function wait_until(ctx, predicate)
    for _ = 1, WAIT_STEPS do
        if predicate() then
            return true
        end
        ctx:sleep(WAIT_INTERVAL)
    end
    return predicate()
end

local function watchers(ctx)
    local result = {}
    for i = 1, ctx:bot_count() - 1 do
        result[#result + 1] = ctx:bot(i)
    end
    return result
end

local function watch_title(name)
    local title = text("MESSAGE_SPECTATE_TITLE", name)
    local cut = utf8.offset(title, MAX_TITLE_LENGTH + 1)
    if cut == nil then
        return title
    end
    return title:sub(1, cut - 1)
end

local function setup(bot, profile)
    bot:class(profile.class)
    bot:level(profile.level)
    bot:money(profile.money)
    bot:set_max_hp_mp(profile.hp, profile.mp)
end

local function observe(ctx)
    for i = 0, ctx:bot_count() - 1 do
        seen[i] = { titles = 0, classes = {}, levels = {}, heard = {}, trades = 0 }
    end

    ctx:hook("internal_info", function(_, bot, packet)
        local entry = seen[bot:slot()]
        entry.title = packet.title
        entry.class_name = packet.class_name
        entry.titles = entry.titles + 1
    end)
    ctx:hook("id", function(_, bot, packet)
        local entry = seen[bot:slot()]
        entry.classes[#entry.classes + 1] = packet.cls
        if packet.cls ~= KEEP_CLASS then
            entry.cls = packet.cls
        end
    end)
    ctx:hook("chat", function(_, bot, packet)
        for _, watcher in ipairs(watchers(ctx)) do
            if packet.text:find(watcher:name(), 1, true) ~= nil then
                seen[bot:slot()].heard[watcher:name()] = true
            end
        end
    end)
    ctx:hook("trade_dialog", function(_, bot)
        seen[bot:slot()].trades = seen[bot:slot()].trades + 1
    end)
    ctx:hook("update_internal", function(_, bot, packet)
        if packet.ch_level > 0 then
            local entry = seen[bot:slot()]
            entry.levels[#entry.levels + 1] = packet.ch_level
        end
    end)
end

local function operate(bot)
    bot:send(protocol.item_drop_money(DROP_MONEY))
    bot:send(protocol.item_drop(1, true))
    bot:send(protocol.chat(false, bot:name()))
end

local function heard(bot)
    return seen[0].heard[bot:name()] == true
end

local function unobserve(ctx)
    ctx:unhook("chat")
    ctx:unhook("trade_dialog")
    ctx:unhook("internal_info")
    ctx:unhook("id")
    ctx:unhook("update_internal")
end

local function mismatch(bot, expected)
    local entry = seen[bot:slot()]
    local shown = {
        title = entry.title,
        class_name = entry.class_name,
        cls = entry.cls,
        level = bot:level(),
        money = bot:money(),
        hp = bot:hp(),
        base_hp = bot:base_hp(),
        base_mp = bot:base_mp(),
    }
    for key, value in pairs(expected) do
        if shown[key] ~= value then
            return string.format("%s shows %s=%s, expected %s", describe(bot), key, tostring(shown[key]), tostring(value))
        end
    end
    return nil
end

local function all_show(ctx, step, expect)
    for _, bot in ipairs(watchers(ctx)) do
        wait_until(ctx, function()
            return mismatch(bot, expect(bot)) == nil
        end)

        local reason = mismatch(bot, expect(bot))
        if reason ~= nil then
            return fail(step .. ": " .. reason)
        end
    end
    return true
end

local function shows_target(ctx, step)
    local target = ctx:bot(0)
    return all_show(ctx, step, function()
        return {
            title = watch_title(target:name()),
            class_name = target:class(),
            cls = CLASS_IDS[target:class()],
            level = target:level(),
            money = target:money(),
            hp = target:hp(),
            base_hp = target:base_hp(),
            base_mp = target:base_mp(),
        }
    end)
end

local function watch_all(ctx)
    for _, bot in ipairs(watchers(ctx)) do
        bot:chat("/관전 " .. ctx:bot(0):name())
    end
    return shows_target(ctx, "start")
end

local function unwatch_all(ctx)
    for _, bot in ipairs(watchers(ctx)) do
        bot:chat("/관전해제")
    end
end

test_suite({
    name = "Spectate Status Test",
    clients = { 651, 550, 565, "651", "651:new" },

    on_initialize = function(ctx)
        lib.formation.arrange_in_line(ctx)
        for _, bot in ipairs(watchers(ctx)) do
            setup(bot, WATCHER)
        end
    end,

    on_scenario_started = function(ctx)
        setup(ctx:bot(0), TARGET)
        observe(ctx)
    end,

    on_scenario_finished = function(ctx)
        unwatch_all(ctx)
        ctx:sleep(QUIET)
        unobserve(ctx)
    end,

    scenarios = {
        function(ctx)
            return watch_all(ctx)
        end,

        function(ctx)
            if watch_all(ctx) == false then
                return false
            end

            local target = ctx:bot(0)
            target:level(61)
            if shows_target(ctx, "level") == false then
                return false
            end

            target:money(54321)
            if shows_target(ctx, "money") == false then
                return false
            end

            target:set_current_hp_mp(1234, 321)
            if shows_target(ctx, "hp") == false then
                return false
            end

            target:class("도적")
            return shows_target(ctx, "class")
        end,

        function(ctx)
            if watch_all(ctx) == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                seen[bot:slot()].levels = {}
                bot:chat("/레벨바꾸기 30")
            end
            ctx:sleep(QUIET)

            for _, bot in ipairs(watchers(ctx)) do
                for _, level in ipairs(seen[bot:slot()].levels) do
                    if level ~= TARGET.level then
                        return fail(string.format("own update: %s got level %d", describe(bot), level))
                    end
                end
            end
            if shows_target(ctx, "own update") == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                bot:chat("/레벨바꾸기 " .. WATCHER.level)
            end
            ctx:sleep(QUIET)
            return shows_target(ctx, "own update back")
        end,

        function(ctx)
            if watch_all(ctx) == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                local entry = seen[bot:slot()]
                local before = entry.titles
                bot:send(protocol.self_info())
                wait_until(ctx, function()
                    return entry.titles > before
                end)
                if entry.titles == before then
                    return fail("self info: no answer for " .. describe(bot))
                end
            end
            return shows_target(ctx, "self info")
        end,

        function(ctx)
            if watch_all(ctx) == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                seen[bot:slot()].classes = {}
            end
            ctx:bot(0):map_move("가상계", 7, 7, ctx:suite_slot())
            ctx:sleep(QUIET)

            for _, bot in ipairs(watchers(ctx)) do
                for _, cls in ipairs(seen[bot:slot()].classes) do
                    if cls ~= KEEP_CLASS and cls ~= CLASS_IDS[TARGET.class] then
                        return fail(string.format("map move: %s got class %d", describe(bot), cls))
                    end
                end
            end

            local ok = shows_target(ctx, "map move")
            unwatch_all(ctx)
            ctx:sleep(QUIET)
            lib.formation.arrange_in_line(ctx)
            return ok
        end,

        function(ctx)
            if watch_all(ctx) == false then
                return false
            end

            unwatch_all(ctx)
            local restored = all_show(ctx, "stop", function(bot)
                return {
                    title = "",
                    class_name = WATCHER.class,
                    cls = CLASS_IDS[WATCHER.class],
                    level = WATCHER.level,
                    money = WATCHER.money,
                    base_hp = WATCHER.hp,
                    base_mp = WATCHER.mp,
                }
            end)
            if restored == false then
                return false
            end

            ctx:bot(0):money(1)
            ctx:sleep(QUIET)
            return all_show(ctx, "after stop", function(bot)
                return { money = WATCHER.money, title = "" }
            end)
        end,

        function(ctx)
            local target = ctx:bot(0)
            for _, bot in ipairs(watchers(ctx)) do
                bot:create_item(ITEM, ITEM_COUNT)
                if bot:request_dialog(protocol.click(F1_OID), function() return true end, DIALOG_WAIT) == nil then
                    return fail("blocked: no menu for " .. describe(bot))
                end
            end

            if watch_all(ctx) == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                operate(bot)
                target:send(protocol.trade("REQUEST", bot:oid(), {}))
            end
            ctx:sleep(QUIET)
            unwatch_all(ctx)
            if all_show(ctx, "blocked", function() return { title = "", money = WATCHER.money } end) == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                if bot:inventory_size() ~= 1 then
                    return fail("blocked: item dropped by " .. describe(bot))
                end
                if heard(bot) then
                    return fail("blocked: chat passed for " .. describe(bot))
                end
                if seen[bot:slot()].trades > 0 then
                    return fail("blocked: trade opened with " .. describe(bot))
                end
            end

            for _, bot in ipairs(watchers(ctx)) do
                if trade.request(target, bot:oid(), trade.dialog_oid(bot:oid())) == nil then
                    return fail("allowed: no trade with " .. describe(bot))
                end
                trade.cancel(target, bot:oid(), trade.type_is("close"))
                operate(bot)
            end
            for _, bot in ipairs(watchers(ctx)) do
                wait_until(ctx, function()
                    return bot:money() == WATCHER.money - DROP_MONEY and bot:inventory_size() == 0 and heard(bot)
                end)
                if bot:money() ~= WATCHER.money - DROP_MONEY or bot:inventory_size() ~= 0 or heard(bot) == false then
                    return fail(string.format("allowed: %s money=%d items=%d heard=%s", describe(bot), bot:money(), bot:inventory_size(), tostring(heard(bot))))
                end
            end
            return true
        end,
    },
})
