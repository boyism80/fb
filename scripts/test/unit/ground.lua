local bench    = require("test.bench")
local ground   = require("crew.ground")
local hunting  = require("crew.data.hunting")
local profiles = require("test.profiles")
local supplies = require("crew.data.items")
local yield    = require("crew.yield")

local clock = hrtime or os.clock

local function member(profile, part, less)
    local base   = profiles[profile]
    local spells = {}
    for _, spell in ipairs(base.spells) do
        spells[spell] = true
    end
    for _, spell in ipairs(less or {}) do
        spells[spell] = nil
    end
    return { max_hp = base.hp * (part or 1) // 1, max_mp = base.mp, defense = base.defense or 0, spells = spells, sip = supplies["동동주"].mp }
end

local function trio(part)
    return ground.crew({ member("warrior4", part), member("poet4", part), member("poet4", part) })
end

local everywhere = setmetatable({}, {
    __index = function()
        return true
    end
})

local function named(name)
    for _, bundle in ipairs(hunting.bundles) do
        if bundle.name == name then
            return bundle
        end
    end
end

return {
    { "a crew without a striker has no ground", function()
        bench.equal(ground.choose(ground.crew({ member("poet4"), member("poet4") }), everywhere), nil, "choice")
    end },
    { "the ground that pays the most exp a second is chosen, as deep as its floors stay safe", function()
        local crew = trio()
        local pick = ground.choose(crew, everywhere)
        bench.equal(pick.depth, ground.depth(named(pick.name), crew), "depth")
        for index = 1, pick.depth do
            bench.equal(ground.safe(pick.bundle.floors[index], crew), true, "floor " .. index)
        end
        for _, bundle in ipairs(hunting.bundles) do
            local other = ground.worth(bundle, crew)
            assert(other == nil or other.rate <= pick.rate, bundle.name .. " pays more than " .. pick.name)
        end
    end },
    { "a crew short of a material no shop sells hunts the safe ground that drops it most often", function()
        local plain = ground.choose(trio(), everywhere)
        local wants = { member("warrior4"), member("poet4"), member("poet4") }
        wants[2].wants = { ["여우모피"] = 10 }
        local crew = ground.crew(wants)
        local pick = ground.choose(crew, everywhere)
        bench.equal(pick.farm > 0, true, "drops it")
        for _, bundle in ipairs(hunting.bundles) do
            local other = ground.worth(bundle, crew)
            assert(other == nil or other.farm <= pick.farm, bundle.name .. " drops it more often than " .. pick.name)
        end
        bench.equal(plain.name ~= pick.name or plain.farm > 0, true, "the plain choice changes unless it drops it already")
    end },
    { "a crew recovering its means of escape hunts the safe ground that pays the most money, not exp", function()
        local crew         = trio()
        crew.recovering    = true
        local wants        = { member("warrior4"), member("poet4"), member("poet4") }
        wants[2].wants     = { ["여우모피"] = 10 }
        local farming      = ground.crew(wants)
        farming.recovering = true
        local pick         = ground.choose(crew, everywhere)
        for _, bundle in ipairs(hunting.bundles) do
            local other = ground.worth(bundle, crew)
            assert(other == nil or other.money <= pick.money, bundle.name .. " pays more money than " .. pick.name)
        end
        bench.equal(ground.choose(farming, everywhere).name, pick.name, "money before materials")
    end },
    { "a material no ground the crew stands drops leaves the choice to exp", function()
        local plain = ground.choose(trio(), everywhere)
        local wants = { member("warrior4"), member("poet4"), member("poet4") }
        wants[1].wants = { ["없는재료"] = 1 }
        bench.equal(ground.choose(ground.crew(wants), everywhere).name, plain.name, "same ground")
    end },
    { "the walk to a ground counts once a lap, so a far ground gives way to a near one", function()
        local crew  = trio()
        local plain = ground.choose(crew, everywhere)
        local even  = setmetatable({}, { __index = function() return 0 end })
        bench.equal(ground.choose(crew, everywhere, nil, nil, even).name, plain.name, "no walk, same ground")
        local far = setmetatable({ [plain.bundle.floors[1].map] = math.ceil(plain.lap * 1000 / require("crew.data.combat").walk) }, { __index = function() return 0 end })
        local near = ground.choose(crew, everywhere, nil, nil, far)
        bench.equal(near.name ~= plain.name, true, "a walk as long as its lap halves it")
        assert(near.rate <= plain.rate, "the near ground paid less without the walk")
    end },
    { "a ground is open only when every member has a way to one of its gates, and a shut one gives way to the next best", function()
        local lead, mate = { [-2] = 30, [-3] = 12 }, { [-3] = 90 }
        bench.equal(ground.opens({ lead }, { -1 }), false, "no way to its only gate")
        bench.equal(ground.opens({ lead }, {}), false, "no gate at all")
        bench.equal(ground.opens({ lead }, { -1, -2 }), true, "a way to one of its gates")
        bench.equal(ground.opens({ lead, mate }, { -1, -2 }), false, "the mate cannot come")
        bench.equal(ground.opens({ lead, mate }, { -2, -3 }), true, "each reaches a gate")
        bench.equal(ground.opens({}, { -1 }), true, "nobody's way is known")
        local crew   = trio()
        local plain  = ground.choose(crew, everywhere)
        local barred = {}
        for _, bundle in ipairs(hunting.bundles) do
            barred[bundle.name] = ground.opens({ lead, mate }, { bundle.name == plain.name and -2 or -3 }) == false or nil
        end
        local other = ground.choose(crew, everywhere, nil, barred)
        bench.equal(other ~= nil and other.name ~= plain.name, true, "the shut ground is not chosen")
        assert(other.rate <= plain.rate, "the next best pays no more")
    end },
    { "a crowded ground is split whole among its crews and weighed against the walk to an empty one", function()
        local crew   = trio()
        local plain  = ground.choose(crew, everywhere)
        local mine   = plain.bundle.floors[1].map
        local shared = ground.crowded(plain, 1)
        assert(math.abs(shared.rate - plain.rate / 2) < 1e-6, "another crew there takes half however long the lap")
        local packed = ground.choose(crew, everywhere, { [mine] = 50 })
        bench.equal(packed.name ~= plain.name, true, "a ground packed with crews gives way")
        local far = setmetatable({}, { __index = function() return math.ceil(plain.lap * 1000 / require("crew.data.combat").walk) * 50 end })
        far[mine] = 0
        bench.equal(ground.choose(crew, everywhere, { [mine] = 1 }, nil, far).name, plain.name, "sharing beats a walk far longer than the lap")
    end },
    { "a floor whose blow twice over ends a member is not safe", function()
        local floor = named("흉노족2-").floors[1]
        bench.equal(ground.safe(floor, trio()), true, "full bars")
        bench.equal(ground.safe(floor, ground.crew({ member("warrior4", 0.03), member("poet4"), member("poet4") })), false, "a striker two blows deep")
        bench.equal(ground.safe(floor, ground.crew({ member("warrior4"), member("poet4", 0.03), member("poet4") })), false, "a healer two blows deep")
    end },
    { "a striker whose strikes cost hp has no ground without a heal", function()
        bench.equal(ground.choose(ground.crew({ member("warrior4") }), everywhere), nil, "alone")
    end },
    { "a second healer and a learned strike each raise what a ground pays", function()
        local bundle = named("장안성신전")
        local three  = ground.worth(bundle, trio()).rate
        local two    = ground.worth(bundle, ground.crew({ member("warrior4"), member("poet4") })).rate
        local plain  = ground.worth(bundle, ground.crew({ member("warrior4", 1, { "극'백호참", "백호참" }), member("poet4"), member("poet4") }))
        assert(three > two, string.format("three %.0f two %.0f", three, two))
        assert(plain == nil or plain.rate < three, "without the strike")
    end },
    { "a ground whose mobs outlast the heals pays less than one the crew kills in a strike", function()
        local crew = trio()
        local slow = ground.worth(named("국내성신전"), crew)
        local fast = ground.worth(named("흉노족2-"), crew)
        assert(slow == nil or slow.rate < fast.rate, "the temple pays more")
    end },
    { "a member's exp cap bounds what a mob pays", function()
        local bundle = named("흉노족2-")
        local capped = member("warrior4")
        capped.cap   = 1000
        local low    = ground.worth(bundle, ground.crew({ capped, member("poet4"), member("poet4") })).rate
        assert(low < ground.worth(bundle, trio()).rate, "capped")
    end },
    { "a ground out of reach or one the crew is barred from is passed over", function()
        local crew  = trio()
        local first = ground.choose(crew, everywhere)
        local reach = setmetatable({ [first.bundle.floors[1].map] = false }, {
            __index = function()
                return true
            end
        })
        bench.equal(ground.choose(crew, reach).name ~= first.name, true, "out of reach")
        bench.equal(ground.choose(crew, everywhere, nil, { [first.name] = true }).name ~= first.name, true, "barred")
    end },
    { "a ground another crew took is shared when no other is safe", function()
        local crew  = trio()
        local first = ground.choose(crew, everywhere)
        local held  = { [first.bundle.floors[1].map] = 1 }
        local only  = { [first.bundle.floors[1].map] = true }
        bench.equal(ground.choose(crew, only, held).name, first.name, "shared")
    end },
    { "a crew weighs every ground once and chooses again for a fifth of a millisecond", function()
        local crew  = trio()
        local start = clock()
        ground.choose(crew, everywhere)
        local first = clock() - start
        start       = clock()
        for _ = 1, 100 do
            ground.choose(crew, everywhere)
        end
        local each = (clock() - start) / 100
        assert(first < 0.3, string.format("%.3fs the first choice", first))
        assert(each < 0.0002, string.format("%.6fs a choice", each))
    end },
    { "a crew whose heals fall short of the blows swings only for the share of them it heals", function()
        local floor = named("사마귀굴").floors[1]
        local function pair(spells, sip)
            local known = {}
            for _, spell in ipairs(spells) do
                known[spell] = true
            end
            local function one()
                return { max_hp = 4769, max_mp = 994, defense = -44, swing = 430.92, spells = known, sip = sip }
            end
            local found = yield.floor(ground.crew({ one(), one() }), floor)
            return found ~= nil and found.time or nil
        end
        local small, large = supplies["동동주"].mp, supplies["홍주"].mp
        local heals        = { "대지의기원", "하늘의기원" }
        local short, ample = pair(heals, small), pair(heals, large)
        assert(short > ample * 1.5, string.format("%.0fs with short heals, %.0fs with enough", short, ample))
        bench.equal(pair({}, small), nil, "with no heal it never stays beside a mob")
    end },
    { "a ground whose mobs lay a curse costs more hp, most for a crew that cannot lift it", function()
        local floor = named("흉노족5-").floors[1]
        local laid  = {}
        for _, entry in ipairs(floor.mobs) do
            laid[entry.id] = hunting.mobs[entry.id].hexes or false
        end
        local function toll(cure, hexes)
            for id in pairs(laid) do
                hunting.mobs[id].hexes = hexes
            end
            local function healer()
                local spells = { ["봉황의기원"] = true, ["공력증강"] = true }
                if cure ~= nil then
                    spells[cure] = true
                end
                return { max_hp = 750000, max_mp = 1000000, defense = -72, int = 99, spells = spells, sip = supplies["동동주"].mp }
            end
            local lead  = { max_hp = 1400000, max_mp = 1516, defense = -85, swing = 1000, spells = { ["백호참"] = true }, sip = 0 }
            local found = yield.floor(ground.crew({ lead, healer(), healer() }), floor)
            return found ~= nil and found.toll or math.huge
        end
        local hexes   = { { spell = "혼마술", chance = 0.19, delay = 30000, time = 60000, shape = "target" } }
        local ok, why = pcall(function()
            local plain, cured, cursed = toll("파혼술", nil), toll("파혼술", hexes), toll(nil, hexes)
            bench.equal(plain < cured, true, string.format("%.0f without the curse, %.0f with it", plain, cured))
            bench.equal(cured < cursed, true, string.format("%.0f lifted, %.0f borne", cured, cursed))
            bench.equal(toll("파혼술", nil), plain, "back when the curse is gone")
        end)
        for id, known in pairs(laid) do
            hunting.mobs[id].hexes = known or nil
        end
        if ok == false then
            error(why, 0)
        end
    end },
    { "a lone swinger counts the time to heal back what each kill costs", function()
        local spells = {}
        for _, spell in ipairs({ "누리의기원", "대지의기원", "이중공격", "백열장", "선풍각", "신의축복", "후면공격", "측면공격", "삼중공격", "하늘의기원", "신검합일" }) do
            spells[spell] = true
        end
        local crew = ground.crew({ { max_hp = 3228, max_mp = 733, defense = -38, swing = 217.62, spells = spells, sip = supplies["동동주"].mp } })
        local mild = ground.worth(named("부여사슴굴"), crew)
        local hard = ground.worth(named("고구려자호굴"), crew)
        bench.equal(mild ~= nil and hard ~= nil and mild.rate > hard.rate, true, "the ground that barely hurts outpays the one that drains it")
    end },
}
