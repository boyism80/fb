local lib = require("integration.lib")
local resp = require("integration.response")
local protocol = require("integration.protocol")
local qd = require("integration.lib.quest_dialog")

local check = qd.check

local DANO_CLOCK = "2026-06-19 12:00:00"
local CHILSEOK_CLOCK = "2026-08-19 12:00:00"
local PLAIN_CLOCK = "2026-07-01 12:00:00"
local CLOCK_WAIT_MS = 1500

local VILLAGE_MAP = "세시마을"
local VILLAGE_ID = 10932
local WELL_FROM = { 37, 3 }

local LAKE_MAP = "세시호수"
local LAKE_ID = 10951
local WATER_FROM = { 19, 3 }
local CARP_STEPS = 60

local LAIR_MAP = "용왕용마의침소"
local LAIR_ID = 666
local LAIR_FROM = { 1, 1 }
local DRAGON_WEAPON = "용마제일검"

local PLAIN_WEAPON = "목도"
local WEAPON_LIGHT_GONE = text("SCRIPT_INTERACTION_94D6FE5F")

local DIALOG_WAIT_MS = 3000
local QUIET_WAIT_MS = 2000
local SETTLE_MS = 500
local POLL_MS = 100

local function fail(fmt, ...)
    log("fatal", "Script hook test: " .. string.format(fmt, ...))
    return false
end

local function set_clock(ctx, bot, value, step)
    bot:chat("/현재시간 " .. value)
    ctx:sleep(CLOCK_WAIT_MS)
    return check(bot, "verify_clock_hour", step, "12")
end

local function warp(ctx, bot, map, map_id, pos)
    local packet = bot:request(resp.position,
        protocol.chat(false, string.format("/맵이동 %s %d %d", map, pos[1], pos[2])),
        function(p)
            return p.abs[1] == pos[1] and p.abs[2] == pos[2]
        end
    )
    ctx:sleep(SETTLE_MS)
    return packet ~= nil and packet ~= false and bot:map() == map_id
end

local function step_for_dialog(ctx, bot, direction, timeout)
    local before = bot:last_dialog()
    bot:move(direction)
    local waited = 0
    while waited < timeout do
        ctx:sleep(POLL_MS)
        waited = waited + POLL_MS
        if bot:last_dialog() ~= before then
            return true
        end
    end
    return false
end

local function hosted(bot, map, step)
    return localhost() == false or check(bot, "verify_map_active", step, map)
end

test_suite({
    name = "Script Hook Test",
    bot_count = 1,

    on_scenario_finished = function(ctx)
        local bot = ctx:bot(0)
        qd.close(bot)
        bot:chat("/현재시간초기화")
        bot:clear_inventory()
    end,

    scenarios = {
        function(ctx)
            local bot = ctx:bot(0)
            if hosted(bot, VILLAGE_MAP, "well_hosted") == false then
                log("debug", "Well hook skipped (세시마을 runs on another game server)")
                return true
            end

            if set_clock(ctx, bot, PLAIN_CLOCK, "well_clock_plain") == false then
                return fail("could not set the clock outside 단오")
            end
            if warp(ctx, bot, VILLAGE_MAP, VILLAGE_ID, WELL_FROM) == false then
                return fail("could not move next to the well")
            end
            if step_for_dialog(ctx, bot, "RIGHT", QUIET_WAIT_MS) then
                return fail("the well opened a dialog outside 단오")
            end

            if set_clock(ctx, bot, DANO_CLOCK, "well_clock_dano") == false then
                return fail("could not set the clock to 단오")
            end
            if warp(ctx, bot, VILLAGE_MAP, VILLAGE_ID, WELL_FROM) == false then
                return fail("could not move back next to the well")
            end
            if step_for_dialog(ctx, bot, "RIGHT", DIALOG_WAIT_MS) == false then
                return fail("stepping on the well during 단오 opened no dialog")
            end
            qd.close(bot)

            if warp(ctx, bot, VILLAGE_MAP, VILLAGE_ID, WELL_FROM) == false then
                return fail("could not move next to the well a third time")
            end
            if step_for_dialog(ctx, bot, "BOTTOM", QUIET_WAIT_MS) then
                return fail("a step off the well opened a dialog during 단오")
            end
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            if hosted(bot, LAKE_MAP, "carp_hosted") == false then
                log("debug", "Carp hook skipped (세시호수 runs on another game server)")
                return true
            end

            if set_clock(ctx, bot, CHILSEOK_CLOCK, "carp_clock") == false then
                return fail("could not set the clock to 칠석")
            end
            if warp(ctx, bot, LAKE_MAP, LAKE_ID, WATER_FROM) == false then
                return fail("could not move next to the water")
            end

            for _ = 1, CARP_STEPS do
                if step_for_dialog(ctx, bot, "RIGHT", 500) then
                    return true
                end
                if check(bot, "verify_position", "carp_water", LAKE_ID, WATER_FROM[1] + 1, WATER_FROM[2]) == false then
                    return fail("could not step onto the water tile")
                end
                bot:move("LEFT")
                ctx:sleep(SETTLE_MS)
            end
            return fail("%d steps onto the water during 칠석 never ran the carp hook", CARP_STEPS)
        end,

        function(ctx)
            local bot = ctx:bot(0)
            if hosted(bot, LAIR_MAP, "lair_hosted") == false then
                log("debug", "Lair hook skipped (용왕용마의침소 runs on another game server)")
                return true
            end

            if check(bot, "set_state", "lair_plain", "clear") == false then
                return fail("could not clear the inventory")
            end
            if warp(ctx, bot, LAIR_MAP, LAIR_ID, LAIR_FROM) == false then
                return fail("could not move into the lair")
            end
            bot:move("RIGHT")
            ctx:sleep(SETTLE_MS)
            if check(bot, "verify_position", "lair_stay", LAIR_ID, LAIR_FROM[1] + 1, LAIR_FROM[2]) == false then
                return fail("a step in the lair without a dragon weapon did not stay in the lair")
            end

            if check(bot, "set_state", "lair_dragon", "clear;i=" .. DRAGON_WEAPON .. "=1") == false then
                return fail("could not create %s", DRAGON_WEAPON)
            end
            if warp(ctx, bot, LAIR_MAP, LAIR_ID, LAIR_FROM) == false then
                return fail("could not move back into the lair")
            end
            bot:move("RIGHT")
            local left = lib.wait.state(bot, resp.position, function()
                return bot:map() ~= LAIR_ID
            end, 3000)
            if left == false then
                return fail("a step in the lair with %s did not send the character out", DRAGON_WEAPON)
            end
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            if check(bot, "set_state", "unwear_clear", "clear") == false then
                return fail("could not clear the inventory")
            end
            bot:create_item(PLAIN_WEAPON, 1)
            if bot:equip(0) == false then
                return fail("could not wear %s", PLAIN_WEAPON)
            end
            if check(bot, "set_weapon_damage", "unwear_enchant", "200") == false then
                return fail("could not enchant the weapon")
            end

            bot:take_messages()
            bot:unequip("WEAPON")
            local told = false
            lib.wait.state(bot, resp.message, function()
                for _, message in ipairs(bot:take_messages()) do
                    if message:find(WEAPON_LIGHT_GONE, 1, true) ~= nil then
                        told = true
                    end
                end
                return told
            end, 3000)
            if told == false then
                return fail("taking off an enchanted weapon did not say its light faded")
            end
            if check(bot, "verify_weapon_damage", "unwear_reset", "0") == false then
                return fail("taking off the weapon kept its enchant")
            end
            return true
        end,
    },
})
