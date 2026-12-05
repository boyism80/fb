local function poet(name, x, y)
    return { profile = "poet4", name = name, x = x, y = y, stock = { ["동동주"] = 50 } }
end

local function trio()
    return { { profile = "warrior4", x = 9, y = 20 }, poet("poet4", 8, 22), poet("poet4b", 10, 22) }
end

local function five()
    return { { profile = "warrior4", x = 9, y = 20 }, poet("poet4", 8, 22), poet("poet4b", 10, 22), poet("poet4c", 8, 23), poet("poet4d", 10, 23) }
end

local function scene(label, crew, span, seeds, expect)
    return {
        label = label,
        map = 1494,
        span = span,
        seed = 1,
        seeds = seeds,
        stagger = true,
        crew = crew,
        scatter = { { 1143, 18 }, { 1144, 13 }, { 1145, 5 } },
        expect = expect,
    }
end

return {
    scene("trio", trio(), 60, 8, {
        { "kills", ">=", 2.5 },
        { "load", "<=", 2 },
        { "warrior4.dead", "==", 0, "goal" },
        { "poet4.dead", "==", 0, "goal" },
        { "poet4b.dead", "==", 0, "goal" },
    }),
    scene("five", five(), 60, 8, {
        { "warrior4.dead", "==", 0 },
        { "poet4.dead", "==", 0 },
        { "poet4b.dead", "==", 0 },
        { "poet4c.dead", "==", 0 },
        { "poet4d.dead", "==", 0 },
        { "kills", ">=", 7 },
        { "warrior4.casts.백호참.landed", ">=", 40 },
        { "load", "<=", 2 },
    }),
    scene("trio180", trio(), 180, 4, {
        { "kills", ">=", 8 },
        { "load", "<=", 2 },
        { "warrior4.dead", "==", 0, "goal" },
        { "poet4.dead", "==", 0, "goal" },
        { "poet4b.dead", "==", 0, "goal" },
    }),
    scene("five180", five(), 180, 4, {
        { "warrior4.dead", "==", 0 },
        { "poet4.dead", "==", 0 },
        { "poet4b.dead", "==", 0 },
        { "poet4c.dead", "==", 0 },
        { "poet4d.dead", "==", 0 },
        { "kills", ">=", 22 },
        { "load", "<=", 2 },
    }),
}
