local function mobs()
    local found = {}
    for index = 0, 19 do
        table.insert(found, { 1144, 3 + index % 10, 13 + index // 10 })
    end
    return found
end

local function scene(label, options)
    local made = {
        label = label,
        map = 1494,
        span = 30,
        crew = { { profile = "warrior4", x = 9, y = 20, stock = { ["동동주"] = 200 } } },
        mobs = mobs(),
        expect = {
            { "warrior4.dead", "==", 0 },
            { "warrior4.attacked", "<=", 0, "goal" },
            { "warrior4.casts.백호참.landed", ">=", 3 },
            { "load", "<=", 2 },
            { "cost.legs.mean", "<=", 0.1, "goal" },
        },
    }
    for key, value in pairs(options) do
        made[key] = value
    end
    return made
end

return {
    scene("sync", {}),
    scene("stagger", { stagger = true, seed = 1, seeds = 3 }),
    scene("stagger6", {
        stagger = true,
        seed = 4,
        seeds = 3,
        expect = { { "warrior4.attacked", "<=", 0, "goal" }, { "warrior4.dead", "==", 0, "goal" }, { "load", "<=", 2 } }
    }),
    scene("lag50", { stagger = true, seed = 1, seeds = 3, latency = 50 }),
    scene("long", {
        stagger = true,
        seed = 1,
        seeds = 6,
        span = 120,
        expect = { { "warrior4.attacked", "<=", 0, "goal" }, { "warrior4.dead", "==", 0, "goal" }, { "load", "<=", 2 } }
    }),
}
