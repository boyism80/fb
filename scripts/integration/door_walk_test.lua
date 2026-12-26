local resp     = require("integration.response")
local protocol = require("integration.protocol")
local expect   = require("integration.lib.expect")
local gear     = require("integration.lib.gear")

local CLOSED  = text("MESSAGE_DOOR_CLOSE")
local OPENED  = text("MESSAGE_DOOR_OPEN")
local BOTS    = 4
local TIMEOUT = 90000
local SETTLE  = 500
local LEVEL   = 10
local MONEY   = 1000
local MANA    = 300

local TOWN   = "국내성"
local TAVERN = "왈숙언니네"
local DOOR   = { x = 47, y = 149 }

local function place(ctx, index, x, y)
    local current = id2map(ctx:bot(index):map())
    ctx:bot(index):map_move(TOWN, x, y)
    if (current == nil or current:name() ~= TOWN) and expect.arrive(ctx, index, TOWN, TIMEOUT) == false then
        return false
    end
    ctx:sleep(SETTLE)
    return true
end

local function toggle(bot)
    bot:direction("TOP")
    local packet = bot:request(resp.message, protocol.door(), function(packet)
        return packet.type == "STATE" and (packet.text == CLOSED or packet.text == OPENED)
    end)
    return packet and packet.text or nil
end

local function set(ctx, wanted)
    if place(ctx, 0, DOOR.x, DOOR.y + 1) == false then
        return false
    end
    local came = toggle(ctx:bot(0))
    if came ~= nil and came ~= wanted then
        came = toggle(ctx:bot(0))
    end
    return came == wanted and place(ctx, 0, DOOR.x - 3, DOOR.y + 3)
end

local function report(passed, case, detail)
    log(passed and "debug" or "fatal", string.format("[door:walk] %s %s %s", passed and "PASS" or "FAIL", case, detail or ""))
    return passed
end

local function ready(ctx, index)
    local bot = ctx:bot(index)
    gear.strip(bot, { "WEAPON" })
    bot:clear_inventory()
    bot:clear_all_spells()
    bot:class("주술사")
    bot:chat(string.format("/레벨바꾸기 %d", LEVEL))
    bot:chat(string.format("/금전 %d", MONEY))
    if place(ctx, index, DOOR.x + index % 2, DOOR.y + 3 + index // 2) == false then
        return false
    end
    bot = ctx:bot(index)
    bot:set_max_hp_mp(bot:base_hp(), MANA)
    bot:set_current_hp_mp(bot:base_hp(), MANA)
    return true
end

local function shop(index, case)
    return function(ctx)
        local mind = brain.new()
        ctx:bot(index):brain(mind, { seed = index, persona = { hunt = 1 }, memory = { traced = true } })
        local entered = expect.arrive(ctx, index, TAVERN, TIMEOUT)
        local at      = ctx:bot(index):position() or { 0, 0 }
        expect.release(ctx, index, mind, TIMEOUT)
        return report(entered, string.format("%s%d", case, index), string.format("entered=%s at=%.0f,%.0f", tostring(entered), at[1], at[2]))
    end
end

local function prepare(wanted, count)
    return function(ctx)
        for index = 1, count do
            if ready(ctx, index) == false then
                return report(false, "ready", tostring(index))
            end
        end
        return set(ctx, wanted) or report(false, "set", wanted)
    end
end

local function still_open(case)
    return function(ctx)
        if place(ctx, 0, DOOR.x, DOOR.y + 1) == false then
            return report(false, case, "place")
        end
        local came = toggle(ctx:bot(0))
        if came == CLOSED then
            toggle(ctx:bot(0))
        end
        return report(came == CLOSED, case, came == CLOSED and "left open" or "left closed")
    end
end

test_suite {
    name      = "Door Walk Test",
    bot_count = BOTS,

    scenarios = {
        prepare(CLOSED, 1),
        shop(1, "closed"),
        still_open("after closed"),
        prepare(OPENED, 1),
        shop(1, "open"),
        still_open("after open"),
        prepare(CLOSED, 3),
        {
            parallel = {
                [1] = { shop(1, "crowd") },
                [2] = { shop(2, "crowd") },
                [3] = { shop(3, "crowd") },
            },
        },
        still_open("after crowd"),
    },
}
