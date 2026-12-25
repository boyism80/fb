local function scene(label, drink)
    return {
        label = label,
        map = 412,
        span = 120,
        seed = 1,
        seeds = 16,
        stagger = true,
        crew = {
            { profile = "warrior63pre", x = 11, y = 19, stock = { [drink] = 5000 } },
            { profile = "warrior63pre", name = "warrior63preb", x = 11, y = 17, stock = { [drink] = 5000 } },
        },
        scatter = { { 333, 15 }, { 334, 15 }, { 1117, 15 }, { 1118, 15 } },
        expect = {
            { "warrior63pre.casts.하늘의기원.landed", ">=", 1 },
            { "warrior63preb.casts.하늘의기원.landed", ">=", 1 },
        },
    }
end

return {
    scene("ale", "동동주"),
    scene("fifty", "오십세주"),
}
