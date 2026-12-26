local lib = require("integration.lib")

local SCRIPT = "test/integration"

local function progress(bot, message)
    log("debug", message)
    bot:chat("=== " .. message .. " ===")
end

local function spawn_target(ctx, bot)
    local pos = bot:position()
    local mob = bot:spawn_monster("다람쥐", pos[1], pos[2] + 1)
    if mob.oid == 0 then
        return nil
    end
    return mob
end

local function run(bot, func, step, ...)
    return lib.script_step.run_script(bot, SCRIPT, func, step, ...)
end

local CASTS = 10
local SPELLS = { "마비", "만파지독", "저주", "절망" }
local RESISTS = {
    ["다람쥐"] = {},
    ["선비평민"] = { ["마비"] = 1, ["절망"] = 1 },
    ["선비검객"] = { ["마비"] = 1, ["절망"] = 1 },
    ["선비대도독"] = {},
    ["흉노평민"] = { ["마비"] = 1 },
    ["흉노전사"] = { ["마비"] = 1 },
    ["흉노무사"] = { ["마비"] = 1 },
    ["도삭산선비평민"] = { ["마비"] = 1 },
    ["도삭산선비검객"] = { ["마비"] = 1 },
    ["도삭산흉노전사"] = { ["마비"] = 1 },
    ["도삭산흉노무사"] = { ["마비"] = 1 },
}

local function spells_land(bot, mob)
    for _, name in ipairs(SPELLS) do
        local step = "landed_" .. name
        local pass, reply = run(bot, "count_spell_landed", step, mob, name, CASTS)
        local landed, resist = (reply or ""):match(step .. " (%d+) ([%d%.]+)")
        landed, resist = tonumber(landed), tonumber(resist)
        if pass ~= true or landed == nil then
            return false, string.format("%s on %s: %s", name, mob, tostring(reply))
        end

        log("info", string.format("Resist Test: %s on %s landed %d/%d, spell_resist %.2f", name, mob, landed, CASTS, resist))
        local expected = RESISTS[mob][name] or 0
        if resist ~= expected or landed ~= CASTS * (1 - expected) then
            return false, string.format("%s on %s landed %d, spell_resist %.2f", name, mob, landed, resist)
        end
    end
    return true
end

test_suite {
    name      = "Resist Test",
    bot_count = 1,

    on_initialize = function(ctx)
        local bot = ctx:bot(0)
        lib.formation.arrange_in_line(ctx)
        bot:set_max_hp_mp(1000000, 1000000)
        bot:level(99)
        progress(bot, "RESIST TEST INITIALIZED")
    end,

    on_scenario_started = function(ctx)
        local bot = ctx:bot(0)
        run(bot, "cleanup", "cleanup_start")
        bot:clear_all_drop_items()
    end,

    on_scenario_finished = function(ctx)
        local bot = ctx:bot(0)
        run(bot, "cleanup", "cleanup_end")
        bot:clear_all_drop_items()
    end,

    scenarios = {
        -- Scenario A: PHYSICAL damage resist (server-atomic)
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO A: PHYSICAL damage reduction")

            local mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_damage_resist", "phy_hi", mob.oid, "PHYSICAL", "1.0") == false then
                progress(bot, "FAILED: PHYSICAL 1.0")
                return false
            end

            run(bot, "cleanup", "mid_A")
            mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_damage_resist", "phy_lo", mob.oid, "PHYSICAL", "0.0") == false then
                progress(bot, "FAILED: PHYSICAL 0.0")
                return false
            end

            progress(bot, "SCENARIO A PASSED")
            return true
        end,

        -- Scenario B: MAGIC damage resist (server-atomic)
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO B: MAGIC damage reduction")

            local mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_damage_resist", "mag_hi", mob.oid, "MAGIC", "1.0") == false then
                progress(bot, "FAILED: MAGIC 1.0")
                return false
            end

            run(bot, "cleanup", "mid_B")
            mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_damage_resist", "mag_lo", mob.oid, "MAGIC", "0.0") == false then
                progress(bot, "FAILED: MAGIC 0.0")
                return false
            end

            progress(bot, "SCENARIO B PASSED")
            return true
        end,

        -- Scenario C: SPELL gate (server-atomic)
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO C: SPELL gate")

            local mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_spell_gate", "spell_hi", mob.oid, "1.0") == false then
                progress(bot, "FAILED: SPELL 1.0")
                return false
            end

            run(bot, "cleanup", "mid_C")
            mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_spell_gate", "spell_lo", mob.oid, "0.0") == false then
                progress(bot, "FAILED: SPELL 0.0")
                return false
            end

            progress(bot, "SCENARIO C PASSED")
            return true
        end,

        -- Scenario D: cross-type isolation (server-atomic)
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO D: cross-type isolation")

            local mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_cross_type", "cross", mob.oid) == false then
                progress(bot, "FAILED: cross-type")
                return false
            end

            progress(bot, "SCENARIO D PASSED")
            return true
        end,

        -- Scenario E: gate determinism
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO E: gate determinism")

            local types = { "SPELL", "MOVE", "PARALYSIS", "POISON", "DESPAIR", "CURSE", "BLIND" }
            for _, t in ipairs(types) do
                if run(bot, "verify_gate", "gate_hi_" .. t, t, "1.0") == false then
                    progress(bot, "FAILED: gate not always-resisted: " .. t)
                    return false
                end
                if run(bot, "verify_gate", "gate_lo_" .. t, t, "0.0") == false then
                    progress(bot, "FAILED: gate not never-resisted: " .. t)
                    return false
                end
            end

            progress(bot, "SCENARIO E PASSED")
            return true
        end,

        -- Scenario F: value clamp
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO F: value clamp")

            if run(bot, "verify_clamp", "clamp") == false then
                progress(bot, "FAILED: resist clamp")
                return false
            end

            progress(bot, "SCENARIO F PASSED")
            return true
        end,

        -- Scenario G: invalid inputs
        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO G: invalid input")

            if run(bot, "verify_damage_resist", "bad_oid", 0, "PHYSICAL", "1.0") == true then
                progress(bot, "FAILED: invalid oid unexpectedly succeeded")
                return false
            end

            local mob = spawn_target(ctx, bot)
            if mob == nil then return false end

            if run(bot, "verify_damage_resist", "bad_type", mob.oid, "BOGUS", "1.0") == true then
                progress(bot, "FAILED: unknown resist type unexpectedly succeeded")
                return false
            end

            progress(bot, "SCENARIO G PASSED")
            return true
        end,

        function(ctx)
            local bot  = ctx:bot(0)
            local mind = brain.new()
            progress(bot, "SCENARIO H: a resisted debuff shows no effect")

            for _, case in ipairs({ { value = "1.0", shown = false }, { value = "0.0", shown = true } }) do
                local mob = spawn_target(ctx, bot)
                if mob == nil then return false end

                if run(bot, "verify_debuff_resist", "debuff_" .. case.value, mob.oid, case.value) == false then
                    progress(bot, "FAILED: debuff resist " .. case.value)
                    return false
                end
                bot:sleep(500)

                local shown = nil
                for _, sight in ipairs(mind:prey(bot)) do
                    if sight.oid == mob.oid then
                        shown = (sight.effects or {})[1] ~= nil
                    end
                end
                if shown ~= case.shown then
                    progress(bot, string.format("FAILED: effect shown=%s at resist %s", tostring(shown), case.value))
                    return false
                end
                run(bot, "cleanup", "mid_H_" .. case.value)
            end

            progress(bot, "SCENARIO H PASSED")
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            progress(bot, "SCENARIO I: each debuff lands unless the mob resists that spell")

            for mob in pairs(RESISTS) do
                local ok, reason = spells_land(bot, mob)
                if ok == false then
                    progress(bot, "FAILED: " .. reason)
                    return false
                end
            end

            progress(bot, "SCENARIO I PASSED")
            return true
        end,
    },
}
