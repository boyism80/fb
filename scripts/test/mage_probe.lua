package.path = "../../scripts/?.lua;" .. package.path

local stage   = require("sim.stage")
local casting = require("sim.world.spells")
local items   = require("crew.data.items")

local SPAN  = tonumber(arg[1]) or 60
local SEEDS = tonumber(arg[2]) or 4
local BEAT  = 1000 / 3

local function poet(name, x, y)
    return { profile = "poet4", name = name, x = x, y = y, stock = { ["동동주"] = 50 } }
end

local function run(crew, scatter, seed, wait, topped)
    local made  = stage.new({ label = "mage", map = 1494, span = SPAN, seed = seed, stagger = true, scatter = scatter, crew = crew })
    local world = made.world
    local mage  = made.bots.mage3.life
    local tally = {}
    for name, bot in pairs(made.bots) do
        tally[name] = { hit = 0, hurt = 0, healed = 0, paid = 0, low = 1, full = bot.life.hp }
    end
    local own    = { fires = 0, burnt = 0, dealt = 0, charges = 0, tries = 0, topped = 0, drinks = 0 }
    local strike = world.strike
    world.strike = function(self, mob, direction, victim)
        local bot    = made.bots[victim.label]
        local before = bot ~= nil and bot.life.hp or 0
        local result = strike(self, mob, direction, victim)
        if bot ~= nil then
            tally[victim.label].hit  = tally[victim.label].hit + 1
            tally[victim.label].hurt = tally[victim.label].hurt + math.max(before - bot.life.hp, 0)
        end
        return result
    end
    local cast   = casting.cast
    casting.cast = function(...)
        local before = {}
        for name, bot in pairs(made.bots) do
            before[name] = bot.life.hp
        end
        local result = cast(...)
        for name, bot in pairs(made.bots) do
            local hp = bot.life.hp - before[name]
            if hp > 0 then
                tally[name].healed = tally[name].healed + hp
            elseif hp < 0 then
                tally[name].paid = tally[name].paid - hp
            end
        end
        return result
    end
    local function prey()
        local best = nil
        for _, mob in pairs(world.mobs) do
            if mob.dead ~= true and world.map:sight(mage, mob) and (best == nil or mob.hp > best.hp) then
                best = mob
            end
        end
        return best
    end
    local function total()
        local sum = 0
        for _, mob in pairs(world.mobs) do
            sum = sum + math.max(mob.hp or 0, 0)
        end
        return sum
    end
    local due, ready = 0, 0
    local advance = world.advance
    world.advance = function(self, tick)
        local result = advance(self, tick)
        for name, bot in pairs(made.bots) do
            tally[name].low = math.min(tally[name].low, bot.life.hp / tally[name].full)
        end
        if mage.dead ~= true and self.now >= due then
            due = self.now + BEAT
            if topped and mage.hp < mage.max_hp then
                own.topped = own.topped + mage.max_hp - mage.hp
                mage.hp    = mage.max_hp
            end
            local mob = prey()
            if mage.mp >= mage.max_mp * 9 // 10 and self.now >= ready and mob ~= nil then
                local mp, before = mage.mp, total()
                casting.cast(self, mage.facade, "헬파이어", mob.facade)
                if mage.mp < mp then
                    own.fires = own.fires + 1
                    own.burnt = own.burnt + mp - mage.mp
                    own.dealt = own.dealt + before - total()
                    ready     = self.now + wait
                    for key, ends in pairs(mage.delays or {}) do
                        if ends > ready then
                            mage.delays[key] = ready
                        end
                    end
                end
            elseif mage.mp < 30 then
                mage.mp    = math.min(mage.max_mp, mage.mp + (items["동동주"].mp or 0))
                own.drinks = own.drinks + 1
            elseif mage.mp < mage.max_mp * 9 // 10 and mage.hp > mage.max_mp * 2 // 5 + 100 then
                local mp = mage.mp
                own.tries = own.tries + 1
                casting.cast(self, mage.facade, "공력증강")
                if mage.mp > mp then
                    own.charges = own.charges + 1
                end
            end
        end
        return result
    end
    local report = made:run()
    casting.cast = cast
    return report, tally, own
end

local function measure(label, crew, scatter, wait, topped)
    local sums, own, kills, deaths = {}, {}, 0, {}
    for seed = 1, SEEDS do
        local report, tally, mine = run(crew, scatter, seed, wait, topped)
        kills = kills + report.kills
        for key, value in pairs(mine) do
            own[key] = (own[key] or 0) + value
        end
        for name, entry in pairs(tally) do
            sums[name] = sums[name] or { dealt = 0 }
            for key, value in pairs(entry) do
                sums[name][key] = (sums[name][key] or 0) + value
            end
            sums[name].dealt = sums[name].dealt + (report.bots[name].dealt or 0)
            if report.bots[name].dead == true or report.bots[name].dead == 1 then
                deaths[name] = (deaths[name] or 0) + 1
            end
        end
    end
    local per = SEEDS * SPAN
    print(string.format("== %s  span %ds x%d  crew kills %.1f", label, SPAN, SEEDS, kills / SEEDS))
    print(string.format("  mage cycle: fires %.2f/s  mp burnt %.0f/s  dealt %.0f/s  charges %.2f/s of %.2f tries/s  drinks %.2f/s  topped %.0f/s", own.fires / per,
        own.burnt / per, own.dealt / per, own.charges / per, own.tries / per, own.drinks / per, own.topped / per))
    local names = {}
    for name in pairs(sums) do
        table.insert(names, name)
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local entry = sums[name]
        print(string.format("  %-9s dead %d/%d  hits %.2f/s  hurt %6.0f/s  healed %6.0f/s  self-cost %6.0f/s  low %3.0f%%  dealt %7.0f/s", name, deaths[name] or 0,
            SEEDS, entry.hit / per, entry.hurt / per, entry.healed / per, entry.paid / per, entry.low / SEEDS * 100, entry.dealt / per))
    end
end

local alone = { { profile = "mage3", x = 9, y = 20 } }
local four  = { { profile = "warrior4", x = 9, y = 20 }, poet("poet4", 8, 22), poet("poet4b", 10, 22), { profile = "mage3", x = 9, y = 23 } }
local trio  = { { profile = "mage3", x = 9, y = 20 }, poet("poet4", 8, 22), poet("poet4b", 10, 22) }

measure("주술사 혼자, 체력 채워 줌, 헬파이어 7초 (무기 없음) / 국내성신전 4", alone, { { 1172, 4 } }, 7000, true)
measure("주술사 혼자, 체력 채워 줌, 헬파이어 3초 (용랑제구봉) / 국내성신전 4", alone, { { 1172, 4 } }, 3000, true)
measure("주술사 혼자, 체력 채워 줌, 헬파이어 3초 / 국내성신전 10", alone, { { 1172, 10 } }, 3000, true)
measure("주술사 혼자, 체력 채워 줌, 헬파이어 3초 / 흉노 10", alone, { { 1143, 6 }, { 1144, 4 } }, 3000, true)
