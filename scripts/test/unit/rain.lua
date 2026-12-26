local bench   = require("test.bench")
local hands   = require("crew.hands")
local hunting = require("crew.data.hunting")
local rain    = require("crew.rain")
local tactics = require("crew.tactics")
local yield   = require("crew.yield")

local ROUNDS = 600000 / 750

local function kind(change)
    local skill = { chance = 0.3, least = 5000, damage = 8000, delay = 4000, shape = "target" }
    for key, value in pairs(change or {}) do
        skill[key] = value
    end
    return { speed = 750, skills = { skill } }
end

local function crowd(size, made, fresh)
    local shots = {}
    for _ = 1, size do
        for _, shot in ipairs(rain.shots(made, fresh)) do
            shots[#shots + 1] = shot
        end
    end
    return shots
end

local function near(got, want, what)
    bench.equal(math.abs(got - want) < want * 0.000001, true, what .. " " .. got)
end

local ARROW = { { id = 0, name = "arrow", chance = 0.3, least = 5000, damage = 8000, delay = 4000, shape = "target" } }

local function casting(run)
    local kind    = hunting.mobs[1021]
    local kept    = kind.skills
    kind.skills   = ARROW
    local ok, why = pcall(run)
    kind.skills   = kept
    if ok == false then
        error(why, 0)
    end
end

local function hunt(hp, mp, mobs, change)
    local crew = bench.crew(21, 21)
    crew.plan  = { lap = 600 }
    local me   = bench.join(crew, "me", "mage4", 10, 10, change)
    me.hp      = hp
    me.mp      = mp
    for oid, mob in ipairs(mobs) do
        bench.mob(crew, oid, mob.x, mob.y, { id = 1021, acted = crew.now - (mob.ago or 0), aims = "me", dealt = { me = 1 }, marks = mob.marks })
    end
    bench.ready(crew)
    return crew, crew.members.me
end

return {
    { "a skill comes back after its cooldown and the actions its chance takes", function()
        near(rain.interval({ chance = 0.3, delay = 0 }, 750), 2500, "no cooldown")
        near(rain.interval({ chance = 0.3, delay = 4000 }, 750), 6250, "four seconds")
        near(rain.interval({ chance = 1, delay = 0 }, 750), 750, "every action")
    end },
    { "the interval is what rolling the actions gives", function()
        math.randomseed(7)
        local casts, ready, actions = 0, 0, 400000
        for action = 1, actions do
            local now = action * 750
            if now >= ready and math.random() < 0.3 then
                casts, ready = casts + 1, now + 4000
            end
        end
        local want = 750 / rain.interval({ chance = 0.3, delay = 4000 }, 750)
        bench.equal(math.abs(casts / actions - want) < 0.002, true, "rolled " .. casts / actions)
    end },
    { "the flow is the mean blow over the interval, and skills add up", function()
        near(rain.flow(kind()), 6500 / 6250, "one skill")
        local double = kind()
        double.skills[2] = double.skills[1]
        near(rain.flow(double), 2 * 6500 / 6250, "two skills")
        bench.equal(rain.flow({ speed = 750 }), 0, "no skill")
    end },
    { "the worst count is the most a lap is not expected to pass", function()
        for size, want in pairs({ [1] = 1, [3] = 3, [5] = 5, [10] = 8, [20] = 13 }) do
            bench.equal(rain.count(crowd(size, kind({ delay = 0 })), ROUNDS), want, "no cooldown, mobs " .. size)
        end
        for size, want in pairs({ [1] = 1, [3] = 3, [5] = 3, [10] = 5, [20] = 8 }) do
            bench.equal(rain.count(crowd(size, kind()), ROUNDS), want, "four seconds, mobs " .. size)
        end
    end },
    { "with no lap known every skill lands", function()
        bench.equal(rain.count(crowd(20, kind())), 20, "all of them")
        bench.equal(rain.worst(crowd(20, kind())), 160000, "at the most each deals")
        bench.equal(rain.worst({}, ROUNDS), 0, "nothing without skills")
    end },
    { "a crowd just met is counted without its cooldowns", function()
        bench.equal(rain.count(crowd(20, kind(), true), ROUNDS), 13, "fresh")
        bench.equal(rain.count(crowd(20, kind()), ROUNDS), 8, "in the fight")
    end },
    { "the worst takes the hardest skills first", function()
        local shots = crowd(20, kind())
        shots[21]   = { odds = 0.12, damage = 20000 }
        local count = rain.count(shots, ROUNDS)
        bench.equal(rain.worst(shots, ROUNDS), 20000 + (count - 1) * 8000, "the hard one is in it")
    end },
    { "a rare skill is left out of a short fight and counted over a long one", function()
        local shots = { { odds = 0.0001, damage = 5000 } }
        bench.equal(rain.worst(shots, 800), 0, "short")
        bench.equal(rain.worst(shots, 20000), 5000, "long")
    end },
    { "a shape that only reaches the next tile is no rain", function()
        local made = kind({ shape = "front" })
        bench.equal(rain.flow(made), 0, "no flow")
        bench.equal(#rain.shots(made), 0, "no shot")
    end },
    { "nobody falls to a mob that does not act before the heal", function()
        local mob = { acts = 1000, speed = 750, skills = kind().skills }
        bench.equal(rain.fall({ mob }, 100, 0, 999), 0, "acts after it")
        near(rain.fall({ mob }, 100, 0, 1000), 0.3, "acts right at it")
        near(rain.fall({ mob }, 100, 0, 1750), 0.51, "acts twice")
        near(rain.fall({ mob, mob }, 100, 0, 1000), 0.51, "two mobs")
    end },
    { "a mob past its last act is counted from its next one", function()
        local mob = { acts = 0, speed = 750, skills = kind().skills }
        bench.equal(rain.fall({ mob }, 100, 760, 1400), 0, "between two acts")
        near(rain.fall({ mob }, 100, 760, 1500), 0.3, "with the next act")
    end },
    { "a skill seen a moment ago is out until its cooldown ends", function()
        local mob = { acts = 1000, speed = 750, skills = kind().skills, ready = { 4000 } }
        bench.equal(rain.fall({ mob }, 100, 0, 3000), 0, "cooling")
        near(rain.fall({ mob }, 100, 0, 4000), 0.3, "back again")
    end },
    { "hp for one blow falls only to two", function()
        local mob = { acts = 1000, speed = 750, skills = kind().skills }
        bench.equal(rain.fall({ mob }, 8001, 0, 1000), 0, "one is not enough")
        near(rain.fall({ mob }, 8000, 0, 1000), 0.3, "one is enough")
        near(rain.fall({ mob, mob }, 8001, 0, 1000), 0.09, "both must land")
    end },
    { "every skill of the hunting data has an interval and a flow", function()
        local seen = 0
        for _, mob in pairs(hunting.mobs) do
            if mob.skills ~= nil then
                seen = seen + 1
                bench.equal(rain.flow(mob) > 0 and rain.flow(mob) < math.huge, true, mob.name)
            end
        end
        bench.equal(seen > 0, true, "some mobs cast")
    end },
    { "a mob that casts from afar threatens, and one held still does not", function()
        local quiet = tactics.menace(hunt(700000, 1000000, { { x = 14, y = 4 } }), { oid = 0, id = 1021, x = 14, y = 4, acted = 0, period = 750 }, { x = 0, y = 0 })
        bench.equal(quiet, 0, "no skill")
        casting(function()
            local crew, me = hunt(700000, 1000000, { { x = 15, y = 5 } })
            bench.equal(me.storm ~= nil and me.storm.flow > 0, true, "the arrow is counted")
            bench.equal(tactics.pelts(crew, crew.mobs[1], me) > 0, true, "it is worth stopping")
            crew, me = hunt(700000, 1000000, { { x = 15, y = 5, marks = { ["마비"] = 200000 } } })
            bench.equal(me.storm, nil, "paralysed")
            bench.equal(tactics.pelts(crew, crew.mobs[1], me), 0, "nothing to stop")
        end)
    end },
    { "a member one skill from death heals with no mob beside it, and attacks once it stands the next ones", function()
        local mobs     = { { x = 15, y = 5, ago = 700 }, { x = 5, y = 5, ago = 700 } }
        local crew, me = hunt(100, 1000000, mobs)
        local plain    = hands.run(crew, me, crew.orders.me)
        bench.equal(plain ~= nil and plain.spell ~= "현자의기원", true, "no skill, no heal")
        casting(function()
            crew, me  = hunt(100, 1000000, { mobs[1] })
            local act = hands.run(crew, me, crew.orders.me)
            bench.equal(act.spell, "현자의기원", "one heal stands one skill")
            crew, me = hunt(100, 1000000, mobs)
            act      = hands.run(crew, me, crew.orders.me)
            bench.equal(act.spell, "만파지독", "one heal does not stand two, holding both still does")
            crew, me = hunt(300000, 1000000, mobs)
            act      = hands.run(crew, me, crew.orders.me)
            bench.equal(act.spell ~= "현자의기원", true, "attacks at " .. tostring(act.spell))
        end)
    end },
    { "a charge waits for the skill about to come and is cast at once after it", function()
        casting(function()
            local crew, me = hunt(400000, 40000, { { x = 15, y = 5, ago = 700 } })
            bench.equal(hands.brace(crew, me, crew.orders.me, true, 0, 1000), false, "50 ms before the act")
            crew, me = hunt(400000, 40000, { { x = 15, y = 5, ago = 0 } })
            bench.equal(hands.brace(crew, me, crew.orders.me, true, 0, 1000), true, "right after the act")
        end)
        local crew, me = hunt(400000, 40000, { { x = 15, y = 5, ago = 700 } })
        bench.equal(hands.brace(crew, me, crew.orders.me, true, 0, 1000), true, "no skill, no wait")
    end },
    { "a spell that empties the mana is worth less when the charge after it would be cast under skills", function()
        local mobs     = { { x = 15, y = 5 }, { x = 5, y = 5 }, { x = 15, y = 15 }, { x = 5, y = 15 } }
        local crew, me = hunt(15000, 1200000, mobs)
        bench.equal(hands.wake(crew, me, crew.orders.me, me.hp, 100), 0, "no skill, no toll")
        casting(function()
            crew, me    = hunt(15000, 1200000, mobs)
            local order = crew.orders.me
            bench.equal(hands.wake(crew, me, order, me.hp, 100) > 0, true, "the charge leaves it to one skill")
            bench.equal(hands.wake(crew, me, order, me.max_hp, 100), 0, "full hp stands the charge")
            bench.equal(hands.wake(crew, me, order, me.hp, me.max_mp), 0, "mana left, no charge")
        end)
    end },
    { "a ground whose mobs cast costs more, and one whose worst skills fell a member is not taken", function()
        local kind = { hp = 100000, exp = 1, damage = 100, speed = 750, defense = 0, attack = "AGGRESSIVE" }
        bench.equal(yield.burst(kind, 0), 0, "no skill")
        kind.skills = ARROW
        bench.equal(yield.burst(kind, 0), tactics.soak(8000, 0), "the hardest skill once")
        bench.equal(yield.burst(kind, -72) > yield.burst(kind, 0), false, "armour softens it")
    end },
}
