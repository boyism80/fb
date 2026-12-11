local bench  = require("test.bench")
local body   = require("crew.body")
local combat = require("crew.data.combat")
local growth = require("crew.data.growth")

local function member(spells, buffs, extra)
    local learned = {}
    for slot, name in ipairs(spells or {}) do
        learned[slot] = { name = name, slot = slot }
    end
    local self = { max_hp = 1000, max_mp = 500, defense = 50, hit = 0, dam = 0, int = 7, class = "WARRIOR", level = 10, ghost = false }
    for key, value in pairs(extra or {}) do
        self[key] = value
    end
    return { self = self, spells = learned, buffs = buffs or {} }
end

return {
    { "a ward the crew keeps up counts on every member whether it is on or not", function()
        local poet, warrior = member({ "무장", "보호" }), member({})
        local wards = body.wards({ warrior, poet })
        bench.equal(wards["무장"], true, "defence ward")
        bench.equal(wards["보호"], true, "damage ward")
        bench.equal(body.defence(warrior, wards), 40, "ward not on yet")
        bench.equal(body.defence(member({}, { "무장" }, { defense = 40 }), wards), 40, "ward already on")
        bench.equal(body.defence(warrior, {}), 50, "no ward in the crew")
        bench.equal(next(body.wards({ warrior, member({ "무장" }, nil, { ghost = true }) })), nil, "a ghost keeps nothing up")
    end },
    { "a swing is the weapon's mean blow by hit chance, damage and the critical share", function()
        local crit  = 1 + combat.critical.chance * (combat.critical.factor - 1)
        local bare  = (math.max(1, combat.bare.min) + combat.bare.max) / 2
        local sure  = member({}, nil, { hit = combat.hit.front })
        local blind = member({}, nil, { hit = combat.hit.floor })
        bench.equal(body.swing(sure, nil), combat.hit.max / 100 * bare * 1 * crit, "bare hand")
        bench.equal(body.swing(sure, { small = { min = 10, max = 30 } }), combat.hit.max / 100 * 20 * 1 * crit, "weapon")
        bench.equal(body.swing(blind, { small = { min = 10, max = 30 } }), combat.hit.min / 100 * 20 * 1 * crit, "lowest hit chance")
        bench.equal(body.swing(member({}, nil, { hit = combat.hit.front, dam = 4 }), { small = { min = 10, max = 30 } }),
            combat.hit.max / 100 * 20 * (1 + 4 * combat.dam) * crit, "damage stat")
    end },
    { "the facts handed to the ground formula", function()
        local made = body.of(member({ "무장" }), {}, nil, false)
        bench.equal(made.swing, 0, "no gear known")
        bench.equal(made.spells["무장"], 1, "spells by slot")
        bench.equal(made.max_hp, 1000, "hp")
        bench.equal(made.int, 7, "int")
        local levels = growth.WARRIOR
        bench.equal(made.cap, ((levels[11].exp - levels[10].exp) / 100.0 * combat.exp_limit + 1) // 1, "exp cap of the level")
        bench.equal(body.cap(member({}, nil, { level = #levels })), math.huge, "no cap at the last level")
    end },
}
