local function scene(label, crew, span, onward)
    return {
        label = label,
        map = 6341,
        span = span or 60,
        onward = onward,
        exits = onward ~= nil and { { 1, 29 }, { 2, 29 }, { 29, 3, onward }, { 29, 4, onward } } or nil,
        stagger = true,
        seed = 1,
        seeds = 4,
        crew = crew,
        scatter = { { 316, 15 }, { 317, 7 } },
        expect = {
            { "warrior35.dead", "==", 0, "goal" },
            { "warrior35.swings", ">=", 0, "goal" },
            { "warrior35.steps", ">=", 0, "goal" },
            { "warrior35.back", "<=", 0, "goal" },
            { "poet35.back", "<=", 0, "goal" },
            { "warrior35.attacked", ">=", 0, "goal" },
            { "warrior35.casts.백열장.landed", ">=", 1, "goal" },
            { "load", "<=", 2 },
            onward ~= nil and { "warrior35.crossed", ">=", 1, "goal" } or nil,
        },
    }
end

return {
    scene("solo", { { profile = "warrior35", x = 2, y = 28, stock = { ["동동주"] = 200 } } }),
    scene("duo", { { profile = "warrior35", x = 2, y = 28, stock = { ["동동주"] = 200 } }, { profile = "poet35", x = 1, y = 28, stock = { ["동동주"] = 200 } } }),
    scene("long", { { profile = "warrior35", x = 2, y = 28, stock = { ["동동주"] = 200 } }, { profile = "poet35", x = 1, y = 28, stock = { ["동동주"] = 200 } } }, 240, 6342),
    {
        label = "apart",
        map = 6341,
        span = 30,
        onward = 6342,
        exits = { { 1, 29 }, { 2, 29 }, { 29, 3, 6342 }, { 29, 4, 6342 }, { 29, 5, 6342 }, { 29, 6, 6342 }, { 29, 7, 6342 } },
        stagger = true,
        seed = 1,
        seeds = 4,
        crew = {
            { profile = "warrior35", x = 13, y = 9, mana = 0.06, stock = { ["동동주"] = 200 } },
            { profile = "poet35", x = 22, y = 17, mana = 0.39, stock = { ["동동주"] = 200 } },
        },
        scatter = {},
        expect = {
            { "warrior35.crossed", "==", 1 },
            { "poet35.crossed", "==", 1 },
        },
    },
}
