local function scene(label, crew)
    return {
        label = label,
        map = 1494,
        span = 60,
        seed = 1,
        seeds = 32,
        stagger = true,
        crew = crew,
        scatter = { { 1143, 18 }, { 1144, 13 }, { 1145, 5 } },
        expect = {},
    }
end

local function member(profile, name, x, y)
    return { profile = profile, name = name, x = x, y = y, stock = { ["동동주"] = 50 } }
end

return {
    scene("knight", { member("knight", "knight", 9, 20), member("bard", "bard", 8, 22), member("poet4", "poet4", 10, 22) }),
    scene("monk", { member("monk", "monk", 9, 20), member("poet4", "poet4", 8, 22), member("poet4", "poet4b", 10, 22) }),
    scene("odd", { member("duelist", "duelist", 9, 20), member("warlock", "warlock", 8, 22), member("monk", "monk", 10, 22) }),
    scene("blades", { member("duelist", "duelist", 9, 20), member("knight", "knight", 8, 22), member("warlock", "warlock", 10, 22) }),
    scene("dry", { member("rogue4", "rogue4", 9, 20), member("monk", "monk", 8, 22), member("monk", "monkb", 10, 22) }),
    scene("bards", { member("bard", "bard", 9, 20), member("bard", "bardb", 8, 22), member("bard", "bardc", 10, 22) }),
}
