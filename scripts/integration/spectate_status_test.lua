local lib = require("integration.lib")
local protocol = require("integration.protocol")
local trade = require("integration.lib.trade")
local option = require("integration.lib.option")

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
local BLIND_SPELL = "절망"
local SIGHT = 0x02
local SHOE_BUFF = "자동투명"
local SHOE = "투명구두"
local WEAPON = "목도"
local OUT_OF_SIGHT = 0xFFFF
local BUFF_SLACK = 5
local BEAST_IDS = { ["주작"] = 0, ["백호"] = 1, ["현무"] = 2, ["청룡"] = 3 }
local NO_WEAPON = 0xFFFF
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
        seen[i] = { titles = 0, classes = {}, levels = {}, heard = {}, trades = 0, buffs = {}, worn = {}, front = false, reopened = false }
    end

    ctx:hook("internal_info", function(_, bot, packet)
        local entry = seen[bot:slot()]
        entry.title = packet.title
        entry.class_name = packet.class_name
        entry.titles = entry.titles + 1
        entry.front = entry.front or entry.reopened
        entry.reopened = false
    end)
    ctx:hook("ui_screen", function(_, bot)
        seen[bot:slot()].reopened = true
    end)
    ctx:hook("spell_buff", function(_, bot, packet)
        seen[bot:slot()].buffs[packet.name] = packet.duration > 0 and packet.duration or nil
    end)
    ctx:hook("show", function(_, bot, packet)
        local entry = seen[bot:slot()]
        if packet.x == OUT_OF_SIGHT and packet.y == OUT_OF_SIGHT then
            if packet.oid == bot:oid() then
                entry.portrait = packet
            end
        elseif packet.oid == ctx:bot(0):oid() then
            entry.worn = packet
        end
    end)
    ctx:hook("update_external", function(_, bot, packet)
        if packet.oid == ctx:bot(0):oid() then
            seen[bot:slot()].worn = packet
        end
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
            entry.front = entry.front and entry.beast == packet.ch_divine_beast
            entry.beast = packet.ch_divine_beast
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
    ctx:unhook("spell_buff")
    ctx:unhook("ui_screen")
    ctx:unhook("show")
    ctx:unhook("update_external")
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
        front = entry.front,
        beast = entry.beast,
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
            front = true,
            beast = seen[0].beast,
        }
    end)
end

local function watch_all(ctx)
    for _, bot in ipairs(watchers(ctx)) do
        bot:chat("/관전 " .. ctx:bot(0):name())
    end
    return shows_target(ctx, "start")
end

local function blind(bot)
    return (bot:crowd_control() & SIGHT) ~= 0
end

local function sight_is(ctx, step, bots, expected)
    for _, bot in ipairs(bots) do
        if wait_until(ctx, function() return blind(bot) == expected end) == false then
            return fail(string.format("%s: %s blind=%s", step, describe(bot), tostring(blind(bot))))
        end
    end
    return true
end

local function blind_target(ctx, step, slot)
    local target = ctx:bot(0)
    target:send(protocol.spell_cast("TARGET", slot, "", target:oid(), target:position()))
    return sight_is(ctx, step .. " target", { target }, true) and sight_is(ctx, step, watchers(ctx), true)
end

local function portrait_is(ctx, step)
    for _, bot in ipairs(watchers(ctx)) do
        local entry = seen[bot:slot()]
        local function same()
            local worn = entry.worn
            local portrait = entry.portrait
            return portrait ~= nil
                and portrait.state == "NORMAL"
                and portrait.look == worn.look
                and portrait.weapon_dress == worn.weapon_dress
        end
        if wait_until(ctx, same) == false then
            local portrait = entry.portrait or {}
            return fail(string.format("%s: %s portrait state=%s look=%s weapon=%s, on the map look=%s weapon=%s", step, describe(bot), tostring(portrait.state), tostring(portrait.look), tostring(portrait.weapon_dress), tostring(entry.worn.look), tostring(entry.worn.weapon_dress)))
        end
    end
    return true
end

local function buff_is(ctx, step, bots, name, expected)
    for _, bot in ipairs(bots) do
        local buffs = seen[bot:slot()].buffs
        if wait_until(ctx, function() return (buffs[name] ~= nil) == expected end) == false then
            return fail(string.format("%s: %s %s=%s", step, describe(bot), name, tostring(buffs[name])))
        end
        if expected and math.abs(buffs[name] - seen[0].buffs[name]) > BUFF_SLACK then
            return fail(string.format("%s: %s %s lasts %d, target %d", step, describe(bot), name, buffs[name], seen[0].buffs[name]))
        end
    end
    return true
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
        if option.disable_pk_protect(ctx:bot(0)) == false then
            return fail("target keeps pk protection")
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
            if shows_target(ctx, "class") == false then
                return false
            end

            for _, name in ipairs({ "현무", "주작" }) do
                target:chat("/신수바꾸기 " .. name)
                if wait_until(ctx, function() return seen[0].beast == BEAST_IDS[name] end) == false then
                    return fail("target keeps its divine beast")
                end
                if shows_target(ctx, name) == false then
                    return false
                end
            end
            return true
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
                    front = true,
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

        function(ctx)
            local target = ctx:bot(0)
            local slot = target:learn_spell(BLIND_SPELL)
            if watch_all(ctx) == false or sight_is(ctx, "sight before", watchers(ctx), false) == false then
                return false
            end

            if blind_target(ctx, "blind", slot) == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                bot:chat("/레벨바꾸기 " .. WATCHER.level)
            end
            ctx:sleep(QUIET)
            if sight_is(ctx, "blind after own update", watchers(ctx), true) == false then
                return false
            end

            target:remove_buffs()
            if sight_is(ctx, "sight back", watchers(ctx), false) == false then
                return false
            end

            if blind_target(ctx, "blind again", slot) == false then
                return false
            end

            unwatch_all(ctx)
            local restored = sight_is(ctx, "sight after stop", watchers(ctx), false)
            target:remove_buffs()
            return restored
        end,

        function(ctx)
            local target = ctx:bot(0)
            target:clear_inventory()
            target:create_item(WEAPON, 1)
            target:item_condition(WEAPON)
            target:set_current_hp_mp(TARGET.hp, TARGET.mp)
            target:send(protocol.item_active(0))
            if wait_until(ctx, function() return (seen[0].worn.weapon_dress or NO_WEAPON) ~= NO_WEAPON end) == false then
                return fail("portrait: target did not wear " .. WEAPON)
            end

            if watch_all(ctx) == false or portrait_is(ctx, "portrait") == false then
                return false
            end

            for _, bot in ipairs(watchers(ctx)) do
                seen[bot:slot()].portrait = nil
            end
            target:unequip("WEAPON")
            if wait_until(ctx, function() return seen[0].worn.weapon_dress == NO_WEAPON end) == false then
                return fail("portrait: target still wears " .. WEAPON)
            end
            return portrait_is(ctx, "portrait after change")
        end,

        function(ctx)
            local target = ctx:bot(0)
            local slot = target:learn_spell(BLIND_SPELL)
            local others = watchers(ctx)
            for _, bot in ipairs(others) do
                bot:remove_buffs()
                bot:clear_inventory()
                bot:create_item(SHOE, 1)
                bot:item_condition(SHOE)
                bot:send(protocol.item_active(0))
                if wait_until(ctx, function() return seen[bot:slot()].buffs[SHOE_BUFF] ~= nil end) == false then
                    return fail("buffs: no own buff for " .. describe(bot))
                end
            end

            target:send(protocol.spell_cast("TARGET", slot, "", target:oid(), target:position()))
            if buff_is(ctx, "buffs target", { target }, BLIND_SPELL, true) == false or watch_all(ctx) == false then
                return false
            end
            if buff_is(ctx, "buffs start", others, BLIND_SPELL, true) == false or buff_is(ctx, "own buffs hidden", others, SHOE_BUFF, false) == false then
                return false
            end

            target:remove_buffs()
            if buff_is(ctx, "buffs gone", others, BLIND_SPELL, false) == false then
                return false
            end

            target:send(protocol.spell_cast("TARGET", slot, "", target:oid(), target:position()))
            if buff_is(ctx, "buffs again", others, BLIND_SPELL, true) == false then
                return false
            end

            unwatch_all(ctx)
            local hidden = buff_is(ctx, "buffs after stop", others, BLIND_SPELL, false)
            target:remove_buffs()
            if hidden == false then
                return false
            end
            for _, bot in ipairs(others) do
                if wait_until(ctx, function() return seen[bot:slot()].buffs[SHOE_BUFF] ~= nil end) == false then
                    return fail("own buffs back: missing for " .. describe(bot))
                end
                bot:remove_buffs()
            end
            return true
        end,
    },
})
