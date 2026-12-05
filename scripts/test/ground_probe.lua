package.path = "../../scripts/?.lua;" .. package.path

local stage   = require("sim.stage")
local casting = require("sim.world.spells")

local SPAN  = tonumber(arg[1]) or 60
local SEEDS = tonumber(arg[2]) or 4

local function poet(name, x, y)
    return { profile = "poet4", name = name, x = x, y = y, stock = { ["동동주"] = 50 } }
end

local function run(label, scatter, seed)
    local scene = {
        label = label,
        map = 1494,
        span = SPAN,
        seed = seed,
        stagger = true,
        scatter = scatter,
        crew = { { profile = "warrior4", x = 9, y = 20 }, poet("poet4", 8, 22), poet("poet4b", 10, 22) }
    }
    local made  = stage.new(scene)
    local world = made.world
    local tally = {}
    for name, bot in pairs(made.bots) do
        tally[name] = { hit = 0, hurt = 0, healed = 0, paid = 0, spent = 0, gained = 0, low = 1, under = 0, ticks = 0, full = bot.life.hp, mana = bot.life.mp }
    end
    local function snap()
        local seen = {}
        for name, bot in pairs(made.bots) do
            seen[name] = { hp = bot.life.hp, mp = bot.life.mp }
        end
        return seen
    end
    local strike  = world.strike
    world.strike  = function(self, mob, direction, victim)
        local bot    = made.bots[victim.label]
        local before = bot ~= nil and bot.life.hp or 0
        local result = strike(self, mob, direction, victim)
        if bot ~= nil then
            tally[victim.label].hit  = tally[victim.label].hit + 1
            tally[victim.label].hurt = tally[victim.label].hurt + math.max(before - bot.life.hp, 0)
        end
        return result
    end
    local cast    = casting.cast
    casting.cast  = function(...)
        local before = snap()
        local result = cast(...)
        for name, bot in pairs(made.bots) do
            local hp, mp = bot.life.hp - before[name].hp, bot.life.mp - before[name].mp
            if hp > 0 then
                tally[name].healed = tally[name].healed + hp
            elseif hp < 0 then
                tally[name].paid = tally[name].paid - hp
            end
            if mp < 0 then
                tally[name].spent = tally[name].spent - mp
            elseif mp > 0 then
                tally[name].gained = tally[name].gained + mp
            end
        end
        return result
    end
    local advance = world.advance
    world.advance = function(self, tick)
        local result = advance(self, tick)
        for name, bot in pairs(made.bots) do
            local part        = bot.life.hp / tally[name].full
            tally[name].low   = math.min(tally[name].low, part)
            tally[name].ticks = tally[name].ticks + 1
            if part < 0.2 then
                tally[name].under = tally[name].under + 1
            end
        end
        return result
    end
    local report  = made:run()
    casting.cast  = cast
    local mob     = nil
    for _, entry in pairs(world.mobs) do
        mob = mob or entry
    end
    return report, tally, mob
end

local function measure(label, scatter)
    local sums, deaths, kills, sample = {}, {}, 0, nil
    for seed = 1, SEEDS do
        local report, tally, mob = run(label, scatter, seed)
        sample                   = sample or mob
        kills                    = kills + report.kills
        for name, entry in pairs(tally) do
            sums[name] = sums[name] or {}
            for key, value in pairs(entry) do
                sums[name][key] = (sums[name][key] or 0) + value
            end
            sums[name].mp_end = (sums[name].mp_end or 0) + report.bots[name].mp
            if report.bots[name].dead == 1 or report.bots[name].dead == true then
                deaths[name] = (deaths[name] or 0) + 1
            end
        end
    end
    print(string.format("== %s  span %ds x%d  kills %.1f", label, SPAN, SEEDS, kills / SEEDS))
    for _, name in ipairs({ "warrior4", "poet4", "poet4b" }) do
        local entry = sums[name]
        local per   = SEEDS * SPAN
        print(string.format(
            "  %-9s dead %d/%d  hits %.2f/s  hurt %6.0f/s  healed %6.0f/s  self-cost %6.0f/s  net %7.0f/s  low %3.0f%%  under20 %3.0f%%  mp spent %6.0f/s gained %6.0f/s end %3.0f%%",
            name, deaths[name] or 0, SEEDS, entry.hit / per, entry.hurt / per, entry.healed / per, entry.paid / per,
            (entry.healed - entry.hurt - entry.paid) / per, entry.low / SEEDS * 100, entry.under * 100 / math.max(entry.ticks, 1),
            entry.spent / per, entry.gained / per, entry.mp_end / SEEDS * 100 / (entry.mana / SEEDS)))
    end
end

measure("흉노 4 (1143 x2, 1144 x2)", { { 1143, 2 }, { 1144, 2 } })
measure("흉노 10 (1143 x6, 1144 x4)", { { 1143, 6 }, { 1144, 4 } })
measure("흉노 31 (흉노족2-2 구성)", { { 1143, 18 }, { 1144, 13 } })
measure("국내성신전 4 (1172)", { { 1172, 4 } })
measure("국내성신전 10 (1172)", { { 1172, 10 } })
measure("국내성신전 20 (1층 구성)", { { 1172, 20 } })
