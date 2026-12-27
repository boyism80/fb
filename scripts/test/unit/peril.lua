local bench   = require("test.bench")
local hunting = require("crew.data.hunting")
local peril   = require("crew.peril")
local yield   = require("crew.yield")

local function crew(hp, swing)
    return yield.crew({ { max_hp = hp, max_mp = 0, defense = 0, spells = {}, swing = swing, int = 0 } })
end

local function kind(better)
    local found = nil
    for id, mob in pairs(hunting.mobs) do
        if mob.attack == "AGGRESSIVE" and (mob.hp or 0) > 0 and (mob.damage or 0) > 0 and (mob.speed or 0) > 0 and (found == nil or better(mob, hunting.mobs[found])) then
            found = id
        end
    end
    return found
end

local weak = kind(function(a, b)
    return a.damage * a.hp < b.damage * b.hp or (a.damage * a.hp == b.damage * b.hp and a.id < b.id)
end)
local hard = kind(function(a, b)
    return a.damage > b.damage or (a.damage == b.damage and a.id < b.id)
end)

return {
    { "a body lists the mobs it cannot beat alone: none that never strike, the weak one only once it has nothing to strike with", function()
        local listed = function(found, id)
            for _, each in ipairs(found) do
                if each == id then
                    return true
                end
            end
            return false
        end
        bench.equal(listed(peril.unbeaten(crew(100000, 100000)), weak), false, "a strong body beats the weak one")
        bench.equal(listed(peril.unbeaten(crew(100000, 0)), weak), true, "with nothing to strike it beats none")
        bench.equal(listed(peril.unbeaten(crew(1, 100000)), hard), true, "the hard one kills it")
        for _, id in ipairs(peril.unbeaten(crew(1, 0))) do
            bench.equal(peril.seeks(hunting.mobs[id]) ~= false, true, "only mobs that strike")
        end
    end },
    { "a mob is beaten when it dies before its blows wear the striker down, and never when two blows kill a member", function()
        local mob = { hp = 100, damage = 10, speed = 1000, attack = "AGGRESSIVE", defense = 0 }
        bench.equal(yield.beats(crew(1000, 50), mob), true, "dies in two swings")
        bench.equal(yield.beats(crew(1000, 0), mob), false, "nothing to strike with")
        bench.equal(yield.beats(crew(15, 50), mob), false, "two blows kill")
        bench.equal(yield.beats(crew(1000, 50), { hp = 100000000, damage = 400, speed = 1000, attack = "AGGRESSIVE", defense = 0 }), false, "outlasts the striker")
        local healed = yield.crew({ { max_hp = 1000, max_mp = 0, defense = 0, spells = {}, swing = 50, int = 0 } })
        bench.equal(healed.mend, 0, "no recovery")
        bench.equal(yield.beats(healed, mob), true, "one fight asks for no recovery")
        bench.equal(yield.beats(crew(1000, 50), { hp = 100, damage = 0, speed = 1000, attack = "NONE", defense = 0 }), true, "one that does not hit")
    end },
    { "a striker that hides before each swing strikes as hard as its hidden swing, a swing and a cast at a time", function()
        local mob    = { hp = 1000, damage = 400, speed = 1000, attack = "AGGRESSIVE", defense = 0 }
        local plain  = yield.crew({ { max_hp = 3000, max_mp = 0, defense = 0, spells = {}, swing = 50, int = 0 } })
        local hidden = yield.crew({ { max_hp = 3000, max_mp = 0, defense = 0, spells = { ["투명"] = true }, swing = 50, int = 0 } })
        bench.equal(yield.beats(plain, mob), false, "twenty swings take too long")
        bench.equal(yield.beats(hidden, mob), true, "three hidden swings are quick enough")
    end },
    { "flank and back splashes speed the kills of a healed striker by the crowd beside it, never alone or on a sparse floor", function()
        local splash = { ["측면공격"] = true, ["후면공격"] = true, ["대지의기원"] = true }
        local plain  = { ["대지의기원"] = true }
        local function rate(spells, healed, density)
            local members = { { max_hp = 100000, max_mp = 1000, defense = 0, spells = spells, swing = 200, int = 0, sip = 30 } }
            if healed then
                members[2] = { max_hp = 100000, max_mp = 1000, defense = 0, spells = { ["대지의기원"] = true }, swing = 0, int = 0, sip = 30 }
            end
            local found = yield.floor(yield.crew(members), { map = 1, rank = 0, density = density, mobs = { { id = weak, count = 20, rezen = 0 } } })
            return found ~= nil and found.time or nil
        end
        bench.equal(rate(splash, true, 1) < rate(plain, true, 1), true, "a crowd beside a healed striker dies sooner")
        bench.equal(rate(splash, true, 0.00001), rate(plain, true, 0.00001), "one mob at a time takes no splash")
        bench.equal(rate(splash, false, 1), rate(plain, false, 1), "a striker that kites alone takes no splash")
    end },
    { "a mob that comes at me on the road costs the steps it takes to mend what it deals, more for a longer fight, none for one that never comes", function()
        local function fed(swing)
            local made = yield.crew({ { max_hp = 1000, max_mp = 0, defense = 0, spells = {}, swing = swing, int = 0, bite = 10 } })
            return made
        end
        local mob  = { hp = 100, damage = 10, speed = 1000, attack = "AGGRESSIVE", defense = 0 }
        local fast = yield.toll(fed(100), mob, 0.25)
        local slow = yield.toll(fed(20), mob, 0.25)
        bench.equal(fast ~= nil and fast > 0, true, "a toll")
        bench.equal(slow > fast, true, "a longer fight costs more")
        bench.equal(yield.toll(fed(100), { hp = 100, damage = 10, speed = 1000, attack = "RETALIATE", defense = 0 }, 0.25), nil, "one that waits to be struck")
        bench.equal(yield.toll(crew(1000, 100), mob, 0.25), nil, "no way to mend leaves it to the deadly check")
    end },
    { "a kind in sight that comes at me and that I cannot beat is kept off; one I beat or one that does not come is not", function()
        local strong, feeble = crew(10 ^ 13, 10 ^ 13), crew(10, 1)
        local sights         = { { id = weak }, { id = hard }, { id = hard }, { id = 0 } }
        bench.equal(#peril.threats(strong, sights, 250), 0, "all beaten")
        local kept = peril.threats(feeble, { { id = hard }, { id = hard }, { id = 0 } }, 250)
        bench.equal(#kept, 1, "each kind once")
        bench.equal(kept[1], hard, "the kind that kills in two blows")
        local slow = { hp = 100000000, damage = 1, speed = 5000, attack = "AGGRESSIVE", defense = 0 }
        bench.equal(peril.deadly(crew(1000, 1), slow, 250), false, "one that neither catches me nor kills soon is passed, beaten or not")
        slow.speed = 200
        bench.equal(peril.deadly(crew(1000, 1), slow, 250), true, "one that catches me and is not beaten")
        local calm = nil
        for id, mob in pairs(hunting.mobs) do
            if mob.attack == "RETALIATE" and (calm == nil or id < calm) then
                calm = id
            end
        end
        bench.equal(#peril.threats(feeble, { { id = calm } }, 250), 0, "a kind that only strikes back")
    end },
    { "the perilous kinds are those that chase or kill at a blow and that no crew asked beats", function()
        local feeble, strong = crew(10, 1), crew(10 ^ 13, 10 ^ 13)
        local step           = 250
        local list           = peril.perilous({ feeble }, step)
        local listed         = {}
        for _, id in ipairs(list) do
            listed[id] = true
        end
        bench.equal(listed[hard], true, "the hardest kind kills at a blow")
        bench.equal(#peril.perilous({ strong }, step), 0, "none for a crew that beats all")
        bench.equal(#peril.perilous({ strong, feeble }, step), #list, "a kind perilous to one member is perilous")
    end },
    { "a map is shunned while the kind seen there is fresh and unbeaten, or where I fled", function()
        local feeble, strong = crew(10, 1), crew(10 ^ 13, 10 ^ 13)
        local rezen          = hunting.mobs[hard].rezen or 0
        local perils         = { ["5"] = { mob = hard, at = 1000 } }
        local function native()
            return false
        end
        local fresh = peril.shunned(feeble, 250, perils, {}, 1000 + rezen - 1, native)
        bench.equal(#fresh, rezen > 0 and 1 or 0, "fresh")
        bench.equal(#peril.shunned(feeble, 250, perils, {}, 1000 + rezen + 1, native), 0, "its time is over and it does not live there")
        bench.equal(#peril.shunned(feeble, 250, perils, {}, 1000 + rezen + 1, function()
            return true
        end), 1, "it lives there")
        bench.equal(#peril.shunned(strong, 250, perils, {}, 1000, native), 0, "beaten")
        bench.equal(peril.shunned(strong, 250, {}, { ["9"] = true, ["8"] = false }, 0, native)[1], 9, "the map I fled")
    end },
    { "a body with no means of escape bars from its way every mob it cannot beat, one with the means only those that would catch or fell it", function()
        local function count(found)
            local seen = {}
            for _, id in ipairs(found) do
                seen[id] = true
            end
            return seen
        end
        local body     = crew(100000, 0)
        local step     = 250
        local held     = count(peril.barred({ body }, step, nil))
        local stranded = count(peril.barred({ body }, step, body))
        local more     = 0
        for _, id in ipairs(peril.unbeaten(body)) do
            bench.equal(stranded[id], true, "an unbeaten mob is barred")
            more = more + (held[id] == nil and 1 or 0)
        end
        for id in pairs(held) do
            bench.equal(stranded[id], true, "what was barred stays barred")
        end
        bench.equal(more > 0, true, "mobs too slow to catch it are barred only without the means")
    end },
    { "a road is priced by every mob that chases and strikes, also those the body would beat", function()
        local found = peril.menaces(0)
        bench.equal(found[weak] ~= nil and found[hard] ~= nil, true, "weak and hard alike")
        for id in pairs(found) do
            bench.equal(peril.seeks(hunting.mobs[id]), true, "only chasers")
        end
    end }
}
