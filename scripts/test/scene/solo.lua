local function mobs(count)
    local found = {}
    for index = 0, count - 1 do
        table.insert(found, { 1144, 3 + index * 3 % 12, 13 + index // 4 })
    end
    return found
end

local function scene(label, count, span)
    return {
        label = label,
        map = 1494,
        span = span,
        stagger = true,
        seed = 1,
        seeds = 4,
        crew = { { profile = "warrior4", x = 9, y = 20, stock = { ["동동주"] = 200 } } },
        mobs = mobs(count),
        expect = {
            { "warrior4.dead", "==", 0, "goal" },
            { "kills", ">=", 1, "goal" },
            { "load", "<=", 2 },
        },
    }
end

return {
    scene("one", 1, 60),
    scene("three", 3, 60),
}
