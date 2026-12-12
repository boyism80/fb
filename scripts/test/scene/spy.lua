return {
    {
        label = "mages",
        map = 242,
        span = 120,
        seed = 1,
        seeds = 4,
        stagger = true,
        sight = true,
        latency = 50,
        crew = {
            { profile = "mage99", x = 9, y = 18, stock = { ["동동주"] = 200 } },
            { profile = "mage99", name = "mage99b", x = 10, y = 18, stock = { ["동동주"] = 200 } },
        },
        scatter = { { 379, 40 }, { 380, 40 }, { 381, 40 } },
        expect = {
            { "mage99.dead", "==", 0 },
            { "mage99b.dead", "==", 0 },
        },
    },
}
