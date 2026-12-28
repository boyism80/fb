local ail      = require("crew.ail")
local bench    = require("test.bench")
local engine   = require("sim.world.engine")
local grids    = require("sim.grid")
local ground   = require("crew.ground")
local hunting  = require("crew.data.hunting")
local profiles = require("test.profiles")
local rain     = require("crew.rain")
local supplies = require("crew.data.items")
local tactics  = require("crew.tactics")
local yield    = require("crew.yield")

local MOB = 1021

local function skill(shape, change)
    local made = { id = 0, name = shape, chance = 0.5, least = 1000, damage = 3000, delay = 4000, shape = shape }
    for key, value in pairs(change or {}) do
        made[key] = value
    end
    return made
end

local function near(got, want, what)
    bench.equal(math.abs(got - want) < want * 0.000001, true, what .. " " .. got)
end

local function casting(id, skills, hexes, run)
    local kind        = hunting.mobs[id]
    local kept, ills  = kind.skills, kind.hexes
    kind.skills       = skills
    kind.hexes        = hexes
    local ok, why     = pcall(run, kind)
    kind.skills       = kept
    kind.hexes        = ills
    if ok == false then
        error(why, 0)
    end
end

local function facing(x, y)
    local crew = bench.crew(41, 41)
    local me   = bench.join(crew, "me", "mage4", 20, 20)
    bench.mob(crew, 1, x, y, { id = MOB, aims = "other", dealt = { other = 1 } })
    bench.join(crew, "other", "warrior4", x, y + 1)
    bench.ready(crew)
    return crew, me
end

local function member(profile)
    local base, spells = profiles[profile], {}
    for _, spell in ipairs(base.spells) do
        spells[spell] = true
    end
    return { max_hp = base.hp, max_mp = base.mp, defense = base.defense or 0, spells = spells, sip = supplies["동동주"].mp }
end

local function lone()
    for _, bundle in ipairs(hunting.bundles) do
        for _, floor in ipairs(bundle.floors) do
            for _, spawn in ipairs(floor.mobs) do
                if spawn.id == MOB then
                    return floor
                end
            end
        end
    end
end

local function worth(skills)
    local found = nil
    casting(MOB, skills, nil, function()
        local floor = {}
        for key, value in pairs(lone()) do
            floor[key] = value
        end
        found = yield.floor(ground.crew({ member("warrior4"), member("poet4"), member("poet4") }), floor)
    end)
    return found
end

local function world(tiles)
    local self      = engine.new({ map = 1494, grid = grids.load(1494) })
    self.characters = {}
    function self:present(target)
        return target.dead ~= true
    end
    function self:visible()
        return true
    end
    local all = {}
    for oid, tile in ipairs(tiles) do
        all[oid]                  = { oid = oid, x = tile[1], y = tile[2], dead = tile.dead }
        self.characters[all[oid]] = true
    end
    return self, all
end

return {
    { "one act of a mob is its swing and at most one skill on the tile in front", function()
        local kind = { speed = 1000, damage = 100, skills = { skill("front"), skill("front", { damage = 5000 }), skill("target", { damage = 9000 }) } }
        bench.equal(rain.blow(kind), 5100, "the hardest of them")
        bench.equal(rain.blow(kind, 2), 5200, "out until its cooldown ends")
        bench.equal(rain.blow(kind, 5), 10500, "back after four acts")
        bench.equal(rain.blow(kind, 1, 700), 5700, "over the swing seen on the screen")
        bench.equal(rain.blow({ speed = 1000, damage = 100 }, 2), 200, "no skill")
    end },
    { "over a long fight a front skill adds its mean and not its worst", function()
        near(rain.extra({ speed = 1000, damage = 100, skills = { skill("front") } }), 2000 / 5, "four seconds and one act to roll it")
        bench.equal(rain.extra({ speed = 1000, damage = 100, skills = { skill("target") } }), 0, "not one that flies")
    end },
    { "a skill around the caster reaches its square and nothing beyond", function()
        casting(MOB, { skill("around", { range = 5 }) }, nil, function()
            local crew, me = facing(15, 15)
            bench.equal(tactics.pelts(crew, crew.mobs[1], me) > 0, true, "at its corner")
            bench.equal(#tactics.casters(crew, me), 1, "and it is a threat")
            crew, me = facing(14, 20)
            bench.equal(tactics.pelts(crew, crew.mobs[1], me), 0, "one tile off")
            bench.equal(#tactics.casters(crew, me), 0, "no threat")
        end)
    end },
    { "a skill around the caster lands on a member it does not aim at", function()
        casting(MOB, { skill("around", { range = 5 }) }, nil, function()
            local crew, me = facing(17, 20)
            local wide     = tactics.pelts(crew, crew.mobs[1], me)
            hunting.mobs[MOB].skills = { skill("target") }
            crew, me = facing(17, 20)
            bench.equal(wide > tactics.pelts(crew, crew.mobs[1], me), true, "the aimed one goes to the other")
        end)
    end },
    { "an ailment cast around is expected again only within its square", function()
        casting(MOB, nil, { { spell = "마비", chance = 0.1, delay = 60000, time = 5000, shape = "around", range = 5 } }, function()
            local crew, me = facing(17, 20)
            bench.equal(ail.recast(crew, me, "마비") < math.huge, true, "inside")
            crew, me = facing(13, 20)
            bench.equal(ail.recast(crew, me, "마비"), math.huge, "outside")
        end)
    end },
    { "a ground counts a skill around the caster on everyone, and an aimed one on the lead", function()
        local aimed = worth({ skill("target", { least = 20000, damage = 20000 }) })
        local wide  = worth({ skill("around", { least = 20000, damage = 20000, range = 16 }) })
        bench.equal(aimed ~= nil and wide ~= nil, true, "both can be hunted")
        bench.equal(wide.toll > aimed.toll, true, string.format("%.0f around, %.0f aimed", wide.toll, aimed.toll))
    end },
    { "a ground whose skill around the caster fells the healers is no ground", function()
        bench.equal(worth({ skill("around", { least = 9000000, damage = 9000000, range = 16 }) }), nil, "nobody stands it")
    end },
    { "a front skill strikes only the tile the mob faces", function()
        local self, all = world({ { 6, 5 }, { 5, 6 }, { 7, 5 } })
        local mob       = { x = 5, y = 5, facing = self.enums.DIRECTION.RIGHT, locked = all[2] }
        local hit       = self:struck(mob, skill("front"))
        bench.equal(#hit, 1, "one")
        bench.equal(hit[1], all[1], "the one in front, not the one it aims at")
        mob.facing = self.enums.DIRECTION.TOP
        bench.equal(#self:struck(mob, skill("front")), 0, "nobody there")
    end },
    { "a skill around the caster strikes every living member in its square", function()
        local self = world({ { 10, 10 }, { 0, 3 }, { 11, 5 }, { 6, 6, dead = true } })
        local hit  = self:struck({ x = 5, y = 5 }, skill("around", { range = 5 }))
        bench.equal(#hit, 2, "two")
        bench.equal(hit[1].oid, 1, "in the order they stand")
    end },
    { "a mob that strikes nobody keeps its skill ready", function()
        local self = world({ { 20, 20 } })
        self.now   = 1000
        function self:random()
            return 1
        end
        local mob = { x = 5, y = 5, facing = self.enums.DIRECTION.TOP, data = { skills = { skill("front") } } }
        self:conjure(mob)
        bench.equal(next(mob.cooling or {}), nil, "no cooldown spent")
    end },
}
