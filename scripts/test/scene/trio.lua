local function mobs(count)
    local found = {}
    for index = 0, count - 1 do
        table.insert(found, { 1144, 3 + index % 10, 13 + index // 10 })
    end
    return found
end

local function scene(label, count, options)
    local made = {
        label = label,
        map = 1494,
        span = 30,
        seed = 1,
        seeds = 6,
        stagger = true,
        crew = {
            { profile = "warrior4", x = 9, y = 20 },
            { profile = "poet4", name = "poet4", x = 8, y = 22, stock = { ["동동주"] = 50 } },
            { profile = "poet4", name = "poet4b", x = 10, y = 22, stock = { ["동동주"] = 50 } },
        },
        mobs = mobs(count),
        skills = { [1144] = false },
        expect = {
            { "warrior4.dead", "==", 0 },
            { "poet4.dead", "==", 0 },
            { "poet4b.dead", "==", 0 },
            { "warrior4.casts.백호참.landed", ">=", 18 },
            { "load", "<=", 2 },
            { "warrior4.attacked", "<=", 0, "goal" },
            { "cost.legs.mean", "<=", 0.1, "goal" },
        },
    }
    for key, value in pairs(options or {}) do
        made[key] = value
    end
    return made
end

return {
    scene("five", 5),
    scene("ten", 10),
    scene("twenty", 20),
    scene("twenty60", 20, { span = 60, seeds = 8 }),
    scene("sweep", 20, {
        span = 150,
        seeds = 4,
        expect = {
            { "warrior4.dead", "==", 0, "goal" },
            { "poet4.dead", "==", 0, "goal" },
            { "poet4b.dead", "==", 0, "goal" },
            { "warrior4.casts.극'백호참.landed", ">=", 1, "goal" },
            { "load", "<=", 2 },
        }
    }),
}
