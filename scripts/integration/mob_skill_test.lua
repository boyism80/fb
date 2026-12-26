local lib = require("integration.lib")
local script_step = require("integration.lib.script_step")

local SCRIPT = "test/integration"
local PRINCE = "청의태자"
local ROAR = "청룡마령참"
local ROAR_DAMAGE = 100000000
local HP = 2000000000
local AWAY_MAP = 2391
local DRAGON_KING_QUEST = 210
local CHANT = 6000
local POLL = 300
local PATIENCE = 60000

local SKILLS = {
    { mob = "선비평민", spell = "혼륜수렁" },
    { mob = "선비검객", spell = "뇌성빙목" },
    { mob = "복어장군", spell = "독구름" },
    { mob = "게장군", spell = "암흑진" },
    { mob = "문어장군", spell = "태샅진동" },
    { mob = "해마장군", spell = "수마파" },
    { mob = "인어장군", spell = "인어의포박" },
    { mob = "상어장군", spell = "괴력선참" },
    { mob = "해파리장군", spell = "천귀살상" },
    { mob = PRINCE, spell = ROAR },
    { mob = "흉노평민", spell = "영격참" },
    { mob = "흉노전사", spell = "진격참" },
    { mob = "흉노무사", spell = "무성운파" },
    { mob = "설인", spell = "눈회오리" },
}

local HEXER = "흉노평민"
local HEXES = {
    { mob = "흉노평민", spell = "혼마술", time = 60000 },
    { mob = "흉노평민", spell = "중독", time = 15000 },
    { mob = "흉노평민", spell = "절망", time = 10000 },
    { mob = "설인", spell = "마비", time = 5000 },
    { mob = "설원지배자", spell = "마비", time = 5000 },
}
local CURSE = "저주"
local CURSE_TIME = 600
local LONG_PATIENCE = 600000
local EXPIRY = 5000

local function fail(message)
    log("fatal", "Mob skill test: " .. message)
    return false
end

local function step(bot, name, ...)
    local pass, text = script_step.run_script(bot, SCRIPT, name, name, ...)
    if pass ~= true then
        return nil
    end
    return (text or ""):match("CL:PASS:" .. name .. " (%S+)") or ""
end

local function spawn(bot, mob)
    bot:set_max_hp_mp(HP, HP)
    return step(bot, "mob_skill_spawn", mob)
end

local function wait_worn(ctx, bot, oid, buff, worn, patience)
    local waited = 0
    while waited < patience do
        if step(bot, "mob_skill_worn", oid, buff) == worn then
            return waited
        end
        ctx:sleep(POLL)
        waited = waited + POLL
    end
    return nil
end

local function wait_state(ctx, bot, oid, spell, matched)
    local waited = 0
    while waited < PATIENCE do
        local state = step(bot, "mob_skill_state", oid, spell)
        if state ~= nil and matched(state) then
            return state
        end
        ctx:sleep(POLL)
        waited = waited + POLL
    end
    return nil
end

local function chanting(state)
    return state == "0"
end

local function struck(state)
    return (tonumber(state) or 0) > 0
end

local function leave(bot)
    return step(bot, "move_to_map", AWAY_MAP, 5, 5) ~= nil
end

local function return_home(ctx)
    lib.formation.arrange_in_line(ctx)
end

local function begin_chant(ctx, bot)
    if leave(bot) == false then
        return nil
    end
    local before = bot:hp()
    return_home(ctx)
    local oid = spawn(bot, PRINCE)
    if oid == nil or wait_state(ctx, bot, oid, ROAR, chanting) == nil then
        return nil
    end
    return oid, before
end

local function unharmed(bot, before)
    log("info", string.format("Mob skill test: hp %d -> %d, %s", before, bot:hp(), bot:state()))
    return bot:state() ~= "GHOST" and before - bot:hp() < ROAR_DAMAGE
end

local function strikes_again(ctx, bot, oid)
    local state = step(bot, "mob_skill_state", oid, ROAR)
    if chanting(state) == false then
        return false
    end
    return wait_state(ctx, bot, oid, ROAR, struck) ~= nil
end

local function kill_case(quest_step, left)
    return function(ctx)
        local victim, killer = ctx:bot(0), ctx:bot(1)
        if step(killer, "set_quest", DRAGON_KING_QUEST, quest_step) == nil then
            return fail("cannot set the quest")
        end
        local oid, before = begin_chant(ctx, victim)
        if oid == nil then
            return fail("the prince did not start to chant")
        end
        killer:chat(string.format("/스크립트 %s mob_skill_kill mob_skill_kill %s", SCRIPT, oid))
        ctx:sleep(CHANT)
        local state = step(victim, "mob_skill_state", oid, ROAR)
        if state ~= left then
            return fail(string.format("the killed prince is %s, expected %s", tostring(state), left))
        end
        if leave(victim) == false then
            return fail("cannot leave the map")
        end
        local safe = unharmed(victim, before)
        return_home(ctx)
        if safe == false then
            return fail("the killed prince still struck")
        end
        return true
    end
end

test_suite({
    name = "Mob Skill Test",
    bot_count = 2,

    on_initialize = function(ctx)
        lib.formation.arrange_in_line(ctx)
    end,

    on_scenario_finished = function(ctx)
        ctx:bot(0):chat("/몬스터제거")
    end,

    scenarios = {
        function(ctx)
            local bot = ctx:bot(0)
            for _, case in ipairs(SKILLS) do
                local oid = spawn(bot, case.mob)
                if oid == nil or wait_state(ctx, bot, oid, case.spell, struck) == nil then
                    return fail(case.mob .. " did not use " .. case.spell)
                end
                if step(bot, "destroy_mob", oid) == nil then
                    return fail("cannot remove " .. case.mob)
                end
            end
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            for _, hex in ipairs(HEXES) do
                local oid = spawn(bot, hex.mob)
                if oid == nil or wait_worn(ctx, bot, "me", hex.spell, "on", LONG_PATIENCE) == nil then
                    return fail(hex.mob .. " did not lay " .. hex.spell)
                end
                if step(bot, "destroy_mob", oid) == nil then
                    return fail("cannot remove " .. hex.mob)
                end
                if wait_worn(ctx, bot, "me", hex.spell, "off", hex.time + EXPIRY) == nil then
                    return fail(hex.spell .. " outlasted its time")
                end
            end
            return true
        end,

        function(ctx)
            local bot = ctx:bot(0)
            local oid = spawn(bot, HEXER)
            if oid == nil or step(bot, "mob_skill_lay", oid, CURSE, CURSE_TIME) == nil then
                return fail("cannot curse " .. HEXER)
            end
            local waited = wait_worn(ctx, bot, oid, CURSE, "off", LONG_PATIENCE)
            if waited == nil then
                return fail(HEXER .. " did not shed " .. CURSE)
            end
            log("info", string.format("Mob skill test: shed after %d ms", waited))
            return step(bot, "destroy_mob", oid) ~= nil or fail("cannot remove " .. HEXER)
        end,

        kill_case("none", "gone"),
        kill_case("18", "dead"),

        function(ctx)
            local bot = ctx:bot(0)
            local oid, before = begin_chant(ctx, bot)
            if oid == nil then
                return fail("the prince did not start to chant")
            end
            if leave(bot) == false then
                return fail("cannot leave the map")
            end
            ctx:sleep(CHANT)
            if unharmed(bot, before) == false then
                return fail("the prince struck a target on another map")
            end
            return_home(ctx)
            return strikes_again(ctx, bot, oid) or fail("the prince did not act normally after the target left")
        end,

        function(ctx)
            local bot = ctx:bot(0)
            local oid, before = begin_chant(ctx, bot)
            if oid == nil then
                return fail("the prince did not start to chant")
            end
            if bot:logout() == false then
                return fail("cannot log out")
            end
            ctx:sleep(CHANT)
            if bot:login() == false then
                return fail("cannot log in")
            end
            if unharmed(bot, before) == false then
                return fail("the prince struck a disconnected target")
            end
            return_home(ctx)
            return strikes_again(ctx, bot, oid) or fail("the prince did not act normally after the disconnect")
        end,
    },
})
