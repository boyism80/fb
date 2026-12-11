local bench    = require("test.bench")
local ground   = require("crew.ground")
local hunting  = require("crew.data.hunting")
local profiles = require("sim.profiles")
local supplies = require("crew.data.items")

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
        local bundle = named("흉노족2-")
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
    { "a ground another crew took is passed over, and shared when no other is safe", function()
        local crew  = trio()
        local first = ground.choose(crew, everywhere)
        local held  = { [first.bundle.floors[2].map] = 1 }
        bench.equal(ground.choose(crew, everywhere, held).name ~= first.name, true, "the next one")
        local only = { [first.bundle.floors[1].map] = true }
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
}
