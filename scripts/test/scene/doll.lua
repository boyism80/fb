local function scene(label, span)
    return {
        label = label,
        map = 139,
        span = span,
        stagger = true,
        seed = 1,
        seeds = 4,
        crew = {
            { profile = "warrior63", x = 3, y = 5, stock = { ["동동주"] = 200 } },
            { profile = "poet63", x = 2, y = 5, stock = { ["동동주"] = 200 } },
        },
        scatter = { { 329, 30 }, { 330, 21 } },
        expect = {
            { "warrior63.dead", "==", 0, "goal" },
            { "poet63.dead", "==", 0, "goal" },
            { "warrior63.casts.건곤대나이.landed", ">=", 1, "goal" },
            { "poet63.casts.백열장.landed", "<=", 0, "goal" },
            { "warrior63.back", "<=", 0, "goal" },
            { "poet63.back", "<=", 0, "goal" },
            { "load", "<=", 2 },
        },
    }
end

return {
    scene("duo", 60),
    {
        label = "rogue",
        map = 139,
        span = 60,
        stagger = true,
        seed = 1,
        seeds = 4,
        crew = {
            { profile = "rogue63", x = 3, y = 5, stock = { ["동동주"] = 200 } },
            { profile = "poet63", x = 2, y = 5, stock = { ["동동주"] = 200 } },
        },
        scatter = { { 329, 30 }, { 330, 21 } },
        expect = {
            { "rogue63.dead", "==", 0, "goal" },
            { "poet63.dead", "==", 0, "goal" },
            { "rogue63.casts.비영승보.sent", ">=", 1, "goal" },
            { "load", "<=", 2 },
        },
    },
    {
        label = "door",
        map = 14,
        span = 20,
        gate = true,
        onward = 139,
        exits = { { 19, 140, 139 }, { 20, 140, 139 } },
        npcs = { { 17, 141 }, { 17, 142 } },
        mobs = { { 1, 19, 146 } },
        stagger = true,
        seed = 1,
        seeds = 4,
        crew = {
            { profile = "warrior63", x = 16, y = 142, mana = 0.04, stock = { ["동동주"] = 200 } },
            { profile = "poet63", x = 18, y = 141, stock = { ["동동주"] = 200 } },
        },
        scatter = {},
        expect = {
            { "warrior63.crossed", "==", 1 },
            { "poet63.crossed", "==", 1 },
        },
    },
    {
        label = "magedoor",
        map = 14,
        span = 20,
        gate = true,
        onward = 139,
        exits = { { 19, 140, 139 }, { 20, 140, 139 } },
        npcs = { { 17, 141 }, { 17, 142 } },
        mobs = { { 1, 19, 146 } },
        stagger = true,
        seed = 1,
        seeds = 1,
        crew = {
            { profile = "mage99", x = 16, y = 142, stock = { ["동동주"] = 200 } },
            { profile = "mage99", name = "mage99b", x = 18, y = 141, stock = { ["동동주"] = 200 } },
        },
        scatter = {},
        expect = {
            { "mage99.crossed", "==", 1 },
            { "mage99b.crossed", "==", 1 },
        },
    },
}
