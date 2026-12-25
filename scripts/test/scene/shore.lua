local function scene(label, drink)
    return {
        label = label,
        map = 906,
        span = 120,
        seed = 1,
        seeds = 16,
        stagger = true,
        crew = {
            { profile = "warrior63pre", x = 22, y = 3, stock = { [drink] = 5000 } },
            { profile = "warrior63pre", name = "warrior63preb", x = 24, y = 3, stock = { [drink] = 5000 } },
        },
        scatter = { { 443, 60 }, { 444, 60 } },
        expect = {},
    }
end

return {
    scene("ale", "동동주"),
    scene("fifty", "오십세주"),
}
