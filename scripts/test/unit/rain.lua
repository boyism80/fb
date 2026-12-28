local bench   = require("test.bench")
local combat  = require("crew.data.combat")
local field   = require("crew.field")
local hands   = require("crew.hands")
local hunting = require("crew.data.hunting")
local legs    = require("crew.legs")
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

local function absent(time, run)
    local kept     = combat.absence
    combat.absence = time
    local ok, why  = pcall(run)
    combat.absence = kept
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
    { "a volley in which every blow differs is summed without trying every case", function()
        local rain  = require("crew.rain")
        local shots = {}
        for index = 1, 60 do
            shots[index] = { odds = 0.5, damage = 1000 + index * 7 }
        end
        local spent = os.clock()
        local odds  = rain.sink(shots, 35798)
        assert(os.clock() - spent < 0.5, "took " .. os.clock() - spent)
        assert(math.abs(odds - 0.55) < 0.06, "odds " .. odds)
        local same = {}
        for index = 1, 60 do
            same[index] = { odds = 0.5, damage = 1213.5 }
        end
        assert(math.abs(odds - rain.sink(same, 35798)) < 0.02, "against alike blows " .. rain.sink(same, 35798))
    end },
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
    { "the odds to sink are the sum of every way the shots can land", function()
        local kinds = { 3025, 1210, 10891, 1210, 16638, 3025, 1512.5, 10135, 1210, 10891 }
        local shots, whole = {}, 0
        for index, damage in ipairs(kinds) do
            shots[index] = { odds = 0.05 + index * 0.07, damage = damage }
            whole        = whole + damage
        end
        for _, hp in ipairs({ 1, 1210, 1211, 9000, 21000, 33333, whole, whole + 1 }) do
            local sum = 0
            for ways = 0, 2 ^ #shots - 1 do
                local odds, dealt = 1, 0
                for index, shot in ipairs(shots) do
                    local lands = ways // 2 ^ (index - 1) % 2 == 1
                    odds  = odds * (lands and shot.odds or 1 - shot.odds)
                    dealt = dealt + (lands and shot.damage or 0)
                end
                sum = sum + (dealt >= hp and odds or 0)
            end
            assert(math.abs(rain.sink(shots, hp) - sum) < 1e-12, "hp " .. hp)
        end
    end },
    { "every skill of the hunting data has an interval and a flow", function()
        local seen = 0
        for _, mob in pairs(hunting.mobs) do
            if mob.skills ~= nil then
                seen = seen + 1
                local dealt = rain.flow(mob) + rain.extra(mob)
                bench.equal(dealt > 0 and dealt < math.huge, true, mob.name)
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
    { "a member one skill from death heals when the mobs that cast never yield to a paralysis", function()
        casting(function()
            local crew, me = hunt(100, 1000000, { { x = 15, y = 5, ago = 700 }, { x = 5, y = 5, ago = 700 } })
            for _, mob in pairs(crew.mobs) do
                mob.resists = { PARALYSIS = 1 }
            end
            bench.equal((hands.parry(crew, me, crew.orders.me) or {}).spell, "현자의기원", "nothing to hold")
        end)
    end },
    { "falling costs the crew's work while it walks back, and only my own while a mate can raise me", function()
        local crew, me = hunt(400000, 1200000, { { x = 15, y = 5 } })
        local mine     = hands.earning(crew, me, crew.orders.me)
        near(hands.ruin(crew, me), mine * combat.absence, "alone")
        local function paired(change)
            crew       = bench.crew(21, 21)
            local own  = bench.join(crew, "me", "mage4", 10, 10)
            local mate = bench.join(crew, "mate", "poet4", 10, 12)
            own.hp     = 400000
            for key, value in pairs(change) do
                mate[key] = value
            end
            bench.mob(crew, 1, 15, 5, { id = 1021, acted = crew.now, aims = "me", dealt = { me = 1 } })
            bench.ready(crew)
            return crew.members.me, crew.members.mate
        end
        local own = paired({})
        bench.equal(hands.ruin(crew, own) < hands.earning(crew, own, crew.orders.me) * combat.absence, true, "raised where it falls")
        local mate
        own, mate  = paired({ mp = 0, stock = {}, dry = true })
        local both = hands.earning(crew, own, crew.orders.me) + hands.earning(crew, mate, crew.orders.mate)
        near(hands.ruin(crew, own), both * combat.absence, "the mate has no mana to raise")
    end },
    { "at full hp the charge is worth its risk however dear falling is", function()
        casting(function()
            hunting.mobs[1021].skills = { { id = 0, name = "arrow", chance = 0.3, least = 5000, damage = 700000, delay = 4000, shape = "target" } }
            absent(1000000000000, function()
                local crew, me = hunt(812500, 1200000, { { x = 15, y = 5 }, { x = 5, y = 5 } })
                local order    = crew.orders.me
                local risk     = hands.wake(crew, me, order, me.max_hp, 0)
                bench.equal(risk > 0, true, "the charge may fell it")
                near(risk * hands.ruin(crew, me), hands.earning(crew, me, order) * hands.cycle(crew, me, order), "no more than the cycle deals")
            end)
        end)
    end },
    { "a healer not about to die heals the striker first however dear falling is, and itself first when a blow would fell it", function()
        local function healed(hp, own)
            local crew                                        = bench.crew(21, 21)
            bench.join(crew, "striker", "warrior4", 10, 8).hp = hp
            bench.join(crew, "healer", "poet4", 10, 10).hp    = own
            bench.mob(crew, 1, 15, 5, { id = 1021, acted = crew.now, aims = "striker", dealt = { striker = 1 } })
            bench.mob(crew, 2, 10, 13, { id = 1021, acted = crew.now, aims = "healer", dealt = { healer = 1 } })
            bench.ready(crew)
            local act = hands.salve(crew, crew.members.healer, crew.orders.healer)
            return act ~= nil and act.target or nil
        end
        casting(function()
            hunting.mobs[1021].skills = { { id = 0, name = "arrow", chance = 0.3, least = 5000, damage = 70000, delay = 4000, shape = "target" } }
            absent(1000000000000, function()
                bench.equal(healed(700000, 500000), "striker", "the striker first")
            end)
            bench.equal(healed(700000, 100), "healer", "itself when several heals are needed to stand one blow")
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
    { "a mage about to charge paralyses only the mobs that yield to it", function()
        casting(function()
            local function braced(hp, mobs, resists)
                local crew, me = hunt(hp, 40000, mobs)
                for _, mob in pairs(crew.mobs) do
                    mob.resists = resists
                end
                local act = hands.brace(crew, me, crew.orders.me, true, 0, 1000)
                return type(act) == "table" and act.spell or act
            end
            local one = { { x = 11, y = 9, ago = 0 } }
            local two = { { x = 11, y = 9, ago = 0 }, { x = 12, y = 9, ago = 0 } }
            bench.equal(braced(200000, one, {}), "마비", "one that yields")
            bench.equal(braced(200000, one, { PARALYSIS = 1 }), false, "one that never does is stepped away from")
            bench.equal(braced(200000, { { x = 11, y = 9, ago = 300 } }, { PARALYSIS = 1 }), true, "charged beside it at once after the step")
            bench.equal(braced(20000, one, { PARALYSIS = 0.5 }), "마비", "half the chance is worth the turn")
            bench.equal(braced(200000, two, {}), "만파지독", "two that yield")
            bench.equal(braced(200000, two, { PARALYSIS = 1 }), false, "two that never do")
        end)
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
    { "a mob the emptying spell fells casts no more, and one held still counts from when it wakes", function()
        casting(function()
            local crew, me = hunt(15000, 1200000, { { x = 15, y = 5 } })
            local order    = crew.orders.me
            local whole    = hands.wake(crew, me, order, me.hp, 100)
            bench.equal(whole > 0, true, "awake")
            bench.equal(hands.wake(crew, me, order, me.hp, 100, function() return true end), 0, "felled")
            crew, me = hunt(15000, 1200000, { { x = 15, y = 5, marks = { ["마비"] = 200000 } } })
            bench.equal(hands.wake(crew, me, crew.orders.me, me.hp, 100), 0, "held past the heals")
        end)
    end },
    { "a mob nobody knows the target of threatens a member even when a mate stands nearer to it", function()
        casting(function()
            local crew = bench.crew(21, 21)
            crew.plan  = { lap = 600 }
            local me   = bench.join(crew, "me", "mage4", 10, 10)
            bench.join(crew, "mate", "mage4", 13, 6)
            me.hp     = 100
            local mob = bench.mob(crew, 1, 15, 5, { id = 1021, acted = crew.now })
            bench.ready(crew)
            mob.aims   = nil
            me.casters = nil
            bench.equal(tactics.succumbs(crew, me, 1000, 100, crew.now, false) > 0, true, "unknown")
            mob.aims   = "mate"
            me.casters = nil
            bench.equal(tactics.succumbs(crew, me, 1000, 100, crew.now, false), 0, "it aims at the mate")
        end)
    end },
    { "a death costs what the mage could deal to these mobs, not what its spells overkill", function()
        casting(function()
            local crew, me = hunt(15000, 1200000, { { x = 15, y = 5 } })
            local mob      = crew.mobs[1]
            local function ruin(life)
                mob.hp, mob.max_hp  = life, life
                me.earning, me.ruin = nil, nil
                return hands.ruin(crew, me)
            end
            local small, large = ruin(50000), ruin(500000)
            bench.equal(small < large, true, "small mobs are worth less")
            bench.equal(ruin(50000000) > large, true, "large mobs take whole spells")
        end)
    end },
    { "a small spell counts only when it spares the big one a cast", function()
        casting(function()
            local crew, me = hunt(400000, 1200000, { { x = 15, y = 5 } })
            local mob      = crew.mobs[1]
            local order    = crew.orders.me
            local needle   = nil
            for _, nuke in ipairs(order.casts) do
                needle = nuke.spell == "극진화열참주" and nuke or needle
            end
            local function gain(life)
                mob.hp, mob.max_hp, me.stake = life, math.max(life, 600000), nil
                me.ready["헬파이어"] = crew.now + 5000
                return hands.gain(crew, me, needle, mob, hands.stake(crew, me, order))
            end
            bench.equal(gain(600000), 0, "one big spell ends it either way")
            bench.equal(gain(1000) > 0, true, "it ends the mob itself")
            order.charge = nil
            bench.equal(gain(600000) > 0, true, "nothing refills the big spell")
        end)
    end },
    { "a recharge counts only when it spares the big spell a cast", function()
        casting(function()
            local crew, me = hunt(100, 1000000, { { x = 15, y = 5 } })
            local mob      = crew.mobs[1]
            local order    = crew.orders.me
            local function fills(mp)
                me.mp, me.stake = mp, nil
                me.ready["헬파이어"] = crew.now + 5000
                hands.quench(crew, me, order)
                return hands.fills(crew, me, order)
            end
            bench.equal(fills(999970), false, "a full bar ends the mob in as many casts")
            bench.equal(fills(300), true, "an empty bar does not")
        end)
    end },
    { "a tile open to unseen casters is worth less to a mage that empties its mana", function()
        casting(function()
            local crew, me               = hunt(15000, 1200000, { { x = 15, y = 5 } })
            local blind                  = field.blind
            local lurking                = tactics.lurking
            field.blind                  = function(_, x) return x > 10 and 0.5 or 0 end
            tactics.lurking              = function() return { { speed = 1000, count = 5, skills = { { shape = "target", chance = 0.5, delay = 1000, least = 100, damage = 20000 } } } } end
            local whole, done            = pcall(function()
                local worth = hands.footing(crew, me, crew.orders.me)
                bench.equal(worth(5, 5), 1, "seen from nowhere")
                bench.equal(worth(15, 5) < 1, true, "seen from out of sight")
                crew.orders.me.charge = nil
                bench.equal(hands.footing(crew, me, crew.orders.me)(15, 5), 1, "no recharge, no risk")
            end)
            field.blind, tactics.lurking = blind, lurking
            assert(whole, done)
        end)
    end },
    { "a mage out of mana scouts on only once it is refilled when the way shows it to unseen casters", function()
        casting(function()
            local blind, lurking = field.blind, tactics.lurking
            tactics.lurking      = function() return { { speed = 1000, count = 5, skills = { { shape = "target", chance = 0.5, delay = 1000, least = 100, damage = 20000 } } } } end
            local function steps(mp, seen)
                local crew  = bench.crew(60, 60)
                local me    = bench.join(crew, "me", "mage4", 30, 30)
                me.hp       = 15000
                me.mp       = mp
                field.blind = seen or function(_, x, y) return (x ~= 30 or y ~= 30) and 0.5 or 0 end
                bench.ready(crew)
                local direction = legs.run(crew, me, crew.orders.me)
                return direction, crew.scouted[crew.goal.index], crew
            end
            local whole, done = pcall(function()
                bench.equal(steps(1200000) ~= nil, true, "mana left: it walks")
                local direction, scouted = steps(100)
                bench.equal(direction, nil, "out of mana: it stays hidden")
                bench.equal(scouted, nil, "and the post is still to be scouted")
                bench.equal(steps(0) ~= nil, true, "nothing to refill with: it walks")
                bench.equal(steps(100, function() return 0 end) ~= nil, true, "seen from nowhere: it walks")
                local away = steps(100, function(_, x, y) return (x ~= 28 or y ~= 30) and 0.5 or 0 end)
                bench.equal(field.DX[away], -1, "seen where it stands: it steps toward cover")
            end)
            field.blind, tactics.lurking = blind, lurking
            assert(whole, done)
        end)
    end },
    { "a mage stops a mob with its emptying spell only while the refill after it is safe", function()
        casting(function()
            local wake = hands.wake
            local function plan(risk)
                hands.wake                           = function(_, _, _, hp) return hp > 15000 and risk / 1000 or risk end
                local crew, me                       = hunt(15000, 1200000, { { x = 12, y = 10 } })
                local order                          = crew.orders.me
                crew.mobs[1].hp, crew.mobs[1].max_hp = 1000000, 1000000
                order.bolts, order.snare             = nil, nil
                crew.mobs[1].resists                 = { PARALYSIS = 0.7 }
                local kept                           = {}
                for _, nuke in ipairs(order.nukes) do
                    kept[#kept + 1] = nuke.spell == "헬파이어" and nuke or nil
                end
                order.nukes = kept
                local found = tactics.fend(crew, me, order)
                return found.act ~= nil and found.act.kind or nil
            end
            local whole, done = pcall(function()
                bench.equal(plan(0), "kill", "safe")
                bench.equal(plan(1) ~= "kill", true, "it would fall")
            end)
            hands.wake = wake
            assert(whole, done)
        end)
    end },
    { "a mage left at one skill from death heals before it casts a spell that fells nothing", function()
        casting(function()
            local crew, me = hunt(100, 1000000, { { x = 15, y = 5, ago = 0 } })
            me.buffs       = { ["무장"] = crew.now + 100000, ["보호"] = crew.now + 100000 }
            local act      = hands.run(crew, me, crew.orders.me)
            bench.equal(act.spell, "현자의기원", "the heal comes first")
        end)
    end },
    { "a mage holds the caster that makes the emptying spell too dear, then casts it", function()
        casting(function()
            local function first(marks, change)
                local crew, me = hunt(15000, 1200000, { { x = 15, y = 5 }, { x = 5, y = 15, marks = marks } })
                crew.powers    = { me = { total = 3000 } }
                me.buffs       = { ["무장"] = crew.now + 100000, ["보호"] = crew.now + 100000 }
                local order    = crew.orders.me
                order.poisons  = nil
                for _, mob in pairs(crew.mobs) do
                    mob.hp = 500000
                end
                for index = #order.casts, 1, -1 do
                    if order.casts[index].spell ~= "헬파이어" and order.casts[index].spell ~= "극진화열참주" then
                        table.remove(order.casts, index)
                    end
                end
                if change ~= nil then
                    change(crew, me)
                end
                local spell = hands.conjure(crew, me, order, 0, 0)
                return spell ~= nil and spell() or nil
            end
            bench.equal(first(nil).spell, "마비", "both awake")
            bench.equal(first({ ["마비"] = 200000 }).spell, "헬파이어", "the other held")
            bench.equal(first(nil, function(_, me)
                me.ready["헬파이어"] = 200000
            end).spell ~= "마비", true, "the spell is not ready")
        end)
    end },
    { "a mob by the edge sees a member that does not see it, and in the middle of a wide floor none does", function()
        local crew = bench.crew(60, 60)
        bench.equal(field.blind(crew.field, 30, 30), 0, "the middle")
        bench.equal(field.blind(crew.field, 12, 12) > 0, true, "by the edge")
    end },
    { "a ground whose mobs cast costs more, and one whose worst skills fell a member is not taken", function()
        local kind = { hp = 100000, exp = 1, damage = 100, speed = 750, defense = 0, attack = "AGGRESSIVE" }
        bench.equal(yield.burst(kind, 0), 0, "no skill")
        kind.skills = ARROW
        bench.equal(yield.burst(kind, 0), tactics.soak(8000, 0), "the hardest skill once")
        bench.equal(yield.burst(kind, -72) > yield.burst(kind, 0), false, "armour softens it")
    end },
}
