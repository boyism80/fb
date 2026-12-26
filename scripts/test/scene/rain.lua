local arrow = { { id = 0, name = "화살", chance = 0.3, least = 5000, damage = 8000, delay = 4000, shape = "target" } }

local function mage(name, x)
    return { profile = "mage4", name = name, x = x, y = 20, stock = { ["동동주"] = 50 } }
end

local function poet(name, x)
    return { profile = "poet4", name = name, x = x, y = 20, stock = { ["동동주"] = 50 } }
end

local function scene(label, crew, scatter, expect, spell_resists)
    return {
        label = label,
        map = 1494,
        span = 60,
        lap = 600,
        seed = 1,
        seeds = 8,
        stagger = true,
        crew = crew,
        scatter = scatter,
        skills = { [1143] = arrow, [1144] = arrow },
        spell_resists = spell_resists,
        expect = expect,
    }
end

local few  = { { 1143, 5 } }
local full = { { 1143, 18 }, { 1144, 13 } }
local open = { [1143] = {}, [1144] = {} }
local solo = { mage("mage4", 9) }
local pair = { mage("mage4", 9), mage("mage4b", 10) }
local trio = { { profile = "warrior4", x = 9, y = 20 }, poet("poet4", 10), poet("poet4b", 8) }

return {
    scene("alone", solo, few, {
        { "mage4.dead", "==", 0 },
        { "kills", ">=", 3 },
        { "mage4.casts.공력증강.landed", ">=", 1 },
    }, open),
    scene("couple", pair, full, {
        { "kills", ">=", 8 },
    }, open),
    scene("trio", trio, full, {
        { "kills", ">=", 9 },
        { "warrior4.dead", "==", 0 },
        { "warrior4.casts.백호참.landed", ">=", 25 },
    }),
}
