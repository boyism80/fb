local function poet(name, x, y)
    return { profile = "poet4", name = name, x = x, y = y, stock = { ["동동주"] = 50 } }
end

local function crew(healers)
    local made  = { { profile = "warrior4", x = 9, y = 20 } }
    local seats = { { 8, 22 }, { 10, 22 }, { 8, 23 }, { 10, 23 } }
    local names = { "poet4", "poet4b", "poet4c", "poet4d" }
    for index = 1, healers do
        table.insert(made, poet(names[index], seats[index][1], seats[index][2]))
    end
    return made
end

local function scene(label, healers, span, seeds, options, expect)
    local made = {
        label = label,
        map = 1494,
        span = span,
        seed = 1,
        seeds = seeds,
        stagger = true,
        sight = true,
        latency = 50,
        crew = crew(healers),
        scatter = { { 1143, 18 }, { 1144, 13 }, { 1145, 5 } },
        expect = expect,
    }
    for key, value in pairs(options or {}) do
        made[key] = value
    end
    return made
end

return {
    scene("trio", 2, 60, 8, nil, {
        { "kills", ">=", 2.5 },
        { "warrior4.dead", "==", 0 },
        { "poet4.dead", "==", 0 },
        { "poet4b.dead", "==", 0 },
        { "poet4.apart", "<=", 2, "goal" },
        { "poet4b.apart", "<=", 2, "goal" },
    }),
    scene("five", 4, 60, 8, nil, {
        { "kills", ">=", 7 },
        { "warrior4.dead", "==", 0 },
        { "poet4.dead", "==", 0 },
        { "poet4b.dead", "==", 0 },
        { "poet4c.dead", "==", 0 },
        { "poet4d.dead", "==", 0 },
        { "poet4.apart", "<=", 2, "goal" },
        { "poet4b.apart", "<=", 2, "goal" },
        { "poet4c.apart", "<=", 2, "goal" },
        { "poet4d.apart", "<=", 2, "goal" },
    }),
    scene("lag150", 4, 60, 8, { latency = 150 }, {
        { "kills", ">=", 7 },
        { "warrior4.dead", "==", 0 },
    }),
    scene("widowed", 2, 60, 8, { fall = { poet4 = 0, poet4b = 0 }, scatter = { { 1144, 8 } }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.casts.백호참.landed", "==", 0 },
        { "warrior4.dead", "==", 0 },
        { "warrior4.out", "==", 1 },
    }),
    scene("widowed36", 2, 60, 8, { fall = { poet4 = 10000, poet4b = 10000 }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.out", "==", 1, "goal" },
    }),
    scene("orphaned", 2, 60, 8, { fall = { warrior4 = 10000 }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "poet4.dead", "==", 0 },
        { "poet4b.dead", "==", 0 },
        { "poet4.out", "==", 1, "goal" },
        { "poet4b.out", "==", 1, "goal" },
    }),
    scene("felled8", 2, 60, 4, { drop = { warrior4 = 10000 }, scatter = { { 1144, 8 } }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.dead", "==", 0 },
        { "poet4.dead", "==", 0 },
        { "poet4b.dead", "==", 0 },
        { "poet4.left", "==", 0 },
        { "poet4b.left", "==", 0 },
    }),
    scene("felled", 2, 60, 4, { drop = { warrior4 = 10000 }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.dead", "==", 0, "goal" },
        { "poet4.dead", "==", 0, "goal" },
        { "poet4b.dead", "==", 0, "goal" },
    }),
    scene("bereaved", 2, 60, 4, { drop = { poet4 = 10000, poet4b = 10000 }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.dead", "==", 0, "goal" },
        { "poet4.dead", "==", 0, "goal" },
    }),
    scene("wiped", 2, 60, 4, { drop = { warrior4 = 10000, poet4 = 10000, poet4b = 10000 }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.dead", "==", 0, "goal" },
        { "poet4.dead", "==", 0, "goal" },
    }),
    scene("wiped300", 2, 60, 8, { drop = { warrior4 = 10000, poet4 = 10000, poet4b = 10000 }, drain = { poet4 = 300, poet4b = 0 }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.dead", "==", 0, "goal" },
        { "poet4.dead", "==", 0, "goal" },
        { "poet4b.dead", "==", 0, "goal" },
    }),
    scene("wiped0", 2, 60, 4, { drop = { warrior4 = 10000, poet4 = 10000, poet4b = 10000 }, drain = { poet4 = 0, poet4b = 0 }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "warrior4.left", "==", 1 },
        { "poet4.left", "==", 1 },
        { "poet4b.left", "==", 1 },
    }),
    scene("onward", 2, 60, 4, { scatter = { { 1144, 3 } }, exits = { { 2, 1 }, { 4, 28, 9 } }, onward = 9 }, {
        { "warrior4.crossed", "==", 1 },
        { "poet4.crossed", "==", 1 },
        { "poet4b.crossed", "==", 1 },
        { "warrior4.dead", "==", 0 },
        { "poet4.dead", "==", 0 },
    }),
    scene("entry", 2, 30, 4, { scatter = {}, exits = { { 2, 1 }, { 4, 28, 9 } }, onward = 9 }, {
        { "warrior4.crossed", "==", 1 },
        { "poet4.crossed", "==", 1 },
        { "poet4b.crossed", "==", 1 },
    }),
    scene("service", 2, 60, 4, { scatter = { { 1144, 3 } }, exits = { { 2, 1 }, { 4, 28 } }, short = { poet4 = 15000 } }, {
        { "warrior4.out", "==", 1 },
        { "poet4.out", "==", 1 },
        { "poet4b.out", "==", 1 },
        { "warrior4.dead", "==", 0 },
        { "poet4.dead", "==", 0 },
    }),
    scene("lapped", 2, 180, 4, { scatter = { { 1144, 3 } }, exits = { { 2, 1 }, { 4, 28 } }, last = true }, {
        { "spared", "==", 0 },
        { "warrior4.out", "==", 1 },
        { "poet4.out", "==", 1 },
        { "poet4b.out", "==", 1 },
    }),
    scene("orphaned8", 2, 60, 8, { fall = { warrior4 = 10000 }, scatter = { { 1144, 8 } }, exits = { { 2, 1 }, { 4, 28 } } }, {
        { "poet4.dead", "==", 0 },
        { "poet4b.dead", "==", 0 },
        { "poet4.out", "==", 1 },
        { "poet4b.out", "==", 1 },
    }),
}
